import { HttpError } from './billing.js';

export const BCP47_RE = /^[a-zA-Z]{2,3}(?:-[a-zA-Z0-9]{2,8})*$/;

export const VOICE_PERSONAS = Object.freeze([
  Object.freeze({
    id: 'sultry_female',
    label: 'Sexy Woman',
    tagline: 'Warm, smooth, velvet bedside briefing cadence',
    preferredGender: 'female',
    pitch: 0.94,
    baseRate: 0.45,
    openaiVoice: 'shimmer',
    elevenLabsVoiceId: 'EXAVITQu4vr4xnSDxMaL',
    voiceHints: ['Samantha', 'Karen', 'Victoria', 'Google US English', 'Microsoft Zira'],
  }),
  Object.freeze({
    id: 'sultry_male',
    label: 'Sexy Man',
    tagline: 'Deep, resonant, calm clinical briefing cadence',
    preferredGender: 'male',
    pitch: 0.78,
    baseRate: 0.44,
    openaiVoice: 'onyx',
    elevenLabsVoiceId: 'ErXwobaYiN019PkySvjV',
    voiceHints: ['Daniel', 'Alex', 'Arthur', 'Google UK English Male', 'Microsoft David'],
  }),
  Object.freeze({
    id: 'military_tactical',
    label: 'Military Tactical',
    tagline: 'Crisp, high-urgency tactical command sitrep',
    preferredGender: 'male',
    pitch: 0.86,
    baseRate: 0.54,
    openaiVoice: 'echo',
    elevenLabsVoiceId: 'VR6AewLTigWG4xSOukaG',
    voiceHints: ['Fred', 'Aaron', 'Daniel', 'Google US English', 'Microsoft Mark'],
  }),
  Object.freeze({
    id: 'executive_neutral',
    label: 'Executive',
    tagline: 'Clear, measured, authoritative executive brief',
    preferredGender: 'neutral',
    pitch: 1.0,
    baseRate: 0.49,
    openaiVoice: 'alloy',
    elevenLabsVoiceId: '21m00Tcm4TlvDq8ikWAM',
    voiceHints: ['Ava', 'Nicky', 'Samantha', 'Google US English', 'Microsoft Aria'],
  }),
]);

export const PERSONA_BY_ID = new Map(VOICE_PERSONAS.map((p) => [p.id, p]));

export const PRESET_LANGUAGES = Object.freeze([
  { code: 'en-US', label: 'English (US)' },
  { code: 'en-GB', label: 'English (UK)' },
  { code: 'en-AU', label: 'English (Australia)' },
  { code: 'es-US', label: 'Spanish (US / LatAm)' },
  { code: 'es-ES', label: 'Spanish (Spain)' },
  { code: 'fr-FR', label: 'French' },
  { code: 'de-DE', label: 'German' },
  { code: 'it-IT', label: 'Italian' },
  { code: 'pt-BR', label: 'Portuguese (Brazil)' },
  { code: 'ar-SA', label: 'Arabic' },
  { code: 'zh-CN', label: 'Mandarin Chinese' },
  { code: 'zh-HK', label: 'Cantonese' },
  { code: 'ja-JP', label: 'Japanese' },
  { code: 'ko-KR', label: 'Korean' },
  { code: 'hi-IN', label: 'Hindi' },
  { code: 'ru-RU', label: 'Russian' },
  { code: 'vi-VN', label: 'Vietnamese' },
  { code: 'tl-PH', label: 'Tagalog' },
  { code: 'ht-HT', label: 'Haitian Creole' },
  { code: 'sw-KE', label: 'Swahili' },
  { code: 'pl-PL', label: 'Polish' },
  { code: 'tr-TR', label: 'Turkish' },
]);

export const PRESET_LANGUAGE_STYLES = Object.freeze([
  'Standard Clinical',
  'Bedside Warm & Conversational',
  'Southern US',
  'British RP',
  'New York / Fast-Paced ER',
  'Latin American Spanish',
  'Parisian / International French',
  'Formal Academic',
  'Plain-Language Patient-Friendly',
]);

