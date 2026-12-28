// Structured bedside physical assessment playbooks (Look · Feel · Listen)
// and contextual Blood Pressure / Hydration & Titration reference.
//
// Educational and documentation aid for clinicians. Does not provide
// automated diagnoses or replace clinical judgment.

enum AssessmentSystem {
  cardiovascular('Cardio', 'Cardiovascular'),
  respiratory('Resp', 'Respiratory'),
  abdominal('Abdomen', 'Abdominal'),
  musculoskeletal('MSK', 'Musculoskeletal'),
  entSwallowing('ENT & Swallow', 'ENT & Swallowing'),
  neurology('Neuro', 'Neurology'),
  dermatology('Derm', 'Dermatology'),
  influenzaHydration('Flu & Hydration', 'Influenza A & Bedside Hydration'),
  bpHydration('BP & Hydration', 'BP, Hydration & Titration'),
  general('General', 'Bedside Routine');

  const AssessmentSystem(this.shortLabel, this.label);
  final String shortLabel;
  final String label;
}

enum CareSetting {
  er('ER', 'Emergency Department'),
  office('Office', 'Private Office'),
  bedside('Bedside', 'Hospital Bedside'),
  all('All', 'All Settings');

  const CareSetting(this.shortLabel, this.label);
  final String shortLabel;
  final String label;
}

enum ExamModality {
  look('Look', 'Visual Assessment (Inspect)'),
  feel('Feel', 'Tactile Assessment (Palpate)'),
  listen('Listen', 'Auditory Assessment (Naked Ear & Stethoscope)'),
  guidance('Guidance', 'Clinical Habits & Safety');

  const ExamModality(this.shortLabel, this.label);
  final String shortLabel;
  final String label;
}

class AssessmentCue {
  const AssessmentCue({
    required this.id,
    required this.system,
    required this.setting,
    required this.modality,
    required this.title,
    required this.technique,
    required this.clinicalMeaning,
    this.redFlag = false,
    this.urgentHint,
  });

  final String id;
  final AssessmentSystem system;
  final CareSetting setting;
  final ExamModality modality;
  final String title;
  final String technique;
  final String clinicalMeaning;
  final bool redFlag;
  final String? urgentHint;
}

class ExamSequenceHabit {
  const ExamSequenceHabit({
    required this.steps,
    required this.summary,
    this.isSpecialOrder = false,
  });

  final List<String> steps;
  final String summary;
  final bool isSpecialOrder;
}

ExamSequenceHabit examSequenceForSystem(AssessmentSystem system) {
  if (system == AssessmentSystem.abdominal) {
    return const ExamSequenceHabit(
      steps: ['1. Look (Inspect)', '2. Listen (Auscultate FIRST)', '3. Feel (Palpate)'],
      summary:
          'Abdomen exception: always auscultate before palpating so bowel motility and vascular bruits are not altered by touch.',
      isSpecialOrder: true,
    );
  }
  if (system == AssessmentSystem.influenzaHydration) {
    return const ExamSequenceHabit(
      steps: ['1. Droplet Precautions', '2. Central Turgor (<2s)', '3. Paired Hydration & Airway'],
      summary:
          'Maintain mask hygiene & source control, check central skin turgor (sternum/forehead/subclavicular), and pair with mucosa, vitals, and I&O before labs return.',
    );
  }
  return const ExamSequenceHabit(
    steps: ['1. Look (Inspect)', '2. Feel (Palpate)', '3. Listen (Auscultate)'],
    summary:
        'Core Sequence Habit: pair visual inspection with tactile palpation and auditory stethoscope findings in every system.',
  );
}

enum ManeuverOutcome {
  notTested('Not tested'),
  normal('Normal'),
  abnormal('Abnormal');

  const ManeuverOutcome(this.label);
  final String label;
}

class BedsideManeuver {
  const BedsideManeuver({
    required this.id,
    required this.system,
    required this.name,
    required this.howToPerform,
    required this.expectedVsAbnormal,
    this.abnormalRedFlag = false,
    this.abnormalActionHint,
  });

  final String id;
  final AssessmentSystem system;
  final String name;
  final String howToPerform;
  final String expectedVsAbnormal;
  final bool abnormalRedFlag;
  final String? abnormalActionHint;
}

class SystemOverviewRow {
  const SystemOverviewRow({
    required this.system,
    required this.erFocus,
    required this.officeFocus,
    required this.bedsideFocus,
  });

  final AssessmentSystem system;
  final String erFocus;
  final String officeFocus;
  final String bedsideFocus;
}

class DropletHydrationChecklistItem {
  const DropletHydrationChecklistItem({
    required this.id,
    required this.title,
    required this.detail,
    this.redFlagIfNoted = false,
  });

  final String id;
  final String title;
  final String detail;
  final bool redFlagIfNoted;
}

const coreSystemsOverview = <SystemOverviewRow>[
  SystemOverviewRow(
    system: AssessmentSystem.dermatology,
    erFocus: 'Rapid scan for petechiae, purpura, urticaria, burns, and skin temperature or mottling.',
    officeFocus: 'Full head-to-toe skin, scalp, nail, and lesion border symmetry check under bright light.',
    bedsideFocus: 'Daily inspection of sacrum, heels, IV hubs, surgical dressings, and dependent skin folds.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.neurology,
    erFocus: 'Mental status, pupils, gaze, facial symmetry, pronator drift, speech, and acute focal deficits.',
    officeFocus: 'Cranial nerves II–XII, motor grading, sensory mapping, deep tendon reflexes, gait, and balance.',
    bedsideFocus: 'Serial level-of-consciousness checks, delirium screening, limb drift, and medication effects.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.cardiovascular,
    erFocus: 'Perfusion, capillary refill, central vs. peripheral pulses, JVP, and acute murmurs or rubs.',
    officeFocus: 'PMI palpation, bilateral radial/pedal pulses, and four-valve auscultation with diaphragm and bell.',
    bedsideFocus: 'Telemetry correlation, daily weight and pitting edema trend, line sites, and dynamic heart sounds.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.respiratory,
    erFocus: 'Tripod posture, accessory muscles, tracheal alignment, crepitus, absent breath sounds, stridor, wheezing.',
    officeFocus: 'Clubbing, AP:transverse diameter, T9–T10 expansion, tactile fremitus, ladder auscultation.',
    bedsideFocus: 'O2/vent settings, sputum, chest tube sites, upright/rolled lung base auscultation for crackles or rubs.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.abdominal,
    erFocus: 'Distension, Cullen/Grey Turner bruising, auscultate before palpating, guarding, rigidity, pulsatile mass.',
    officeFocus: 'Contour, hernias, 4-quadrant & aorta/renal auscultation before light (1–2 cm) and deep palpation.',
    bedsideFocus: 'Shift distension trend, incisions/drains/ostomy, returning bowel sounds, ascites, bladder distension.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.musculoskeletal,
    erFocus: 'Gross deformity, open wounds, neurovascular checks before/after motion, compartment firmness; defer ROM if unstable.',
    officeFocus: 'Gait, posture, joint warmth/effusion, active then passive ROM with crepitus check, 0–5 strength.',
    bedsideFocus: 'Splints/boots, asymmetric calf circumference, focal cord tenderness, joint temp, safe transfer readiness.',
  ),
  SystemOverviewRow(
    system: AssessmentSystem.entSwallowing,
    erFocus: 'Drooling, muffled "hot potato" voice, stridor, trismus, unilateral neck swelling; CN IX/X before oral meds.',
    officeFocus: 'Otoscopy (pinna up & back), frontal/maxillary sinuses, cervical nodes, palate elevation, dry swallow.',
    bedsideFocus: 'Ear fullness, postnasal drainage, upright 90° bedside water swallow screen; pause PO & consult SLP if cues appear.',
  ),
];

const dropletHydrationChecklist = <DropletHydrationChecklistItem>[
  DropletHydrationChecklistItem(
    id: 'flu_waste_bag',
    title: 'Dedicated lined waste bag',
    detail: 'Place a no-touch lined drop bag within reach for damp masks and used tissues.',
  ),
  DropletHydrationChecklistItem(
    id: 'flu_spare_masks',
    title: 'Spare dry surgical masks',
    detail: 'Keep extra masks at the bedside; swap immediately after heavy coughing dampens a mask, using hand hygiene and touching only ear loops or ties.',
  ),
  DropletHydrationChecklistItem(
    id: 'flu_central_turgor',
    title: 'Central skin turgor check',
    detail: 'Test recoil over the sternum, forehead, or below the collarbone (not the back of the hand).',
  ),
  DropletHydrationChecklistItem(
    id: 'flu_paired_hydration',
    title: 'Paired hydration clues',
    detail: 'Check oral mucosa moisture, axillary dryness, vital signs/orthostatics, and urine output alongside skin turgor.',
  ),
  DropletHydrationChecklistItem(
    id: 'flu_airway_ear_flank',
    title: 'Airway, ear, and flank check',
    detail: 'Note uneven swallowing, voice change, ear fullness, substernal chest tightness, and costovertebral angle (CVA) tenderness.',
    redFlagIfNoted: true,
  ),
];

