-- One-time App Store offer codes for the 30% ClinicBridge PICC discount.
-- claimed_by is a hash of the ClinicBridge AI purchase, never a patient or clinician identity.
CREATE TABLE IF NOT EXISTS picc_offer_codes (
  code       text PRIMARY KEY,
  plan       text NOT NULL CHECK (plan IN ('monthly', 'annual')),
  expires_at timestamptz NOT NULL,
  claimed_by text UNIQUE,
  claimed_at timestamptz
);
CREATE INDEX IF NOT EXISTS picc_offer_codes_free ON picc_offer_codes (plan) WHERE claimed_by IS NULL;
