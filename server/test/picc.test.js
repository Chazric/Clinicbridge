import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Status } from '@apple/app-store-server-library';
import { buildApp } from '../src/app.js';
import { createAppleCheck, createCodeStore, createPiccDiscount, piccDiscountFromEnv } from '../src/picc.js';

const PRODUCT = 'com.redreishi.clinicbridge.pro.monthly';
const TX = { productId: PRODUCT, originalTransactionId: '1' };

function appleCheck({ status = Status.ACTIVE, latest = TX, first = TX } = {}) {
  return createAppleCheck({
    verifier: { verifyAndDecodeTransaction: async (s) => {
      if (s === 'forged') throw new Error('bad signature');
      return s === 'latest' ? latest : first;
    } },
    api: { getAllSubscriptionStatuses: async () => ({ data: [{ lastTransactions: [{ originalTransactionId: '1', status, signedTransactionInfo: 'latest' }] }] }) },
  });
}

function memoryCodes() {
  const free = [{ code: 'A1', plan: 'monthly' }, { code: 'A2', plan: 'monthly' }];
  const claimed = new Map();
  return { claim: async (who, plan) => {
    if (!claimed.has(who)) {
      const i = free.findIndex((c) => c.plan === plan);
      if (i < 0) return null;
      claimed.set(who, free.splice(i, 1)[0]);
    }
    return claimed.get(who);
  } };
}

const status = (n) => (e) => e.status === n;

test('active Apple subscriber gets one code, and the same code again', async () => {
  const d = createPiccDiscount({ appleCheck: appleCheck(), codes: memoryCodes() });
  const a = await d.claim({ plan: 'monthly', transaction: 'signed' });
  assert.match(a.url, /^https:\/\/apps\.apple\.com\/redeem\?ctx=offercodes&id=6854368579&code=A1$/);
  assert.deepEqual(await d.claim({ plan: 'monthly', transaction: 'signed' }), a);
  await assert.rejects(d.claim({ plan: 'annual', transaction: 'signed' }), status(409));
});

test('forged, expired, refunded, trial and other-product purchases get no code', async () => {
  const claim = (opts, transaction = 'signed') =>
    createPiccDiscount({ appleCheck: appleCheck(opts), codes: memoryCodes() }).claim({ plan: 'monthly', transaction });
  await assert.rejects(claim({}, 'forged'), status(403));
  await assert.rejects(claim({ status: Status.EXPIRED }), status(403));
  await assert.rejects(claim({ status: Status.REVOKED }), status(403));
  await assert.rejects(claim({ latest: { ...TX, revocationDate: 1 } }), status(403));
  await assert.rejects(claim({ latest: { ...TX, offerDiscountType: 'FREE_TRIAL' } }), status(403));
  await assert.rejects(claim({ first: { ...TX, productId: 'x' } }), status(403));
});

test('licence holders need an active licence; a made-up key gets nothing', async () => {
  const codes = memoryCodes();
  const d = createPiccDiscount({ licenceCheck: async (k) => (k === 'good' ? { claimant: 'c', trial: false } : null), codes });
  assert.ok((await d.claim({ plan: 'monthly', licence_key: 'good' })).url);
  await assert.rejects(d.claim({ plan: 'monthly', licence_key: 'CB-ABCD-EFGH-JKLM-2345' }), status(403));
  await assert.rejects(d.claim({ plan: 'monthly' }), status(400));
});

test('the discount endpoint stays closed until it is configured', async () => {
  const server = buildApp({ billing: {}, picc: piccDiscountFromEnv({}, {}) }).listen(0);
  try {
    const r = await fetch(`http://127.0.0.1:${server.address().port}/v1/picc/discount`, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: '{"plan":"monthly","transaction":"x"}',
    });
    assert.equal(r.status, 503);
  } finally { server.close(); }
});

test('Postgres code store', { skip: !process.env.TEST_DATABASE_URL }, async () => {
  const fs = await import('node:fs');
  const { default: pg } = await import('pg');
  const pool = new pg.Pool({ connectionString: process.env.TEST_DATABASE_URL });
  try {
    await pool.query('DROP TABLE IF EXISTS picc_offer_codes');
    await pool.query(fs.readFileSync(new URL('../db/migrations/002_picc_offer_codes.sql', import.meta.url), 'utf8'));
    await pool.query(`INSERT INTO picc_offer_codes VALUES ('OLD','monthly',now() - interval '1 day'),('N1','monthly',now() + interval '1 day'),('N2','monthly',now() + interval '1 day')`);
    const store = createCodeStore(pool);
    const same = await Promise.all([1, 2, 3].map(() => store.claim('w1', 'monthly')));
    assert.equal(new Set(same.map((c) => c?.code)).size, 1);
    assert.notEqual((await store.claim('w2', 'monthly')).code, same[0].code);
    assert.equal(await store.claim('w3', 'monthly'), null);
  } finally { await pool.end(); }
});
