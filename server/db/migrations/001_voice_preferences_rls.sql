-- ClinicBridge AI: Multilingual Voice Briefing & Alert Preferences (RLS-enforced)
-- Zero patient data is stored in this table; only per-clinician voice persona & locale preferences.

CREATE TABLE IF NOT EXISTS user_voice_preferences (
  clinic_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  persona TEXT NOT NULL DEFAULT 'executive_neutral'
    CHECK (persona IN ('sultry_female', 'sultry_male', 'military_tactical', 'executive_neutral')),
  language TEXT NOT NULL DEFAULT 'en-US'
    CHECK (length(trim(language)) BETWEEN 2 AND 64),
  language_style TEXT NOT NULL DEFAULT 'Standard Clinical'
    CHECK (length(trim(language_style)) <= 120),
  speech_rate NUMERIC(3, 2) NOT NULL DEFAULT 1.00
    CHECK (speech_rate >= 0.70 AND speech_rate <= 1.30),
  auto_speak_assistant BOOLEAN NOT NULL DEFAULT FALSE,
  auto_speak_critical_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  zero_data_retention BOOLEAN NOT NULL DEFAULT TRUE CHECK (zero_data_retention = TRUE),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (clinic_id, user_id)
);

ALTER TABLE user_voice_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_voice_preferences FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_voice_preferences_isolation ON user_voice_preferences;
CREATE POLICY user_voice_preferences_isolation ON user_voice_preferences
  USING (
    clinic_id = current_setting('app.clinic_id', true)
    AND user_id = current_setting('app.user_id', true)
  )
  WITH CHECK (
    clinic_id = current_setting('app.clinic_id', true)
    AND user_id = current_setting('app.user_id', true)
  );