String formatDropletHydrationLedgerEntry({
  required Set<String> completedIds,
  required bool delayedTurgor,
  required bool airwayEarFlankConcern,
  String note = '',
}) {
  final checked = [
    for (final item in dropletHydrationChecklist)
      if (completedIds.contains(item.id)) item.title,
  ];
  final parts = <String>[
    'Influenza A Droplet Precautions & Bedside Hydration',
    'Central skin turgor: ${delayedTurgor ? 'Delayed recoil (>=2s) — RED FLAG' : 'Normal recoil (<2s)'}',
    if (airwayEarFlankConcern)
      'Airway/ear/flank concern flagged (uneven swallowing, voice change, ear fullness, chest tightness, or CVA tenderness) — RED FLAG',
    if (checked.isNotEmpty) 'Checklist verified (${checked.length}/${dropletHydrationChecklist.length}): ${checked.join('; ')}',
    if (note.trim().isNotEmpty) 'Notes: ${note.trim()}',
  ];
  return parts.join(' · ');
}

class BpTriggerOption {
  const BpTriggerOption({
    required this.id,
    required this.label,
    required this.summary,
  });

  final String id;
  final String label;
  final String summary;
}

const bpTriggerOptions = <BpTriggerOption>[
  BpTriggerOption(
    id: 'pain_stress',
    label: 'Pain / Stress',
    summary:
        'Pain, emotional stress, or temperature shifts trigger exaggerated vasoconstriction (e.g., sickle cell crisis) or autonomic dysregulation (lupus cerebritis).',
  ),
  BpTriggerOption(
    id: 'dehydration',
    label: 'Dehydration',
    summary:
        'Thickens blood in sickle cell disease and strains kidneys in lupus, activating renin-angiotensin vasoconstriction.',
  ),
  BpTriggerOption(
    id: 'fluid_overload',
    label: 'Fluid Retention',
    summary:
        'Excess retained fluid raises intravascular volume and arterial pressure.',
  ),
  BpTriggerOption(
    id: 'sodium_diet',
    label: 'High Sodium / Diet',
    summary:
        'Processed or restaurant sodium drives fluid retention and elevates pressure in narrowed/inflamed vessels.',
  ),
  BpTriggerOption(
    id: 'exertion',
    label: 'Exertion / Fatigue',
    summary:
        'Sudden intense exertion, fatigue, or pushing through pain causes transient surges in heart rate and vascular resistance.',
  ),
  BpTriggerOption(
    id: 'steroids_nsaids',
    label: 'Steroids / NSAIDs',
    summary:
        'Corticosteroids (prednisone, methylprednisolone), NSAIDs, and certain immunosuppressants cause sodium/fluid retention and BP spikes.',
  ),
  BpTriggerOption(
    id: 'post_bp_med',
    label: 'Post-BP Med',
    summary:
        'Reading taken after scheduled antihypertensive dose — useful for evaluating low baseline or titration needs.',
  ),
];

class BpContextAssessment {
  const BpContextAssessment({
    required this.formattedValue,
    required this.belowHoldThreshold,
    required this.hypertensiveUrgency,
    this.advisory,
  });

  final String formattedValue;
  final bool belowHoldThreshold;
  final bool hypertensiveUrgency;
  final String? advisory;
}

BpContextAssessment evaluateBpContext({
  required int systolic,
  required int diastolic,
  int? heartRate,
  int? holdSbp,
  Set<String> triggerIds = const {},
  String note = '',
}) {
  final belowHold = holdSbp != null && systolic < holdSbp;
  final crisis = systolic >= 180 || diastolic >= 120;
  final triggers = [
    for (final t in bpTriggerOptions)
      if (triggerIds.contains(t.id)) t.label,
  ];

  final parts = <String>[
    'BP $systolic/$diastolic mmHg',
    if (heartRate != null) 'HR $heartRate bpm',
    if (holdSbp != null) 'Hold parameter: SBP < $holdSbp mmHg',
    if (triggers.isNotEmpty) 'Context: ${triggers.join(', ')}',
    if (note.trim().isNotEmpty) 'Notes: ${note.trim()}',
  ];

  String? advisory;
  if (belowHold) {
    advisory =
        'SBP $systolic mmHg is below documented hold parameter ($holdSbp mmHg). '
        'Review with prescribing clinician before administering BP-lowering doses; never stop beta-blockers or clonidine abruptly without medical guidance.';
  } else if (crisis) {
    advisory =
        'Markedly elevated reading ($systolic/$diastolic mmHg). Re-check with proper cuff size/rest and evaluate urgently for end-organ symptoms.';
  }

  return BpContextAssessment(
    formattedValue: parts.join(' · '),
    belowHoldThreshold: belowHold,
    hypertensiveUrgency: crisis,
    advisory: advisory,
  );
}

List<CareSetting> settingsForSystem(AssessmentSystem system) {
  switch (system) {
    case AssessmentSystem.cardiovascular:
    case AssessmentSystem.respiratory:
    case AssessmentSystem.abdominal:
    case AssessmentSystem.musculoskeletal:
    case AssessmentSystem.entSwallowing:
    case AssessmentSystem.neurology:
    case AssessmentSystem.dermatology:
      return const [CareSetting.er, CareSetting.office, CareSetting.bedside];
    case AssessmentSystem.influenzaHydration:
    case AssessmentSystem.general:
    case AssessmentSystem.bpHydration:
      return const [CareSetting.all];
  }
}

List<BedsideManeuver> maneuversFor(AssessmentSystem system) {
  return bedsideManeuvers.where((m) => m.system == system).toList();
}

List<AssessmentCue> cuesFor({
  required AssessmentSystem system,
  CareSetting? setting,
  ExamModality? modality,
  bool redFlagsOnly = false,
}) {
  return assessmentCues.where((c) {
    if (c.system != system) return false;
    if (setting != null && setting != CareSetting.all && c.setting != setting) {
      return false;
    }
    if (modality != null && c.modality != modality) return false;
    if (redFlagsOnly && !c.redFlag) return false;
    return true;
  }).toList();
}

String formatAssessmentLedgerEntry({
  required AssessmentSystem system,
  required CareSetting setting,
  required List<AssessmentCue> flaggedCues,
  Map<String, ManeuverOutcome> maneuverOutcomes = const {},
  String freeNote = '',
}) {
  final header = '${system.label} (${setting.label})';
  final lines = <String>[
    for (final c in flaggedCues)
      '[${c.modality.shortLabel}${c.redFlag ? ' · RED FLAG' : ''}] ${c.title}',
  ];
  for (final m in maneuversFor(system)) {
    final outcome = maneuverOutcomes[m.id];
    if (outcome != null && outcome != ManeuverOutcome.notTested) {
      final flag = outcome == ManeuverOutcome.abnormal && m.abnormalRedFlag ? ' · RED FLAG' : '';
      lines.add('[Maneuver · ${outcome.label}$flag] ${m.name}');
    }
  }
  final body = lines.isEmpty ? 'Routine exam reviewed — no flagged cues' : lines.join('; ');
  final extra = freeNote.trim().isEmpty ? '' : ' | Notes: ${freeNote.trim()}';
  return '$header: $body$extra';
}