export const URGENCY_TIERS = new Set(['routine', 'high', 'critical']);

export const DEFAULT_VOICE_PREFERENCES = Object.freeze({
  persona: 'executive_neutral',
  language: 'en-US',
  language_style: 'Standard Clinical',
  speech_rate: 1.0,
  auto_speak_assistant: false,
  auto_speak_critical_alerts: true,
  zero_data_retention: true,
});

export function isValidBcp47(code) {
  return typeof code === 'string' && code.length >= 2 && code.length <= 35 && BCP47_RE.test(code.trim());
}

export function isValidLanguageChoice(lang) {
  if (typeof lang !== 'string') return false;
  const trimmed = lang.trim();
  return trimmed.length >= 2 && trimmed.length <= 64 && !/[\r\n<>]/.test(trimmed);
}

export function isValidLanguageStyle(style) {
  if (typeof style !== 'string') return false;
  const trimmed = style.trim();
  return trimmed.length <= 120 && !/[\r\n<>]/.test(trimmed);
}

export function normalizeScope(req) {
  const clean = (v, fallback) => {
    const s = String(v ?? '').trim();
    if (!s || s.length > 64 || !/^[a-zA-Z0-9._:-]+$/.test(s)) return fallback;
    return s;
  };
  return {
    clinicId: clean(req?.headers?.['x-clinic-id'], 'default-clinic'),
    userId: clean(req?.headers?.['x-user-id'], 'default-clinician'),
  };
}

export function validatePreferencesPatch(body) {
  if (!body || typeof body !== 'object') throw new HttpError(400, 'invalid preferences payload');
  const out = {};
  if (body.persona !== undefined) {
    if (!PERSONA_BY_ID.has(body.persona)) {
      throw new HttpError(400, `persona must be one of: ${[...PERSONA_BY_ID.keys()].join(', ')}`);
    }
    out.persona = body.persona;
  }
  if (body.language !== undefined) {
    const lang = String(body.language).trim();
    if (!isValidLanguageChoice(lang)) {
      throw new HttpError(400, 'language must be 2–64 characters (any BCP-47 locale or language name)');
    }
    out.language = lang;
  }
  if (body.language_style !== undefined) {
    const style = String(body.language_style).trim();
    if (!isValidLanguageStyle(style)) {
      throw new HttpError(400, 'language_style must be at most 120 characters');
    }
    out.language_style = style || 'Standard Clinical';
  }
  if (body.speech_rate !== undefined) {
    const rate = Number(body.speech_rate);
    if (!Number.isFinite(rate) || rate < 0.7 || rate > 1.3) {
      throw new HttpError(400, 'speech_rate must be between 0.7 and 1.3');
    }
    out.speech_rate = Math.round(rate * 100) / 100;
  }
  if (body.auto_speak_assistant !== undefined) {
    if (typeof body.auto_speak_assistant !== 'boolean') {
      throw new HttpError(400, 'auto_speak_assistant must be boolean');
    }
    out.auto_speak_assistant = body.auto_speak_assistant;
  }
  if (body.auto_speak_critical_alerts !== undefined) {
    if (typeof body.auto_speak_critical_alerts !== 'boolean') {
      throw new HttpError(400, 'auto_speak_critical_alerts must be boolean');
    }
    out.auto_speak_critical_alerts = body.auto_speak_critical_alerts;
  }
  if (body.zero_data_retention !== undefined && body.zero_data_retention !== true) {
    throw new HttpError(400, 'zero_data_retention must remain enabled (true)');
  }
  return out;
}

