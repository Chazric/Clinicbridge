import { MAX_SEATS, PLANS, TRIAL_DAYS } from './billing.js';
import { PRESET_LANGUAGE_STYLES, PRESET_LANGUAGES, VOICE_PERSONAS } from './voice.js';

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const usd = (cents) => '$' + (cents / 100).toLocaleString('en-US', { maximumFractionDigits: 0 });
const SUPPORT = 'redreishilife+clinicbridge@gmail.com';

const page = (title, body) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(title)}</title><style>
body{margin:0;background:#0b2545;color:#e2e8f0;font:16px/1.5 system-ui,sans-serif}main{max-width:640px;margin:0 auto;padding:32px 20px}
h1{font-size:26px;margin:0 0 8px}h2{font-size:18px}.card{background:#13315c;border-radius:14px;padding:20px;margin:16px 0}
.plans{display:flex;gap:12px;flex-wrap:wrap}.plan{flex:1;min-width:220px;border:2px solid #1f4e79;border-radius:12px;padding:14px;cursor:pointer}
.plan input{margin-right:8px}.price{font-size:28px;font-weight:700;color:#5eead4}label{display:block;margin:12px 0 4px}
input[type=email],input[type=number],input[type=text]{width:100%;box-sizing:border-box;padding:12px;border-radius:10px;border:0;font-size:16px}
button{margin-top:16px;width:100%;padding:14px;border:0;border-radius:12px;background:#14b8a6;color:#04223a;font-weight:700;font-size:16px;cursor:pointer}
.key{font:700 24px ui-monospace,monospace;letter-spacing:2px;background:#04223a;padding:16px;border-radius:10px;text-align:center;color:#5eead4;user-select:all}
small,.muted{color:#94a3b8}a{color:#5eead4}.err{color:#fca5a5}</style></head><body><main>${body}
<p class="muted"><small>RED REISHI LLC · <a href="mailto:${SUPPORT}">${SUPPORT}</a> · <a href="https://chazric.github.io/Clinicbridge/support.html">Support</a> · <a href="https://chazric.github.io/Clinicbridge/terms.html">Terms</a> · <a href="https://chazric.github.io/Clinicbridge/privacy.html">Privacy</a><br>
Billing is handled by Stripe. No patient information is ever sent to this site.</small></p></main></body></html>`;

export const pricingPage = () => page('ClinicBridge AI — clinician licences', `
<h1>ClinicBridge AI licences</h1><p>Interpreter safety, Clinical Truth Ledger and accountable handoff for your clinicians.
The synthetic demo in the app is always free; a licence lets a clinician record real encounters.</p>
<form class="card" id="f"><h2>Choose a plan</h2><div class="plans">
<label class="plan"><input type="radio" name="plan" value="monthly" checked><span class="price">${usd(PLANS.monthly.amount)}</span> per clinician / month</label>
<label class="plan"><input type="radio" name="plan" value="annual"><span class="price">${usd(PLANS.annual.amount)}</span> per clinician / year<br><small>2 months free</small></label></div>
<label for="seats">Clinicians (1 seat = 1 clinician device, up to ${MAX_SEATS})</label><input id="seats" name="seats" type="number" min="1" max="${MAX_SEATS}" value="1" required>
<label for="email">Billing email</label><input id="email" name="email" type="email" required autocomplete="email">
<button type="submit">Start ${TRIAL_DAYS}-day free trial</button><p id="e" class="err"></p>
<small>You won't be charged until the ${TRIAL_DAYS}-day trial ends; the subscription then renews automatically until cancelled. Cancel anytime from "Manage subscription". By starting a trial you agree to the <a href="https://chazric.github.io/Clinicbridge/terms.html">Terms of Service</a>.</small></form>
<div class="card"><h2>Hospitals and health systems</h2><p>More than ${MAX_SEATS} clinicians, EHR integration, SSO or a BAA/DPA: <a href="mailto:${SUPPORT}?subject=ClinicBridge%20enterprise">contact us for enterprise pricing</a>.</p></div>
<p><a href="/manage">Manage an existing subscription</a> · <a href="/voice">AI Doctor Voice Briefings &amp; Alerts</a></p>
<script>document.getElementById('f').onsubmit=async function(ev){ev.preventDefault();var e=document.getElementById('e');e.textContent='';
var b=ev.target.querySelector('button');b.disabled=true;try{var fd=new FormData(ev.target);
var r=await fetch('/v1/billing/checkout',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({plan:fd.get('plan'),seats:fd.get('seats'),email:fd.get('email')})});
var j=await r.json();if(!r.ok)throw new Error(j.error||'Checkout failed');location.href=j.url}catch(x){e.textContent=x.message;b.disabled=false}};</script>`);

export const donePage = (key, email) => page('Your ClinicBridge licence key', `
<h1>Your trial has started</h1><p>Save this licence key now${email ? ` (receipt goes to ${esc(email)})` : ''}. Give it to each clinician on your plan.</p>
<div class="key">${esc(key)}</div>
<div class="card"><h2>Activate on each device</h2><ol><li>Open ClinicBridge AI and unlock it.</li><li>Settings → <b>Licence</b> → <b>Enter licence key</b>.</li><li>Paste the key. Each device uses one seat.</li></ol>
<p class="muted">Lost the key? Email support from your billing address.</p></div>`);

export const cancelPage = () => page('Checkout canceled', '<h1>Checkout canceled</h1><p>No payment was taken.</p><p><a href="/">Back to plans</a></p>');

export const managePage = () => page('Manage subscription', `
<h1>Manage subscription</h1><p>Change seats, update the card, download invoices or cancel.</p>
<form class="card" id="m"><label for="k">Licence key</label><input id="k" type="text" placeholder="CB-XXXX-XXXX-XXXX-XXXX" required autocomplete="off">
<button type="submit">Open billing portal</button><p id="e" class="err"></p></form>
<script>document.getElementById('m').onsubmit=async function(ev){ev.preventDefault();var e=document.getElementById('e');e.textContent='';
try{var r=await fetch('/v1/billing/portal',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({licence_key:document.getElementById('k').value})});
var j=await r.json();if(!r.ok)throw new Error(j.error||'Not found');location.href=j.url}catch(x){e.textContent=x.message}};</script>`);

export const errorPage = (msg) => page('ClinicBridge billing', `<h1>Something went wrong</h1><p>${esc(msg)}</p><p><a href="/">Back to plans</a></p>`);

export const voicePage = () => page('ClinicBridge AI — Voice Briefings & Alerts', `
<h1>AI Assistant Doctor — Multilingual Voice Briefings &amp; Alerts</h1>
<p>Choose your voice persona, any language, and any language style or dialect for ClinicBridge AI Doctor briefings and critical clinical alerts. Zero data retention enforced.</p>
<div class="card">
  <h2>1. Voice Persona</h2>
  <div class="plans" id="personas">
    ${VOICE_PERSONAS.map((p, i) => `
      <label class="plan">
        <input type="radio" name="persona" value="${esc(p.id)}"${i === 3 ? ' checked' : ''}>
        <strong>${esc(p.label)}</strong><br><small>${esc(p.tagline)}</small>
      </label>`).join('')}
  </div>
  <h2>2. Language &amp; Style (Any Language / Any Style)</h2>
  <label for="langPreset">Preset language</label>
  <select id="langPreset" style="width:100%;padding:12px;border-radius:10px;border:0;font-size:16px">
    ${PRESET_LANGUAGES.map((l) => `<option value="${esc(l.code)}">${esc(l.label)} (${esc(l.code)})</option>`).join('')}
  </select>
  <label for="customLang">Or type any custom language / BCP-47 locale (e.g. en-IE, es-MX, fr-CA, Yoruba, Cajun French)</label>
  <input id="customLang" type="text" placeholder="Leave blank to use preset above">
  <label for="stylePreset">Language style / dialect / register</label>
  <select id="stylePreset" style="width:100%;padding:12px;border-radius:10px;border:0;font-size:16px">
    ${PRESET_LANGUAGE_STYLES.map((s) => `<option value="${esc(s)}">${esc(s)}</option>`).join('')}
  </select>
  <label for="customStyle">Or type any custom style (e.g. Warm South Carolina bedside, Fast-paced ER, Formal Parisian)</label>
  <input id="customStyle" type="text" placeholder="Leave blank to use style above">
  <label for="rate">Speaking speed: <span id="rateVal">1.00x</span></label>
  <input id="rate" type="range" min="0.7" max="1.3" step="0.05" value="1.0" style="width:100%">
  <label><input id="autoSpeak" type="checkbox"> Auto-read AI Doctor responses</label>
  <label><input id="autoAlerts" type="checkbox" checked> Auto-speak critical clinical alerts</label>
  <label for="urgency">Preview urgency</label>
  <select id="urgency" style="width:100%;padding:12px;border-radius:10px;border:0;font-size:16px">
    <option value="routine">Routine Briefing</option>
    <option value="high">High Priority Update</option>
    <option value="critical">Critical Clinical Alert</option>
  </select>
  <label for="sample">Clinical briefing text</label>
  <input id="sample" type="text" value="Patient eGFR dropped to 34. Metformin and NSAID combination flagged for renal safety review.">
  <button type="button" id="previewBtn">Preview Voice Briefing</button>
  <button type="button" id="saveBtn" style="background:#38bdf8">Save Preferences</button>
  <p id="status" class="muted"></p>
  <p id="err" class="err"></p>
</div>
<p><a href="/">Back to ClinicBridge AI</a></p>
<script>
const rateEl = document.getElementById('rate');
const rateVal = document.getElementById('rateVal');
rateEl.oninput = () => { rateVal.textContent = Number(rateEl.value).toFixed(2) + 'x'; };
function currentPayload() {
  const persona = document.querySelector('input[name="persona"]:checked').value;
  const language = document.getElementById('customLang').value.trim() || document.getElementById('langPreset').value;
  const language_style = document.getElementById('customStyle').value.trim() || document.getElementById('stylePreset').value;
  return {
    persona,
    language,
    language_style,
    speech_rate: Number(rateEl.value),
    auto_speak_assistant: document.getElementById('autoSpeak').checked,
    auto_speak_critical_alerts: document.getElementById('autoAlerts').checked,
  };
}
document.getElementById('saveBtn').onclick = async () => {
  const st = document.getElementById('status'), er = document.getElementById('err');
  st.textContent = ''; er.textContent = '';
  try {
    const r = await fetch('/v1/voice/preferences', {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(currentPayload()),
    });
    const j = await r.json();
    if (!r.ok) throw new Error(j.error || 'Save failed');
    st.textContent = 'Saved: ' + j.persona + ' · ' + j.language + ' · ' + j.language_style + ' (zero-data-retention active)';
  } catch (e) { er.textContent = e.message; }
};
document.getElementById('previewBtn').onclick = async () => {
  const st = document.getElementById('status'), er = document.getElementById('err');
  st.textContent = ''; er.textContent = '';
  try {
    const p = currentPayload();
    const r = await fetch('/v1/voice/briefing', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ...p, urgency: document.getElementById('urgency').value, text: document.getElementById('sample').value }),
    });
    const j = await r.json();
    if (!r.ok) throw new Error(j.error || 'Briefing failed');
    st.textContent = '[' + j.persona_label + ' · ' + j.language + ' · ' + j.language_style + '] ' + j.script;
    if (j.audio_base64 && j.audio_mime) {
      new Audio('data:' + j.audio_mime + ';base64,' + j.audio_base64).play();
    } else if ('speechSynthesis' in window) {
      window.speechSynthesis.cancel();
      const u = new SpeechSynthesisUtterance(j.script);
      u.lang = j.language;
      u.pitch = j.pitch;
      u.rate = Math.min(2, Math.max(0.5, j.speech_rate_multiplier));
      window.speechSynthesis.speak(u);
    }
  } catch (e) { er.textContent = e.message; }
};
</script>`);