const assessmentCues = <AssessmentCue>[
  // ==================== CARDIOVASCULAR — ER ====================
  AssessmentCue(
    id: 'cv_er_look_shock_skin',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Perfusion & "shock skin" (mottled knees)',
    technique: 'Scan face, lips, nail beds, and knees from the doorway inward.',
    clinicalMeaning:
        'Pale, gray, ashen skin with lacy purplish-red mottling over kneecaps signals severe vasoconstriction and impending cardiogenic or septic shock.',
    redFlag: true,
    urgentHint: 'Immediate hemodynamic resuscitation & shock workup.',
  ),
  AssessmentCue(
    id: 'cv_er_look_wob_posture',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Work of breathing & posture',
    technique: 'Observe upright/tripod posture, frothy pink sputum, or leaning forward with hands on knees.',
    clinicalMeaning:
        'Bolt-upright gasping with frothy pink sputum indicates flash pulmonary edema; leaning forward for sharp chest pain relief suggests acute pericarditis.',
    redFlag: true,
    urgentHint: 'Prepare NIPPV/oxygen & acute pulmonary edema protocol.',
  ),
  AssessmentCue(
    id: 'cv_er_look_jvd',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Jugular Venous Distension (JVD)',
    technique: 'Inspect right internal jugular vein with stretcher head at 30–45°.',
    clinicalMeaning:
        'Towering JVD to the jawline in a hypotensive patient flags cardiac tamponade, tension pneumothorax, massive RV infarction, or massive PE.',
    redFlag: true,
    urgentHint: 'Urgent bedside ultrasound / obstructive shock evaluation.',
  ),
  AssessmentCue(
    id: 'cv_er_look_extremities',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Extremity ischemia or unilateral DVT',
    technique: 'Compare both arms and legs side-by-side for color, swelling, erythema, and superficial veins.',
    clinicalMeaning:
        'A strikingly pale/white limb signals acute limb ischemia; unilateral calf swelling, redness, and engorged veins point toward DVT and possible PE.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'cv_er_feel_temp_moisture',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Skin temperature & moisture ("warm & dry" vs "cold & clammy")',
    technique: 'Run the dorsal surface (back) of your hand down forearms and shins immediately.',
    clinicalMeaning:
        'Cold, diaphoretic skin indicates massive catecholamine surge — classic for acute MI (STEMI) or cardiogenic shock.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'cv_er_feel_pulses_sym',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Simultaneous radial & femoral/pedal pulses',
    technique: 'Palpate both radials simultaneously, then femoral/pedal pulses for rate, rhythm, symmetry, and strength.',
    clinicalMeaning:
        'Pulse delay/asymmetry with tearing chest/back pain screams acute aortic dissection; irregularly irregular = AFib RVR; <40 bpm = complete heart block; thready = low stroke volume; bounding = early distributive shock / severe AR.',
    redFlag: true,
    urgentHint: 'Check bilateral BPs and evaluate immediately for aortic dissection.',
  ),
  AssessmentCue(
    id: 'cv_er_feel_cap_refill',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Capillary refill (>3 seconds)',
    technique: 'Press firmly on fingertip or knee for 5 seconds and release.',
    clinicalMeaning:
        'Refill >3 seconds confirms poor peripheral perfusion even when blood pressure still appears "normal" (compensated shock).',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'cv_er_feel_precordium',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Precordial heave or thrill',
    technique: 'Place palm/ulnar edge over the left chest wall.',
    clinicalMeaning:
        'Hyperdynamic heave indicates volume overload; a vibratory thrill signals a loud turbulent murmur (e.g., acute post-MI ventricular septal rupture).',
  ),
  AssessmentCue(
    id: 'cv_er_listen_naked_ear',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Naked-ear voice & upper airway',
    technique: 'Listen before placing the stethoscope: full sentences vs 1–2 word dyspnea, audible wet rattling/gurgling.',
    clinicalMeaning:
        '1–2 word speech or audible gurgling confirms severe respiratory distress / pulmonary edema.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'cv_er_listen_valves',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Systematic 4-valve auscultation (Aortic, Pulmonic, Tricuspid, Mitral)',
    technique: 'Lean in close and block ambient ER noise; auscultate all 4 valves (lean patient forward at LLSB for AR/rub).',
    clinicalMeaning:
        'Muffled sounds + hypotension + JVD = Beck\'s triad (tamponade); new harsh holosystolic murmur post-MI = papillary muscle rupture or acute VSD; early diastolic decrescendo + tearing pain = ascending aortic dissection / acute AR; scratchy "walking on snow/leather" = pericardial friction rub.',
    redFlag: true,
    urgentHint: 'Mechanical MI complication, tamponade, or dissection requires urgent escalation.',
  ),
  AssessmentCue(
    id: 'cv_er_listen_lung_bases',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Bibasilar lung crackles (rales)',
    technique: 'Auscultate both posterior lung bases immediately after the heart.',
    clinicalMeaning:
        'Velcro-like bibasilar crackles confirm alveolar fluid backup from left ventricular failure / acute decompensated heart failure.',
    redFlag: true,
  ),

  // ==================== CARDIOVASCULAR — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'cv_off_feel_pmi_pulses',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'PMI palpation & bilateral radial/pedal pulses',
    technique: 'Palpate the point of maximal impulse (5th intercostal space, midclavicular line) and compare bilateral radial and pedal pulses.',
    clinicalMeaning:
        'Laterally displaced or sustained PMI suggests left ventricular hypertrophy or dilation; diminished pedal pulses point toward peripheral arterial disease.',
  ),
  AssessmentCue(
    id: 'cv_off_listen_four_valve',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.office,
    modality: ExamModality.listen,
    title: 'Four-valve auscultation with diaphragm and bell',
    technique: 'Auscultate aortic, pulmonic, tricuspid, and mitral areas systematically using both diaphragm (high-pitched S1/S2, murmurs) and bell (low-pitched S3/S4, mitral stenosis).',
    clinicalMeaning:
        'Establishes baseline heart sounds and detects valvular murmurs, gallops, or split heart sounds in a quiet clinic setting.',
  ),

  // ==================== CARDIOVASCULAR — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'cv_bed_look_telemetry_weight',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Telemetry correlation, daily weight & line sites',
    technique: 'Correlate bedside telemetry rhythm with physical pulse, review daily weight trend, and inspect central/arterial/peripheral line sites.',
    clinicalMeaning:
        'Rapid daily weight gain flags fluid retention before overt pulmonary edema; pulse-telemetry mismatch catches artifact or non-perfusing ectopy.',
  ),
  AssessmentCue(
    id: 'cv_bed_feel_edema_trend',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Dependent pitting edema trend',
    technique: 'Assess pitting depth and recovery over shins, ankles, and sacrum (if bedbound) and compare against prior shifts.',
    clinicalMeaning:
        'Tracks response to diuresis or worsening right-sided heart failure and volume overload.',
  ),
  AssessmentCue(
    id: 'cv_bed_listen_dynamic_sounds',
    system: AssessmentSystem.cardiovascular,
    setting: CareSetting.bedside,
    modality: ExamModality.listen,
    title: 'Dynamic heart sounds across shifts',
    technique: 'Re-auscultate valves and lung bases serially for new S3 gallop, evolving murmurs, or pericardial rubs.',
    clinicalMeaning:
        'A newly appearing S3 gallop or new murmur in an inpatient warrants prompt hemodynamic and echocardiographic evaluation.',
    redFlag: true,
  ),

  // ==================== RESPIRATORY — ER ====================
  AssessmentCue(
    id: 'resp_er_look_wob_doorway',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Doorway work-of-breathing & speech scan',
    technique: 'Scan from the doorway for tripod positioning, nasal flaring, accessory muscle use (sternocleidomastoid and intercostals), pursed-lip breathing, and ability to speak in full sentences.',
    clinicalMeaning:
        'Tripod posture, accessory muscle recruitment, or inability to finish sentences signals impending respiratory fatigue or severe airflow obstruction.',
    redFlag: true,
    urgentHint: 'Prepare supplemental oxygen, bronchodilators, or airway support immediately.',
  ),
  AssessmentCue(
    id: 'resp_er_feel_trachea_crepitus',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Tracheal alignment, subcutaneous emphysema & rib tenderness',
    technique: 'Palpate the trachea at the suprasternal notch for midline alignment and check the chest wall for subcutaneous emphysema (crackling like bubble wrap) or focal rib tenderness.',
    clinicalMeaning:
        'Tracheal deviation with hypotension/absent breath sounds flags tension pneumothorax; subcutaneous crepitus signals air leak from pneumothorax or airway injury.',
    redFlag: true,
    urgentHint: 'Urgent decompression / trauma airway evaluation if tension pneumothorax suspected.',
  ),
  AssessmentCue(
    id: 'resp_er_listen_acute_fields',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Immediate anterior & lateral lung auscultation',
    technique: 'Auscultate anterior and lateral lung fields immediately for absent breath sounds, stridor, or diffuse wheezing.',
    clinicalMeaning:
        'Unilateral absent breath sounds = pneumothorax/hemothorax/effusion; inspiratory stridor = upper airway obstruction; silent chest in asthma = critical bronchospasm.',
    redFlag: true,
  ),

  // ==================== RESPIRATORY — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'resp_off_look_posture_clubbing',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Resting posture, nail clubbing & chest diameter',
    technique: 'Observe resting posture, nail clubbing, anteroposterior-to-transverse chest diameter, and symmetric chest rise during quiet breathing.',
    clinicalMeaning:
        'Increased AP diameter ("barrel chest") suggests chronic hyperinflation/COPD; digital clubbing points to chronic hypoxemia, ILD, bronchiectasis, or malignancy.',
  ),
  AssessmentCue(
    id: 'resp_off_feel_expansion_fremitus',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'T9–T10 posterior chest expansion & tactile fremitus',
    technique: 'Palpate posterior chest expansion with thumbs flanking the spine at T9–T10 and test tactile fremitus with the ulnar edge of your hand while the patient says "ninety-nine."',
    clinicalMeaning:
        'Asymmetric lag flags unilateral effusion, pneumothorax, or lobar collapse; increased fremitus points to consolidation while decreased fremitus suggests fluid or air.',
  ),
  AssessmentCue(
    id: 'resp_off_listen_ladder',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.office,
    modality: ExamModality.listen,
    title: 'Side-to-side ladder auscultation',
    technique: 'Auscultate systematically side-to-side in a ladder pattern down the posterior, lateral, and anterior chest across full inspiration and expiration.',
    clinicalMeaning:
        'Comparing matching left-to-right zones detects subtle focal crackles, localized wheeze, or prolonged expiratory phase.',
  ),

  // ==================== RESPIRATORY — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'resp_bed_look_o2_sputum',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Oxygen device, vent/NIPPV settings & sputum cup',
    technique: 'Note oxygen delivery device, flow rate, ventilator or noninvasive settings, work of breathing at rest, and sputum cup contents.',
    clinicalMeaning:
        'Escalating FiO2/flow requirements or purulent/blood-tinged sputum provide early warning of nosocomial pneumonia, edema, or decompensation.',
  ),
  AssessmentCue(
    id: 'resp_bed_feel_flanks_chest_tube',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Dependent flanks, chest tube integrity & insertion crepitus',
    technique: 'Palpate dependent flanks and posterior bases for localized tenderness, chest tube dressing integrity, or crepitus around insertion sites.',
    clinicalMeaning:
        'Expanding subcutaneous crepitus around a chest tube indicates air leak or dislodgement; flank/pleuritic tenderness may signal effusion or empyema.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'resp_bed_listen_bases_first',
    system: AssessmentSystem.respiratory,
    setting: CareSetting.bedside,
    modality: ExamModality.listen,
    title: 'Upright or rolled lung-base auscultation first',
    technique: 'Auscultate lung bases first while sitting the patient forward (or rolling side-to-side if immobile) to catch fine bibasilar crackles, pleural friction rubs, or worsening consolidation.',
    clinicalMeaning:
        'Dependent bases reveal early heart failure, atelectasis, or hospital-acquired pneumonia before upper fields change.',
  ),

  // ==================== ABDOMINAL — ER ====================
  AssessmentCue(
    id: 'abd_er_look_distension_bruising',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Distension, Cullen/Grey Turner bruising & movement',
    technique: 'Inspect for distension, bruising (Cullen periumbilical or Grey Turner flank discoloration), surgical scars, and whether the patient lies completely still or writhes in pain.',
    clinicalMeaning:
        'Lying completely still signals peritoneal irritation; writhing suggests visceral colic (renal/biliary); Cullen or Grey Turner bruising flags retroperitoneal hemorrhage or severe pancreatitis.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'abd_er_listen_before_touch',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Auscultate bowel sounds & vascular bruits BEFORE palpating',
    technique: 'Listen briefly for bowel sounds or vascular bruits before touching the abdomen.',
    clinicalMeaning:
        'Palpation alters bowel motility and vascular flow; absent bowel sounds suggest ileus/peritonitis while high-pitched rushes suggest obstruction.',
  ),
  AssessmentCue(
    id: 'abd_er_feel_guarding_mass',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Gentle palpation away from pain, guarding & pulsatile mass',
    technique: 'Palpate gently away from the painful area first. Check for involuntary guarding, rigidity, rebound tenderness, or a pulsatile midline mass.',
    clinicalMeaning:
        'Board-like rigidity or involuntary guarding indicates acute peritonitis; a pulsatile midline mass with pain/hypotension raises emergent concern for ruptured AAA.',
    redFlag: true,
    urgentHint: 'Urgent surgical evaluation / bedside vascular ultrasound if AAA or peritonitis suspected.',
  ),

  // ==================== ABDOMINAL — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'abd_off_look_contour_hernia',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Contour, symmetry, peristalsis, hernias & venous flow',
    technique: 'Inspect skin contour, symmetry, visible peristalsis, hernias with gentle head lift, and superficial venous flow direction.',
    clinicalMeaning:
        'Reveals incisional/ventral hernias, asymmetric organomegaly, or collateral venous patterns of portal hypertension.',
  ),
  AssessmentCue(
    id: 'abd_off_listen_four_quad_vessels',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.office,
    modality: ExamModality.listen,
    title: '4-quadrant, aorta & renal artery auscultation (before palpating)',
    technique: 'Auscultate all four quadrants plus the abdominal aorta and renal arteries with the diaphragm and bell before palpating.',
    clinicalMeaning:
        'Renal artery bruits in resistant hypertension suggest renovascular stenosis; aortic bruits warrant vascular follow-up.',
  ),
  AssessmentCue(
    id: 'abd_off_feel_light_to_deep',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Light palpation (1–2 cm) followed by deep organ palpation',
    technique: 'Perform light palpation (1–2 cm) for surface tenderness and tone, followed by deep palpation for organ edges, liver span, spleen tip, and focal masses.',
    clinicalMeaning:
        'Separates abdominal wall tenderness from deeper hepatomegaly, splenomegaly, or intra-abdominal masses.',
  ),

  // ==================== ABDOMINAL — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'abd_bed_look_shift_lines',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Shift distension trend, incisions, drains, ostomy & feeding tubes',
    technique: 'Compare abdominal distension against prior shifts, inspect surgical incisions, drains, ostomy output, and feeding tube sites.',
    clinicalMeaning:
        'Catches early wound dehiscence, drain output changes, stoma ischemia, or feeding tube dislodgement.',
  ),
  AssessmentCue(
    id: 'abd_bed_listen_postop_ileus',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.bedside,
    modality: ExamModality.listen,
    title: 'Serial pre-palpation auscultation for returning bowel sounds',
    technique: 'Auscultate prior to palpation to track returning bowel sounds post-operatively or during ileus resolution.',
    clinicalMeaning:
        'Tracks bowel recovery alongside flatus/stool passage before advancing diet.',
  ),
  AssessmentCue(
    id: 'abd_bed_feel_dressings_ascites_bladder',
    system: AssessmentSystem.abdominal,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Gentle palpation around dressings, ascites & bladder distension',
    technique: 'Palpate gently around dressings and lines for new firmness, fluid wave or shifting dullness in ascites, bladder distension, or escalating guarding.',
    clinicalMeaning:
        'Identifies post-op hematoma, worsening ascites, urinary retention, or evolving peritoneal signs.',
    redFlag: true,
  ),

  // ==================== MUSCULOSKELETAL — ER ====================
  AssessmentCue(
    id: 'msk_er_look_deformity_wounds',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Gross deformity, open wounds, shortening & asymmetry',
    technique: 'Inspect exposed limbs for gross deformity, open wounds, shortening or external rotation, swelling, ecchymosis, and asymmetry.',
    clinicalMeaning:
        'Shortened externally rotated leg signals hip fracture; open wounds over a fracture constitute an orthopedic surgical emergency.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'msk_er_feel_compartment_nv',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Bony step-offs, compartment firmness & neurovascular check',
    technique: 'Palpate bony landmarks, joint lines, and muscle compartments for focal step-offs, warmth, crepitus, or tense compartment firmness, confirming distal pulses, capillary refill, and sensation before and after any movement.',
    clinicalMeaning:
        'Tense, painful compartment or loss of distal pulses/sensation flags acute compartment syndrome or vascular compromise.',
    redFlag: true,
    urgentHint: 'Emergent orthopedic/vascular escalation if compartment syndrome or pulseless limb suspected.',
  ),
  AssessmentCue(
    id: 'msk_er_guidance_defer_rom',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.er,
    modality: ExamModality.guidance,
    title: 'Defer full ROM until fracture or unstable spine is cleared',
    technique: 'Immobilize suspected fractures or unstable spine injuries and defer full range-of-motion testing until imaging/clearance is complete.',
    clinicalMeaning:
        'Prevents secondary neurovascular or spinal cord injury during acute evaluation.',
    redFlag: true,
  ),

  // ==================== MUSCULOSKELETAL — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'msk_off_look_gait_alignment',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Gait, posture, spinal alignment & joint contour',
    technique: 'Observe gait, posture, spinal alignment, muscle bulk symmetry, and joint contour from standing to seated positions.',
    clinicalMeaning:
        'Antalgic limp, pelvic tilt, scoliosis, or focal muscle wasting guides targeted regional joint and nerve testing.',
  ),
  AssessmentCue(
    id: 'msk_off_feel_joints_rom_strength',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Joint palpation, active → passive ROM & 0–5 strength testing',
    technique: 'Palpate major joints and periarticular tendons for warmth, synovial thickening, effusion, bony nodules, and point tenderness. Guide active range of motion first, then gentle passive ROM (feeling and listening with your hand for crepitus), followed by resisted strength testing (0–5 scale).',
    clinicalMeaning:
        'Distinguishes inflammatory synovitis, osteoarthritis crepitus, tendon weakness (limited active, full passive), and capsular restriction (loss of both).',
  ),

  // ==================== MUSCULOSKELETAL — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'msk_bed_look_splints_calf_skin',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Limb positioning, splints, asymmetric edema & pressure points',
    technique: 'Check limb positioning, anti-rotation boots or splints, dependent edema asymmetry (measure calf circumference when unilateral swelling appears), and skin over pressure points.',
    clinicalMeaning:
        'Unilateral calf swelling warrants DVT evaluation; boot/splint pressure points prevent heel and malleolar breakdown.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'msk_bed_feel_calves_joints_contractures',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Calf cord tenderness, side-to-side joint temp & contractures',
    technique: 'Palpate calves gently for focal cord tenderness or warmth, compare joint temperature side to side, and note contractures or guarding during repositioning.',
    clinicalMeaning:
        'Warmth/cord tenderness points to DVT; hot swollen joint flags septic arthritis or acute crystal flare.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'msk_bed_guidance_mobility',
    system: AssessmentSystem.musculoskeletal,
    setting: CareSetting.bedside,
    modality: ExamModality.guidance,
    title: 'Safe bed mobility, transfer strength & assistive device readiness',
    technique: 'Assess safe bed mobility, transfer strength, and assistive device readiness alongside nursing and physical/occupational therapy notes.',
    clinicalMeaning:
        'Reduces inpatient falls and supports safe discharge planning.',
  ),

  // ==================== ENT & SWALLOWING — ER ====================
  AssessmentCue(
    id: 'ent_er_look_airway_red_flags',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Airway & deep-neck red flags (drooling, trismus, swelling)',
    technique: 'Screen immediately for drooling, pooling secretions, muffled "hot potato" voice, stridor, trismus (restricted mouth opening), or unilateral neck swelling. Inspect the oropharynx gently without forcing a tongue blade if epiglottitis is suspected, and check uvula midline position and tonsillar symmetry.',
    clinicalMeaning:
        'Signals epiglottitis, peritonsillar/retropharyngeal abscess, or deep-neck space infection with imminent airway compromise.',
    redFlag: true,
    urgentHint: 'Do NOT force a tongue blade if epiglottitis suspected; immediate airway & ENT readiness.',
  ),
  AssessmentCue(
    id: 'ent_er_listen_cn_ix_x_before_po',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.er,
    modality: ExamModality.listen,
    title: 'Evaluate CN IX & X before any oral fluids or medications',
    technique: 'Assess voice clarity, soft palate elevation, and airway protection (cranial nerves IX and X) prior to offering any oral liquids or pills.',
    clinicalMeaning:
        'Prevents silent aspiration and airway compromise in acute stroke, edema, or deep-neck inflammation.',
    redFlag: true,
  ),

  // ==================== ENT & SWALLOWING — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'ent_off_look_otoscopy_palate',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Otoscopy, soft palate elevation ("ahh") & dry swallow',
    technique: 'Inspect external ears and perform otoscopy (pulling pinna up and back in adults) to check tympanic membrane translucency, light reflex, air-fluid levels, bubbles, or bulging. Observe soft palate elevation ("ahh"), gag symmetry when indicated, and laryngeal rise during a dry swallow.',
    clinicalMeaning:
        'Detects middle-ear effusion or acute otitis media and screens glossopharyngeal/vagus motor symmetry.',
  ),
  AssessmentCue(
    id: 'ent_off_feel_sinuses_nodes',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Frontal/maxillary sinuses & cervical lymph nodes',
    technique: 'Palpate frontal and maxillary sinuses and anterior/posterior cervical lymph nodes for tenderness or asymmetry.',
    clinicalMeaning:
        'Localized sinus tenderness supports acute sinusitis; tender mobile nodes suggest reactive infection whereas firm fixed nodes warrant further workup.',
  ),

  // ==================== ENT & SWALLOWING — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'ent_bed_look_evolution_swallow',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Track ear fullness, postnasal drainage & uneven swallowing',
    technique: 'Track ear fullness, muffled hearing, thick postnasal drainage, and uneven swallowing across shifts as upper respiratory inflammation evolves.',
    clinicalMeaning:
        'Evolving dysphagia or muffled voice during inpatient respiratory illness signals rising aspiration or airway risk.',
  ),
  AssessmentCue(
    id: 'ent_bed_listen_bedside_swallow',
    system: AssessmentSystem.entSwallowing,
    setting: CareSetting.bedside,
    modality: ExamModality.listen,
    title: 'Upright 90° bedside swallow screen & aspiration cues',
    technique: 'Sit the patient upright at 90 degrees for any bedside swallow screen, watching for delayed initiation, asymmetric effort, wet or gurgly voice quality, or coughing after small sips of water.',
    clinicalMeaning:
        'Coughing, throat clearing, or wet/gurgly voice indicates aspiration risk — pause oral intake and request a formal speech-language pathology (SLP) swallow evaluation.',
    redFlag: true,
    urgentHint: 'Pause oral intake (NPO) and request formal SLP swallow evaluation if aspiration cues appear.',
  ),

  // ==================== INFLUENZA A DROPLET PRECAUTIONS & HYDRATION ====================
  AssessmentCue(
    id: 'flu_guidance_droplet_hygiene',
    system: AssessmentSystem.influenzaHydration,
    setting: CareSetting.all,
    modality: ExamModality.guidance,
    title: 'Droplet Precautions & Mask Hygiene (Influenza A)',
    technique: 'Maintain Droplet Precautions for 7 days after symptom onset or until 24 hours after fever and respiratory symptoms resolve, whichever is longer. Staff wear a surgical or procedure mask on room entry and use dedicated single-patient equipment (e.g., disposable BP cuff) whenever possible. Provide a fresh, dry surgical mask and tissues for source control whenever the patient leaves the room.',
    clinicalMeaning:
        'Prevents nosocomial influenza transmission to staff and high-risk inpatients.',
  ),
  AssessmentCue(
    id: 'flu_feel_central_turgor_hydration',
    system: AssessmentSystem.influenzaHydration,
    setting: CareSetting.all,
    modality: ExamModality.feel,
    title: 'Bedside Hydration Assessment Before Labs Return (Central Turgor)',
    technique: 'Pinch skin gently over the sternum, forehead, or subclavicular area rather than the back of the hand (where age-related loss of elasticity mimics tenting). Normal recoil occurs in under 2 seconds. Pair with mucous membrane moisture, axillary dryness, HR, BP, orthostatic changes, and intake-and-output totals.',
    clinicalMeaning:
        'Reduced elasticity in adults over 65 can mimic dehydration and edema can mask poor turgor; pairing central turgor with mucosa, vitals, and I&O guides prompt oral or ordered IV hydration while chemistry labs are pending.',
    redFlag: true,
  ),

  // ==================== NEUROLOGY — ER ====================
  AssessmentCue(
    id: 'neuro_er_look_posture',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Resting posture, asymmetry & subtle seizures',
    technique: 'Observe the patient for 30 seconds before touching: limbs, face, posturing, and eye/lip/finger movements.',
    clinicalMeaning:
        'Externally rotated leg, limp arm, or flattened nasolabial fold = hemiplegia/stroke; decerebrate/decorticate posturing = brainstem/hemispheric compression; rhythmic eye twitching, lip smacking, or finger tapping = non-convulsive status epilepticus.',
    redFlag: true,
    urgentHint: 'Activate stroke/neuro emergency pathway immediately.',
  ),
  AssessmentCue(
    id: 'neuro_er_look_pupils_gaze',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Forced gaze preference & pupils',
    technique: 'Check eye alignment and pupil size/reactivity immediately.',
    clinicalMeaning:
        'Eyes "looking toward the lesion" in hemispheric stroke (away from active seizure focus); single dilated/fixed "blown pupil" = uncal herniation (CN III); pinpoint pupils = opioid toxicity or pontine hemorrhage.',
    redFlag: true,
    urgentHint: 'Blown pupil = emergent herniation / neurosurgery alert.',
  ),
  AssessmentCue(
    id: 'neuro_er_look_airway',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Breathing patterns & airway protection',
    technique: 'Observe respiratory rhythm and ability to clear oral secretions.',
    clinicalMeaning:
        'Ataxic or Cheyne-Stokes respirations with pooling secretions indicate failing brainstem/airway reflexes.',
    redFlag: true,
    urgentHint: 'Prepare for immediate airway protection / intubation.',
  ),
  AssessmentCue(
    id: 'neuro_er_look_pronator',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Pronator drift (10-second motor screen)',
    technique: 'Have patient hold both arms straight out, palms up, eyes closed for 10 seconds.',
    clinicalMeaning:
        'Subtle downward drift and inward pronation of one arm is far more sensitive for an acute UMN lesion (stroke) than grip squeeze alone.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_er_look_skull_trauma',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Head, neck & basilar skull fracture signs',
    technique: 'Inspect behind ears, around orbits, and nares/ear canals.',
    clinicalMeaning:
        'Battle\'s sign (mastoid bruising), raccoon eyes, or clear/bloody fluid from nose/ears signal basilar skull fracture.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_er_feel_cspine',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Cervical spine midline palpation (before moving head)',
    technique: 'Maintain inline stabilization and gently walk fingertips down posterior spinous processes.',
    clinicalMeaning:
        'Step-offs, crepitus, spasm, or focal midline tenderness mandate strict C-spine immobilization and imaging.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_er_feel_tone',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Muscle tone (flaccid vs lead-pipe rigidity / clonus)',
    technique: 'Passively flex/extend elbows and knees; briskly dorsiflex ankle for clonus.',
    clinicalMeaning:
        'Acute stroke feels flaccid/floppy initially; lead-pipe rigidity with ankle clonus points to NMS or Serotonin Syndrome.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_er_feel_meningeal',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Meningeal irritation / nuchal rigidity (only after trauma ruled out)',
    technique: 'Place hand behind occiput and gently flex neck forward.',
    clinicalMeaning:
        'Involuntary rock-solid resistance preventing chin-to-chest signals meningitis or subarachnoid hemorrhage.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_er_feel_noxious',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Graded noxious stimuli (level of consciousness)',
    technique: 'If unresponsive to voice, apply firm nail-bed (pen barrel), trapezius, or supraorbital pressure.',
    clinicalMeaning:
        'Purposeful reaching across midline (localizing) vs reflexive withdrawal vs abnormal posturing gauges CNS depth.',
  ),
  AssessmentCue(
    id: 'neuro_er_feel_cauda_equina',
    system: AssessmentSystem.neurology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Bladder distension, saddle sensation & rectal tone',
    technique: 'In acute back pain with leg weakness or urinary retention, palpate suprapubic bladder and assess saddle/sphincter tone.',
    clinicalMeaning:
        'Urinary retention, saddle anesthesia, or diminished anal tone indicates cauda equina syndrome — a surgical emergency.',
    redFlag: true,
    urgentHint: 'Emergent MRI spine & neurosurgical consultation.',
  ),

  // ==================== NEUROLOGY — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'neuro_off_look_gait',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Gait & station (start in the hallway)',
    technique: 'Watch patient stand from waiting room chair and walk down the hall.',
    clinicalMeaning:
        'Parkinsonian (stooped, shuffling, reduced arm swing, en bloc turn); Hemiparetic (circumduction, flexed arm); Ataxic (wide-based staggering); Foot drop (high-stepping).',
  ),
  AssessmentCue(
    id: 'neuro_off_look_bulk_tremor',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Muscle bulk, fasciculations & tremors at rest',
    technique: 'Inspect first dorsal interosseous, thenar/hypothenar, calves, and tongue under good light.',
    clinicalMeaning:
        'Atrophy & worm-like fasciculations indicate chronic LMN loss; resting "pill-rolling" tremor suggests Parkinson\'s; intention tremor worsening near target points to cerebellum.',
  ),
  AssessmentCue(
    id: 'neuro_off_look_face_eyes',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Facial symmetry, blinking & eyelids',
    technique: 'Note blink rate and ptosis; ask patient to smile, puff cheeks, and raise eyebrows.',
    clinicalMeaning:
        'Infrequent blinking = Parkinsonism; ptosis = myasthenia gravis / Horner\'s; forehead-sparing weakness = UMN (stroke) vs entire half-face paralysis = LMN (Bell\'s palsy).',
  ),
  AssessmentCue(
    id: 'neuro_off_feel_cogwheel',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Tone: cogwheeling vs clasp-knife spasticity',
    technique: 'Passively flex/extend/rotate relaxed wrist & elbow; have patient open/close opposite hand to activate subtle rigidity.',
    clinicalMeaning:
        'Ratchet-like cogwheel rigidity suggests Parkinson\'s; velocity-dependent catch-and-release ("clasp-knife") indicates UMN spasticity.',
  ),
  AssessmentCue(
    id: 'neuro_off_feel_nerves',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Temporal arteries & nerve entrapment sites',
    technique: 'Palpate temporal arteries (>50y with new headache/vision change); tap volar wrist (Tinel\'s) or cubital tunnel.',
    clinicalMeaning:
        'Thickened, nodular, tender, or pulseless temporal artery flags giant cell arteritis (vision-threatening); tingling reproduces carpal/cubital tunnel.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_off_feel_sensory',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Distal-to-proximal sensory mapping',
    technique: 'Use monofilament, cool tuning fork, or sharp/dull starting at toes and moving proximally until sensation normalizes.',
    clinicalMeaning:
        'Maps length-dependent "stocking-glove" peripheral neuropathy (e.g., diabetes).',
  ),
  AssessmentCue(
    id: 'neuro_off_feel_dtr',
    system: AssessmentSystem.neurology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Side-to-side deep tendon reflexes (DTRs)',
    technique: 'Support limb weight fully; place free hand over muscle belly (quad/biceps) while striking tendon.',
    clinicalMeaning:
        'Feeling the contraction detects subtle briskness, asymmetry, or delayed relaxation (hypothyroidism).',
  ),

  // ==================== NEUROLOGY — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'neuro_bed_look_room',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Room safety cues (restraints, alarms, feeding)',
    technique: 'Scan for bed alarms, mitts, head-of-bed suction, or thickened liquids on the tray.',
    clinicalMeaning:
        'Immediate clues to high fall, delirium, or dysphagia/aspiration risk.',
  ),
  AssessmentCue(
    id: 'neuro_bed_look_delirium',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Alertness & sustained attention',
    technique: 'Observe whether eyes track smoothly or drift off mid-sentence.',
    clinicalMeaning:
        'Inattention is the hallmark of acute hospital-acquired delirium or metabolic encephalopathy.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_bed_look_asterixis',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Asterixis ("liver flap")',
    technique: 'Have patient extend both arms straight with wrists dorsiflexed ("stop traffic").',
    clinicalMeaning:
        'Brief, irregular involuntary wrist flapping drops signal metabolic encephalopathy (cirrhosis, renal failure, CO2 retention).',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_bed_look_icu_weakness',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'ICU-acquired proximal weakness',
    technique: 'Observe effort to lift head off pillow or knees against gravity.',
    clinicalMeaning:
        'Prolonged bedrest, steroids, and paralytics cause rapid proximal muscle wasting.',
  ),
  AssessmentCue(
    id: 'neuro_bed_feel_paratonia',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Paratonia (gegenhalten)',
    technique: 'Passively move the relaxed arm and feel for proportional resistance.',
    clinicalMeaning:
        'Involuntary resistance scaling with examiner force indicates diffuse frontal lobe dysfunction or delirium.',
  ),
  AssessmentCue(
    id: 'neuro_bed_feel_babinski',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Plantar reflex (Babinski)',
    technique: 'Stroke lateral sole up and across the ball of the foot safely.',
    clinicalMeaning:
        'Upward fanning of the big toe is a critical bedside clue for a new inpatient UMN event (e.g., post-procedure stroke).',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'neuro_bed_feel_bladder',
    system: AssessmentSystem.neurology,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Suprapubic bladder palpation in acute confusion',
    technique: 'Press gently above the pubic symphysis in any newly agitated or delirious inpatient.',
    clinicalMeaning:
        'Urinary retention is one of the most common, reversible triggers of acute hospital delirium.',
  ),

  // ==================== DERMATOLOGY — ER ====================
  AssessmentCue(
    id: 'derm_er_look_mucosa',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Mucous membranes first (mouth, lips, eyes, genital)',
    technique: 'Inspect all mucosal surfaces before the extremities.',
    clinicalMeaning:
        'Blistering, sloughing, or hemorrhagic crusting with a rash is a major red flag for Stevens-Johnson Syndrome (SJS) / TEN.',
    redFlag: true,
    urgentHint: 'Stop offending drugs immediately; burn/ICU & dermatology escalation.',
  ),
  AssessmentCue(
    id: 'derm_er_look_nonblanching',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Blanching vs non-blanching petechiae/purpura',
    technique: 'Look closely at flat dark red/purple spots, especially in febrile or toxic-appearing patients.',
    clinicalMeaning:
        'Non-blanching petechiae or purpura raise immediate concern for meningococcemia, thrombocytopenia, or vasculitis.',
    redFlag: true,
    urgentHint: 'Do not delay isolation/empiric antibiotics if meningococcemia suspected.',
  ),
  AssessmentCue(
    id: 'derm_er_look_nec_fasc',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Pain out of proportion, rapid spread & dusky necrosis',
    technique: 'Compare sharp raised borders (erysipelas) vs indistinct spreading erythema (cellulitis) vs dusky gray-blue patches/hemorrhagic bullae.',
    clinicalMeaning:
        'Dusky gray-blue skin, hemorrhagic bullae, skin necrosis, or pain out of proportion point to necrotizing fasciitis.',
    redFlag: true,
    urgentHint: 'Emergent surgical consultation & broad-spectrum IV antibiotics.',
  ),
  AssessmentCue(
    id: 'derm_er_look_distribution',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Distribution & configuration (dermatomal, target, erythroderma)',
    technique: 'Note midline cutoff (check nose tip for Hutchinson\'s sign), bullseye targets, or head-to-toe redness.',
    clinicalMeaning:
        'Dermatomal = herpes zoster (Hutchinson\'s sign = ophthalmic risk); target lesions = erythema multiforme; diffuse erythroderma = DRESS, psoriasis flare, or SSSS.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_er_look_mark_borders',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.look,
    title: 'Mark erythema borders with surgical pen & timestamp',
    technique: 'Draw along exact advancing edge of cellulitis or abscess and write the time.',
    clinicalMeaning:
        'Gives the next nurse or physician objective visual proof of progression vs response to therapy.',
  ),
  AssessmentCue(
    id: 'derm_er_feel_nikolsky',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Nikolsky\'s sign (gentle lateral shear)',
    technique: 'With gloves on, apply gentle lateral pressure on normal-appearing skin adjacent to a blister.',
    clinicalMeaning:
        'Top skin layer shearing/slipping off is a positive Nikolsky sign — medical emergency (SJS/TEN or pemphigus vulgaris).',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_er_feel_crepitus',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Subcutaneous crepitus ("Rice Krispies")',
    technique: 'Palpate firmly around swollen, erythematous, or traumatized tissue with gloves.',
    clinicalMeaning:
        'Crinkling tissue-paper sensation signals gas in soft tissue — surgical emergency for necrotizing fasciitis or pneumothorax.',
    redFlag: true,
    urgentHint: 'Immediate surgical escalation.',
  ),
  AssessmentCue(
    id: 'derm_er_feel_temp_fluctuance',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Temperature, woody induration vs fluctuance',
    technique: 'Use dorsal hand for warmth vs coolness; fingertips for hard induration vs soft fluid-filled fluctuance.',
    clinicalMeaning:
        'Localized heat = acute inflammation/infection; cold/mottled = ischemia/sepsis; fluctuance = drainable abscess.',
  ),
  AssessmentCue(
    id: 'derm_er_feel_blanch_nodes',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.er,
    modality: ExamModality.feel,
    title: 'Pressure blanching & regional lymph nodes',
    technique: 'Press glass slide or gloved finger firmly on rash and release; palpate cervical/axillary/inguinal nodes.',
    clinicalMeaning:
        'Persistent red/purple confirms extravasated blood (petechiae/purpura); regional nodes gauge systemic lymphatic spread.',
  ),

  // ==================== DERMATOLOGY — PRIVATE OFFICE ====================
  AssessmentCue(
    id: 'derm_off_look_lighting',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Tangential lighting & hidden-zone skin check',
    technique: 'Use bright neutral light + tangential handheld light/dermatoscope; inspect scalp, behind ears, conchal bowl, axillae, web spaces, nails, and soles.',
    clinicalMeaning:
        'Tangential light exposes flat-topped papules (lichen planus) and subtle atrophy; hidden zones catch missed melanomas and carcinomas.',
  ),
  AssessmentCue(
    id: 'derm_off_look_morphology',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'Primary morphology & secondary changes',
    technique: 'Name primary lesion first: flat (macule <1cm / patch >1cm), solid (papule / plaque / nodule), fluid (vesicle / bulla / pustule), then secondary changes.',
    clinicalMeaning:
        'Silvery scale = psoriasis; honey crust = impetigo; excoriations = pruritus; lichenification = chronic rubbing.',
  ),
  AssessmentCue(
    id: 'derm_off_look_abcde',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.look,
    title: 'ABCDE + "Ugly Duckling" rule',
    technique: 'Assess Asymmetry, Border, Color, Diameter (>6mm), Evolution — and scan all moles to spot the outlier.',
    clinicalMeaning:
        'Early melanoma detection; an outlier nevus differing from all other moles warrants dermoscopy/biopsy evaluation.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_off_feel_texture',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Eyes-closed surface texture (sandpaper AKs)',
    technique: 'Lightly brush fingertips over sun-damaged face, scalp, and forearms.',
    clinicalMeaning:
        'Actinic keratoses are often felt as rough, dry, anchored sandpaper before they are clearly seen.',
  ),
  AssessmentCue(
    id: 'derm_off_feel_pinch_depth',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Pinch for dermal depth, dimple sign & tethering',
    technique: 'Gently pinch nodule between thumb and index finger.',
    clinicalMeaning:
        'Superficial/stuck-on waxy = seborrheic keratosis; inward puckering "dimple sign" = dermatofibroma; rock-hard fixed/tethered = suspect invasive SCC or metastasis.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_off_feel_scale_nails',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.office,
    modality: ExamModality.feel,
    title: 'Scale adherence (Auspitz / carpet-tack) & nail plates',
    technique: 'Gently lift scaly plaque; run thumb across nail plates and periungual folds.',
    clinicalMeaning:
        'Pinpoint bleeding (Auspitz) = psoriasis; underside follicular spikes ("carpet tack") = discoid lupus; Beau\'s lines = prior systemic illness; pitting = psoriasis; boggy fold = chronic paronychia.',
  ),

  // ==================== DERMATOLOGY — HOSPITAL BEDSIDE ====================
  AssessmentCue(
    id: 'derm_bed_look_pressure',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Turn patient & inspect bony pressure points',
    technique: 'Every shift/round, inspect sacrum, coccyx, heels, trochanters, and occiput.',
    clinicalMeaning:
        'Persistent non-blanchable redness (or purplish/maroon discoloration on darker skin tones) signals Stage 1 pressure injury.',
  ),
  AssessmentCue(
    id: 'derm_bed_look_lines_folds',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Lines, tubes & intertriginous skin folds',
    technique: 'Lift pannus, breasts, and groin creases; inspect every IV, central line, and Foley site.',
    clinicalMeaning:
        'Beefy-red plaques with satellite pustules = candidal intertrigo; erythema, purulence, or tracking red streaks = line infection / lymphangitis.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_bed_look_drug_embolic',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.bedside,
    modality: ExamModality.look,
    title: 'Drug eruptions (DRESS / Red Man) & embolic clues',
    technique: 'Check trunk for morbilliform rash (plus facial edema/fever), infusion flushing, and palms/soles/nails in bacteremia.',
    clinicalMeaning:
        'Morbilliform + facial edema/fever/eosinophilia = DRESS; flushing during rapid vancomycin = Red Man Syndrome; Janeway lesions, Osler nodes, or splinter hemorrhages = infective endocarditis.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'derm_bed_feel_blanch_boggy',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Bony blanchability & hot/boggy deep tissue',
    technique: 'Press gloved finger 2s over sacral/heel redness; use back of hand and fingertips for warmth or spongy/boggy feel.',
    clinicalMeaning:
        'Non-blanching spot or localized hot, mushy/boggy tissue signals impending deep tissue breakdown — offload immediately.',
  ),
  AssessmentCue(
    id: 'derm_bed_feel_edema_purpura',
    system: AssessmentSystem.dermatology,
    setting: CareSetting.bedside,
    modality: ExamModality.feel,
    title: 'Pitting edema, sternal turgor & palpable purpura',
    technique: 'Press sacrum (bedbound) or shins 2–3s; pinch over sternum/clavicle for turgor; run fingertips over lower-limb purple spots.',
    clinicalMeaning:
        'Sternal/clavicular turgor is more reliable in older adults; palpable (raised) purpura strongly suggests leukocytoclastic vasculitis or systemic infection vs flat thrombocytopenia.',
    redFlag: true,
  ),

  // ==================== GENERAL BEDSIDE ROUTINE ====================
  AssessmentCue(
    id: 'gen_look_doorway',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.look,
    title: 'Doorway environment scan & "gestalt" (sick vs not sick)',
    technique: 'Pause 15–20 seconds at the foot of the bed before touching the patient or chart; scan O2, basin, trays, posture, WOB.',
    clinicalMeaning:
        'Tripod posture, nasal flaring, intercostal retractions, or pursed-lip breathing communicate severity faster than a single SpO2 number.',
  ),
  AssessmentCue(
    id: 'gen_look_expose_bilateral',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.look,
    title: 'Expose properly, tangential light & bilateral comparison',
    technique: 'Never inspect through a gown; use tangential lighting and compare chest expansion, edema, skin color, muscle bulk, and face side-by-side.',
    clinicalMeaning:
        'Asymmetry is often the earliest objective red flag.',
  ),
  AssessmentCue(
    id: 'gen_feel_hand_parts',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.feel,
    title: 'Match hand surface to the finding',
    technique: 'Fingertips = pulses, nodes, texture, organ borders; Dorsal surface = temperature; Palmar/ulnar edge = thrills & tactile fremitus.',
    clinicalMeaning:
        'Using the right part of the hand dramatically increases tactile sensitivity.',
  ),
  AssessmentCue(
    id: 'gen_feel_technique',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.feel,
    title: 'Warm hands, light-to-deep, tender last & watch the face',
    technique: 'Warm hands and explain before touching; start light, save painful zones for last, and watch the patient\'s face rather than your hands.',
    clinicalMeaning:
        'A subtle wince or blink reveals true tenderness far more reliably than asking "does this hurt?"',
  ),
  AssessmentCue(
    id: 'gen_listen_triad',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.listen,
    title: 'Complete the triad: Inspect · Palpate · Auscultate before labs',
    technique: 'Pair naked-ear audio (voice, breathing, airway) and stethoscope auscultation with Look & Feel before checking computer labs.',
    clinicalMeaning:
        'Bedside senses form a clinical hypothesis first; labs and imaging then confirm or refine it.',
  ),
  AssessmentCue(
    id: 'gen_habits_intuition',
    system: AssessmentSystem.general,
    setting: CareSetting.all,
    modality: ExamModality.guidance,
    title: 'Habits that build clinical intuition',
    technique: 'Examine normal patients intently; re-examine bedside signs (JVD, lung bases) after reviewing X-ray/echo/BNP; slow down your first 60 seconds.',
    clinicalMeaning:
        'Locking "normal" into muscle memory and closing the bedside-to-data feedback loop makes subtle pathology stand out automatically.',
  ),

  // ==================== BP, HYDRATION & TITRATION ====================
  AssessmentCue(
    id: 'bp_triggers_non_disease',
    system: AssessmentSystem.bpHydration,
    setting: CareSetting.all,
    modality: ExamModality.guidance,
    title: 'Non-disease BP triggers (Lupus Vasculitis / Sickle Cell)',
    technique: 'Evaluate pain/stress, hydration status, sodium intake, recent exertion, and co-medications (steroids, NSAIDs, immunosuppressants) alongside every reading.',
    clinicalMeaning:
        'Inflamed or narrowed vessels are highly reactive: dehydration thickens blood (SCD) and triggers renin-angiotensin; steroids/NSAIDs drive sodium/fluid retention.',
  ),
  AssessmentCue(
    id: 'bp_low_baseline_titration',
    system: AssessmentSystem.bpHydration,
    setting: CareSetting.all,
    modality: ExamModality.guidance,
    title: 'Low-BP hypotension risk & safe titration',
    technique: 'Review whether patient is off high-dose steroids, out of flare, or well-hydrated when baseline BP drops (often naturally lower in SCD).',
    clinicalMeaning:
        'Over-lowering BP reduces cerebral/tissue oxygen delivery, causes dizziness/falls, and can precipitate sickle cell vaso-occlusion.',
    redFlag: true,
  ),
  AssessmentCue(
    id: 'bp_never_stop_abruptly',
    system: AssessmentSystem.bpHydration,
    setting: CareSetting.all,
    modality: ExamModality.guidance,
    title: 'Never stop abruptly & establish physician "Hold" parameters',
    technique: 'Document explicit clinician-ordered upper/lower cutoffs (e.g., hold or half-dose if SBP < 100 or 110 mmHg) and verify drug class.',
    clinicalMeaning:
        'Stopping beta-blockers or clonidine abruptly risks dangerous rebound BP spikes; low-dose ACEi/ARBs are often maintained for renal protection.',
    redFlag: true,
  ),
];