export function cleanSpokenText(raw) {
  return String(raw ?? '')
    .replace(/[*_`#>-]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export function formatBriefingScript({ text, personaId, urgency = 'routine', patientLabel = '' }) {
  const clean = cleanSpokenText(text);
  const ctx = patientLabel ? `${cleanSpokenText(patientLabel)}. ` : '';
  if (personaId === 'military_tactical') {
    const prefix = urgency === 'critical'
      ? 'PRIORITY ALPHA CLINICAL ALERT. Immediate action required.'
      : urgency === 'high'
        ? 'HIGH PRIORITY SITREP.'
        : 'TACTICAL CLINICAL BRIEFING.';
    return `${prefix} ${ctx}${clean} End of transmission.`;
  }
  if (personaId === 'sultry_female') {
    const prefix = urgency === 'critical'
      ? 'Doctor, urgent clinical alert — stay with me on this one.'
      : urgency === 'high'
        ? 'Doctor, here is your priority clinical update.'
        : 'Doctor, here is your clinical briefing.';
    return `${prefix} ${ctx}${clean}`;
  }
  if (personaId === 'sultry_male') {
    const prefix = urgency === 'critical'
      ? 'Doctor, urgent clinical alert. Let us address this right away.'
      : urgency === 'high'
        ? 'Doctor, priority update for your review.'
        : 'Doctor, your clinical briefing is ready.';
    return `${prefix} ${ctx}${clean}`;
  }
  const prefix = urgency === 'critical'
    ? 'Critical clinical alert.'
    : urgency === 'high'
      ? 'High-priority clinical briefing.'
      : 'Executive clinical briefing.';
  return `${prefix} ${ctx}${clean}`;
}

export function createVoiceService({
  elevenLabsApiKey = process.env.ELEVENLABS_API_KEY || '',
  openaiApiKey = process.env.OPENAI_API_KEY || '',
  fetchImpl = globalThis.fetch,
} = {}) {
  // Tenant + user RLS-partitioned preference store (no patient PHI is ever stored here).
  const prefsStore = new Map();
  const keyFor = (scope) => `${scope.clinicId}::${scope.userId}`;

  function getCatalog() {
    return {
      personas: VOICE_PERSONAS,
      preset_languages: PRESET_LANGUAGES,
      preset_language_styles: PRESET_LANGUAGE_STYLES,
      any_language_supported: true,
      any_style_supported: true,
      any_bcp47_supported: true,
      bcp47_pattern: BCP47_RE.source,
      urgency_tiers: [...URGENCY_TIERS],
      providers: {
        elevenlabs_configured: Boolean(elevenLabsApiKey),
        openai_tts_configured: Boolean(openaiApiKey),
        device_fallback: true,
      },
      zero_data_retention: true,
    };
  }

  function getPreferences(scope) {
    const stored = prefsStore.get(keyFor(scope));
    return {
      clinic_id: scope.clinicId,
      user_id: scope.userId,
      ...DEFAULT_VOICE_PREFERENCES,
      ...(stored ?? {}),
      zero_data_retention: true,
    };
  }

  function updatePreferences(scope, patchBody) {
    const patch = validatePreferencesPatch(patchBody);
    const merged = {
      ...getPreferences(scope),
      ...patch,
      zero_data_retention: true,
      updated_at: new Date().toISOString(),
    };
    prefsStore.set(keyFor(scope), {
      persona: merged.persona,
      language: merged.language,
      language_style: merged.language_style,
      speech_rate: merged.speech_rate,
      auto_speak_assistant: merged.auto_speak_assistant,
      auto_speak_critical_alerts: merged.auto_speak_critical_alerts,
      zero_data_retention: true,
      updated_at: merged.updated_at,
    });
    return merged;
  }

  async function generateBriefing(scope, body) {
    if (!body || typeof body !== 'object') throw new HttpError(400, 'invalid briefing request');
    const text = cleanSpokenText(body.text);
    if (!text) throw new HttpError(400, 'text is required');
    if (text.length > 4000) throw new HttpError(400, 'text exceeds 4000 character limit');

    const current = getPreferences(scope);
    const personaId = body.persona ?? current.persona;
    if (!PERSONA_BY_ID.has(personaId)) {
      throw new HttpError(400, `persona must be one of: ${[...PERSONA_BY_ID.keys()].join(', ')}`);
    }
    const language = String(body.language ?? current.language).trim();
    if (!isValidLanguageChoice(language)) {
      throw new HttpError(400, 'language must be 2–64 characters (any BCP-47 locale or language name)');
    }
    const languageStyle = String(body.language_style ?? current.language_style ?? 'Standard Clinical').trim() || 'Standard Clinical';
    if (!isValidLanguageStyle(languageStyle)) {
      throw new HttpError(400, 'language_style must be at most 120 characters');
    }
    const urgency = body.urgency ?? 'routine';
    if (!URGENCY_TIERS.has(urgency)) {
      throw new HttpError(400, 'urgency must be routine, high, or critical');
    }
    const speechRate = body.speech_rate !== undefined ? Number(body.speech_rate) : current.speech_rate;
    if (!Number.isFinite(speechRate) || speechRate < 0.7 || speechRate > 1.3) {
      throw new HttpError(400, 'speech_rate must be between 0.7 and 1.3');
    }

    const persona = PERSONA_BY_ID.get(personaId);
    const script = formatBriefingScript({
      text,
      personaId,
      urgency,
      patientLabel: body.patient_label ?? '',
    });

    const synthesis = {
      persona: persona.id,
      persona_label: persona.label,
      language,
      language_style: languageStyle,
      urgency,
      script,
      pitch: persona.pitch,
      rate: Math.round(persona.baseRate * speechRate * 100) / 100,
      speech_rate_multiplier: Math.round(speechRate * 100) / 100,
      voice_hints: persona.voiceHints,
      preferred_gender: persona.preferredGender,
      zero_data_retention: true,
      provider: 'device_tts',
      audio_base64: null,
      audio_mime: null,
    };

    // Optional neural TTS routing (ElevenLabs Multilingual v2 -> OpenAI TTS -> device_tts fallback)
    if (elevenLabsApiKey && typeof fetchImpl === 'function') {
      try {
        const url = `https://api.elevenlabs.io/v1/text-to-speech/${encodeURIComponent(persona.elevenLabsVoiceId)}?enable_logging=false`;
        const resp = await fetchImpl(url, {
          method: 'POST',
          headers: {
            'xi-api-key': elevenLabsApiKey,
            'Content-Type': 'application/json',
            Accept: 'audio/mpeg',
          },
          body: JSON.stringify({
            text: script,
            model_id: 'eleven_multilingual_v2',
            language_code: language.split('-')[0].toLowerCase(),
          }),
        });
        if (resp.ok) {
          const buf = Buffer.from(await resp.arrayBuffer());
          synthesis.provider = 'elevenlabs_multilingual_v2';
          synthesis.audio_mime = 'audio/mpeg';
          synthesis.audio_base64 = buf.toString('base64');
          return synthesis;
        }
      } catch {
        // Fall through to OpenAI / device_tts fallback.
      }
    }

    if (openaiApiKey && typeof fetchImpl === 'function') {
      try {
        const resp = await fetchImpl('https://api.openai.com/v1/audio/speech', {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${openaiApiKey}`,
            'Content-Type': 'application/json',
            'X-OpenAI-No-Retention': 'true',
          },
          body: JSON.stringify({
            model: 'gpt-4o-mini-tts',
            voice: persona.openaiVoice,
            input: script,
            instructions: `Deliver in ${language} with ${persona.label} persona (${persona.tagline}) and ${languageStyle} style.`,
            speed: speechRate,
          }),
        });
        if (resp.ok) {
          const buf = Buffer.from(await resp.arrayBuffer());
          synthesis.provider = 'openai_tts';
          synthesis.audio_mime = 'audio/mpeg';
          synthesis.audio_base64 = buf.toString('base64');
          return synthesis;
        }
      } catch {
        // Fall through to device_tts fallback.
      }
    }

    return synthesis;
  }

  return { getCatalog, getPreferences, updatePreferences, generateBriefing };
}
