import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { buildApp } from '../src/app.js';
import { createVoiceService, formatBriefingScript } from '../src/voice.js';

function startServer() {
  const billing = {
    checkout: async () => ({ url: 'https://checkout.stripe.com/test' }),
    activate: async () => ({ ok: true }),
    deactivate: async () => ({ ok: true }),
    portal: async () => ({ url: 'https://billing.stripe.com/test' }),
    keyForSession: async () => ({ key: 'CB-TEST', email: 'test@example.com' }),
  };
  const app = buildApp({ billing, voice: createVoiceService({ elevenLabsApiKey: '', openaiApiKey: '' }) });
  return new Promise((resolve) => {
    const server = http.createServer(app);
    server.listen(0, '127.0.0.1', () => {
      const { port } = server.address();
      resolve({ server, baseUrl: `http://127.0.0.1:${port}` });
    });
  });
}

test('voice catalog exposes all 4 personas, any language & style support, and zero data retention', async () => {
  const { server, baseUrl } = await startServer();
  try {
    const res = await fetch(`${baseUrl}/v1/voice/catalog`);
    assert.equal(res.status, 200);
    assert.equal(res.headers.get('cache-control'), 'no-store');
    const body = await res.json();
    const ids = body.personas.map((p) => p.id);
    assert.deepEqual(ids, ['sultry_female', 'sultry_male', 'military_tactical', 'executive_neutral']);
    assert.equal(body.any_language_supported, true);
    assert.equal(body.any_style_supported, true);
    assert.equal(body.zero_data_retention, true);
    assert.ok(body.preset_languages.length >= 18);
    assert.ok(body.preset_language_styles.length >= 8);
  } finally {
    server.close();
  }
});

test('voice preferences enforce clinic/user RLS isolation and accept any language & custom style', async () => {
  const { server, baseUrl } = await startServer();
  try {
    const putA = await fetch(`${baseUrl}/v1/voice/preferences`, {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        'x-clinic-id': 'clinic-alpha',
        'x-user-id': 'dr-1',
      },
      body: JSON.stringify({
        persona: 'sultry_female',
        language: 'fr-CA',
        language_style: 'Warm Québécois Bedside',
        speech_rate: 0.95,
        auto_speak_assistant: true,
        auto_speak_critical_alerts: true,
      }),
    });
    assert.equal(putA.status, 200);
    const savedA = await putA.json();
    assert.equal(savedA.persona, 'sultry_female');
    assert.equal(savedA.language, 'fr-CA');
    assert.equal(savedA.language_style, 'Warm Québécois Bedside');
    assert.equal(savedA.zero_data_retention, true);

    // Different clinic/user must remain isolated at defaults
    const getB = await fetch(`${baseUrl}/v1/voice/preferences`, {
      headers: { 'x-clinic-id': 'clinic-beta', 'x-user-id': 'dr-2' },
    });
    const prefsB = await getB.json();
    assert.equal(prefsB.persona, 'executive_neutral');
    assert.equal(prefsB.language, 'en-US');

    // Disabling zero-data-retention is rejected
    const bad = await fetch(`${baseUrl}/v1/voice/preferences`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ zero_data_retention: false }),
    });
    assert.equal(bad.status, 400);
  } finally {
    server.close();
  }
});

test('voice briefing formats all 4 personas and serves /voice web studio', async () => {
  const { server, baseUrl } = await startServer();
  try {
    const res = await fetch(`${baseUrl}/v1/voice/briefing`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        persona: 'military_tactical',
        language: 'es-MX',
        language_style: 'Fast-Paced ER Tactical',
        urgency: 'critical',
        text: 'Patient potassium 6.4 with ECG peaking.',
      }),
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.persona, 'military_tactical');
    assert.equal(body.persona_label, 'Military Tactical');
    assert.equal(body.language, 'es-MX');
    assert.equal(body.language_style, 'Fast-Paced ER Tactical');
    assert.equal(body.provider, 'device_tts');
    assert.equal(body.zero_data_retention, true);
    assert.match(body.script, /PRIORITY ALPHA CLINICAL ALERT/);
    assert.match(body.script, /potassium 6\.4/);

    const sultryScript = formatBriefingScript({
      text: 'eGFR 34 detected.',
      personaId: 'sultry_male',
      urgency: 'high',
    });
    assert.match(sultryScript, /Doctor, priority update/);

    const pageRes = await fetch(`${baseUrl}/voice`);
    assert.equal(pageRes.status, 200);
    const html = await pageRes.text();
    assert.match(html, /Sexy Woman/);
    assert.match(html, /Sexy Man/);
    assert.match(html, /Military Tactical/);
    assert.match(html, /Executive/);
    assert.match(html, /Any Language \/ Any Style/);
  } finally {
    server.close();
  }
});