const bedsideManeuvers = <BedsideManeuver>[
  // ==================== RESPIRATORY MANEUVERS ====================
  BedsideManeuver(
    id: 'man_resp_fremitus',
    system: AssessmentSystem.respiratory,
    name: 'Tactile Fremitus',
    howToPerform:
        'Place palmar base or ulnar edge of both hands symmetrically on the chest wall as the patient repeats "ninety-nine."',
    expectedVsAbnormal:
        'Symmetric vibration is normal. Increased over consolidation; decreased or absent over pleural effusion or pneumothorax.',
  ),
  BedsideManeuver(
    id: 'man_resp_egophony',
    system: AssessmentSystem.respiratory,
    name: 'Egophony ("E" to "A")',
    howToPerform: 'Auscultate over suspected areas while the patient says a sustained "eee" sound.',
    expectedVsAbnormal:
        'Clear "eee" is normal. Nasal, bleating "ay" sound points to lung consolidation compressing adjacent airways.',
  ),
  BedsideManeuver(
    id: 'man_resp_bronchophony',
    system: AssessmentSystem.respiratory,
    name: 'Bronchophony',
    howToPerform: 'Listen over matching posterior zones while the patient speaks "ninety-nine" in a normal voice.',
    expectedVsAbnormal:
        'Muffled words are normal. Louder, unusually crisp spoken syllables suggest dense consolidation.',
  ),
  BedsideManeuver(
    id: 'man_resp_pectoriloquy',
    system: AssessmentSystem.respiratory,
    name: 'Whispered Pectoriloquy',
    howToPerform: 'Ask the patient to whisper "one, two, three" while auscultating side to side.',
    expectedVsAbnormal:
        'Faint or inaudible whisper is normal. Distinct, clear whispered words indicate dense parenchymal consolidation.',
  ),
  BedsideManeuver(
    id: 'man_resp_percussion',
    system: AssessmentSystem.respiratory,
    name: 'Percussion Note Check',
    howToPerform: 'Tap the distal interphalangeal joint of the non-dominant middle finger across posterior intercostal spaces.',
    expectedVsAbnormal:
        'Resonant is normal. Dull over effusion or consolidation; hyperresonant over pneumothorax or severe air trapping.',
    abnormalRedFlag: true,
    abnormalActionHint: 'Hyperresonance with absent breath sounds or instability warrants urgent pneumothorax evaluation.',
  ),

  // ==================== ABDOMINAL MANEUVERS ====================
  BedsideManeuver(
    id: 'man_abd_murphy',
    system: AssessmentSystem.abdominal,
    name: 'Murphy Sign',
    howToPerform: 'Hook fingers beneath the right costal margin at the midclavicular line and ask the patient to take a deep breath.',
    expectedVsAbnormal:
        'Smooth inspiration is normal. Sudden sharp pain with inspiratory arrest suggests acute cholecystitis.',
    abnormalRedFlag: true,
    abnormalActionHint: 'Evaluate for acute cholecystitis (RUQ ultrasound & surgical/medical review).',
  ),
  BedsideManeuver(
    id: 'man_abd_mcburney',
    system: AssessmentSystem.abdominal,
    name: 'McBurney Point',
    howToPerform: 'Palpate gently one-third of the distance from the right anterior superior iliac spine toward the umbilicus.',
    expectedVsAbnormal:
        'Soft and nontender is normal. Focal tenderness or guarding supports suspected acute appendicitis.',
    abnormalRedFlag: true,
    abnormalActionHint: 'Evaluate for acute appendicitis and keep NPO pending surgical/imaging review.',
  ),
  BedsideManeuver(
    id: 'man_abd_rovsing',
    system: AssessmentSystem.abdominal,
    name: 'Rovsing Sign',
    howToPerform: 'Apply steady, gentle pressure in the left lower quadrant and watch the patient\'s expression.',
    expectedVsAbnormal:
        'No contralateral pain is normal. Referred pain in the right lower quadrant supports peritoneal irritation near the appendix.',
    abnormalRedFlag: true,
  ),
  BedsideManeuver(
    id: 'man_abd_psoas_obturator',
    system: AssessmentSystem.abdominal,
    name: 'Psoas & Obturator Signs',
    howToPerform: 'Extend the right hip against gentle resistance (psoas) or flex hip/knee 90 degrees and internally rotate the hip (obturator).',
    expectedVsAbnormal:
        'Painless motion is normal. Right lower quadrant pain suggests retrocecal or pelvic appendiceal irritation.',
    abnormalRedFlag: true,
  ),
  BedsideManeuver(
    id: 'man_abd_ascites',
    system: AssessmentSystem.abdominal,
    name: 'Shifting Dullness & Fluid Wave',
    howToPerform: 'Percuss from midline tympany toward flank dullness, then roll the patient onto one side and re-percuss the border.',
    expectedVsAbnormal:
        'Unchanged border is normal. Border shifting toward the dependent side indicates free peritoneal fluid (ascites).',
  ),

  // ==================== MUSCULOSKELETAL CHECKS ====================
  BedsideManeuver(
    id: 'man_msk_joint_temp_effusion',
    system: AssessmentSystem.musculoskeletal,
    name: 'Joint Temperature & Effusion',
    howToPerform: 'Sweep the back of your fingers across bilateral knees, wrists, or ankles to compare warmth and ballotable fluid.',
    expectedVsAbnormal:
        'Cool, non-effused symmetric joints are normal. Warm, boggy swelling with painful passive motion raises concern for septic arthritis, gout, or inflammatory flare.',
    abnormalRedFlag: true,
    abnormalActionHint: 'Acute hot swollen joint with painful passive ROM warrants urgent septic arthritis workup.',
  ),
  BedsideManeuver(
    id: 'man_msk_bulk_symmetry',
    system: AssessmentSystem.musculoskeletal,
    name: 'Muscle Bulk & Symmetry',
    howToPerform: 'Compare deltoid, quadriceps, intrinsic hand, and calf bulk side to side against bony landmarks.',
    expectedVsAbnormal:
        'Symmetric muscle bulk is normal. Focal wasting suggests disuse, radiculopathy, or peripheral nerve compression; asymmetric calf swelling warrants DVT evaluation.',
    abnormalRedFlag: true,
  ),
  BedsideManeuver(
    id: 'man_msk_active_passive_rom',
    system: AssessmentSystem.musculoskeletal,
    name: 'Active vs. Passive ROM',
    howToPerform: 'Place one palm lightly over the joint line during motion to detect fine or coarse crepitus.',
    expectedVsAbnormal:
        'Smooth, symmetric full ROM is normal. Limited active but full passive ROM points toward tendon or muscle weakness; loss of both points toward joint capsule disease.',
  ),

  // ==================== ENT & SWALLOWING MANEUVERS ====================
  BedsideManeuver(
    id: 'man_ent_otoscopy',
    system: AssessmentSystem.entSwallowing,
    name: 'Pneumatic Otoscopy & Fluid Check',
    howToPerform: 'Visualize the tympanic membrane under gentle light and note color, landmarks, air-fluid lines, and mobility.',
    expectedVsAbnormal:
        'Pearly gray, mobile drum is normal. Amber tint, bubbles, fluid line, or sluggish mobility indicates middle-ear effusion.',
  ),
  BedsideManeuver(
    id: 'man_ent_sinus',
    system: AssessmentSystem.entSwallowing,
    name: 'Sinus Palpation & Percussion',
    howToPerform: 'Press gently upward beneath the medial eyebrows (frontal) and over the cheekbones (maxillary).',
    expectedVsAbnormal:
        'Mild pressure without focal pain is normal. Sharp localized tenderness points toward sinus congestion or acute sinusitis.',
  ),
  BedsideManeuver(
    id: 'man_ent_palate_uvula',
    system: AssessmentSystem.entSwallowing,
    name: 'Palate & Uvula Check (CN IX/X)',
    howToPerform: 'Depress the tongue gently with a penlight as the patient says "ahh," watching both palatal arches.',
    expectedVsAbnormal:
        'Symmetric rise with midline uvula is normal. Uvula deviating away from the weak side suggests vagus nerve asymmetry.',
    abnormalRedFlag: true,
  ),
  BedsideManeuver(
    id: 'man_ent_laryngeal_rise',
    system: AssessmentSystem.entSwallowing,
    name: 'Four-Finger Laryngeal Rise',
    howToPerform: 'Rest index finger under the chin, middle on hyoid bone, and ring/pinky on thyroid and cricoid cartilages during a swallow.',
    expectedVsAbnormal:
        'Smooth, prompt upward-and-forward lift is normal. Delayed, weak, or uneven lift flags pharyngeal swallowing strain.',
    abnormalRedFlag: true,
  ),
  BedsideManeuver(
    id: 'man_ent_water_swallow',
    system: AssessmentSystem.entSwallowing,
    name: 'Timed Water Swallow Screen',
    howToPerform: 'With the patient upright, offer small sips of water (5–10 mL) and listen to voice quality right afterward.',
    expectedVsAbnormal:
        'Effortless swallow with clear voice is normal. Coughing, throat clearing, or wet/gurgly voice warrants aspiration precautions.',
    abnormalRedFlag: true,
    abnormalActionHint: 'Pause oral intake (NPO) and request formal SLP swallow evaluation.',
  ),
];
