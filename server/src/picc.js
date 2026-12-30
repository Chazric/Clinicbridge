import crypto from 'node:crypto';
import fs from 'node:fs';
import { AppStoreServerAPIClient, Environment, SignedDataVerifier, Status } from '@apple/app-store-server-library';
import pg from 'pg';
import { HttpError } from './billing.js';

const AI_BUNDLE_ID = 'com.redreishi.clinicbridge';
const AI_APP_ID = 6848393848;
const PICC_APP_ID = 6854368579;
const AI_PRODUCTS = new Set([`${AI_BUNDLE_ID}.pro.monthly`, `${AI_BUNDLE_ID}.pro.annual`]);
const PAID_UP = new Set([Status.ACTIVE, Status.BILLING_GRACE_PERIOD]);

const hash = (s) => crypto.createHash('sha256').update('cb-picc:' + s).digest('hex');

/** Verifies Apple's signature, then asks Apple for the live status, so refunds and expiry are seen. */
export function createAppleCheck({ verifier, api }) {
  return async (signedTransaction) => {
    let original;
    try {
      const tx = await verifier.verifyAndDecodeTransaction(signedTransaction);
      if (!AI_PRODUCTS.has(tx.productId)) throw new Error('other product');
      original = tx.originalTransactionId;
    } catch {
      throw new HttpError(403, 'Apple could not verify this ClinicBridge AI purchase');
    }
    const { data = [] } = await api.getAllSubscriptionStatuses(original);
    for (const item of data.flatMap((g) => g.lastTransactions ?? [])) {
      if (item.originalTransactionId !== original || !PAID_UP.has(item.status)) continue;
      const latest = await verifier.verifyAndDecodeTransaction(item.signedTransactionInfo);
      if (!AI_PRODUCTS.has(latest.productId) || latest.revocationDate) continue;
      return { claimant: hash('apple:' + original), trial: latest.offerDiscountType === 'FREE_TRIAL' };
    }
    return null;
  };
}

export function createCodeStore(pool) {
  const existing = async (claimant) =>
    (await pool.query('SELECT code, plan FROM picc_offer_codes WHERE claimed_by = $1', [claimant])).rows[0] ?? null;
  return {
    /** Returns the claimant's code, claiming a free one the first time. */
    async claim(claimant, plan) {
      const mine = await existing(claimant);
      if (mine) return mine;
      try {
        const r = await pool.query(
          `UPDATE picc_offer_codes SET claimed_by = $1, claimed_at = now()
           WHERE code = (SELECT code FROM picc_offer_codes
                         WHERE plan = $2 AND claimed_by IS NULL AND expires_at > now()
                         ORDER BY expires_at LIMIT 1 FOR UPDATE SKIP LOCKED)
           RETURNING code, plan`,
          [claimant, plan],
        );
        return r.rows[0] ?? null;
      } catch (e) {
        if (e.code === '23505') return existing(claimant);
        throw e;
      }
    },
  };
}

export function createPiccDiscount({ appleCheck, licenceCheck, codes }) {
  return {
    async claim({ plan, transaction, licence_key }) {
      if (!codes) throw new HttpError(503, 'the ClinicBridge PICC discount is not open yet');
      if (plan !== 'monthly' && plan !== 'annual') throw new HttpError(400, 'unknown plan');
      let owner = null;
      if (typeof transaction === 'string' && transaction) owner = await appleCheck(transaction);
      else if (licence_key) owner = await licenceCheck(licence_key);
      else throw new HttpError(400, 'a ClinicBridge AI purchase is required');
      if (!owner) throw new HttpError(403, 'no active ClinicBridge AI subscription was found');
      if (owner.trial) throw new HttpError(403, 'the discount opens after your ClinicBridge AI free trial ends');
      const c = await codes.claim(owner.claimant, plan);
      if (!c) throw new HttpError(503, 'no discount codes are available right now');
      if (c.plan !== plan) throw new HttpError(409, `your discount was already issued for the ${c.plan} plan`);
      return { url: `https://apps.apple.com/redeem?ctx=offercodes&id=${PICC_APP_ID}&code=${encodeURIComponent(c.code)}` };
    },
  };
}

/** The discount stays closed until the database and Apple's In-App Purchase key are all configured. */
export function piccDiscountFromEnv(env, billing) {
  const keys = ['DATABASE_URL', 'APPLE_IAP_KEY_ID', 'APPLE_IAP_ISSUER_ID', 'APPLE_IAP_PRIVATE_KEY'];
  if (!keys.every((k) => env[k])) return createPiccDiscount({ codes: null });
  const root = fs.readFileSync(new URL('../certs/AppleRootCA-G3.cer', import.meta.url));
  const verifier = new SignedDataVerifier([root], true, Environment.PRODUCTION, AI_BUNDLE_ID, AI_APP_ID);
  const api = new AppStoreServerAPIClient(
    env.APPLE_IAP_PRIVATE_KEY.replace(/\\n/g, '\n'), env.APPLE_IAP_KEY_ID, env.APPLE_IAP_ISSUER_ID, AI_BUNDLE_ID, Environment.PRODUCTION,
  );
  return createPiccDiscount({
    appleCheck: createAppleCheck({ verifier, api }),
    licenceCheck: async (key) => {
      const r = await billing.subscriber(key);
      return r && { claimant: hash('stripe:' + r.account), trial: r.status === 'trialing' };
    },
    codes: createCodeStore(new pg.Pool({ connectionString: env.DATABASE_URL, max: 3 })),
  });
}
