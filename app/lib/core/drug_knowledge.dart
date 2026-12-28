/// Small, curated reference used for safety prompts only. It is NOT a complete
/// drug database; production use requires a licensed, maintained source
/// (e.g. RxNorm/SNOMED CT/national formulary) and pharmacist governance.
class DrugKnowledge {
  static const Map<String, List<String>> allergyClasses = {
    'penicillin': [
      'penicillin', 'amoxicillin', 'ampicillin', 'piperacillin', 'flucloxacillin',
      'dicloxacillin', 'oxacillin', 'nafcillin', 'co-amoxiclav', 'augmentin', 'tazocin',
    ],
    'cephalosporin': ['cefalexin', 'cephalexin', 'cefazolin', 'ceftriaxone', 'cefuroxime', 'cefepime', 'cefotaxime'],
    'sulfonamide antibiotic': ['sulfamethoxazole', 'co-trimoxazole', 'bactrim', 'septra', 'sulfadiazine'],
    'nsaid': ['ibuprofen', 'naproxen', 'diclofenac', 'ketorolac', 'aspirin', 'indomethacin', 'celecoxib', 'meloxicam'],
    'opioid': ['morphine', 'codeine', 'oxycodone', 'hydromorphone', 'fentanyl', 'tramadol', 'hydrocodone'],
    'macrolide': ['erythromycin', 'azithromycin', 'clarithromycin'],
    'fluoroquinolone': ['ciprofloxacin', 'levofloxacin', 'moxifloxacin'],
    'iodinated contrast': ['iohexol', 'iopamidol', 'contrast'],
  };

  /// Partial cross-reactivity worth flagging for clinician review.
  static const Map<String, String> crossReactive = {
    'penicillin': 'cephalosporin',
  };

  static const Map<String, List<String>> therapeuticClasses = {
    'anticoagulant': ['warfarin', 'apixaban', 'rivaroxaban', 'dabigatran', 'edoxaban', 'heparin', 'enoxaparin', 'dalteparin'],
    'nsaid': ['ibuprofen', 'naproxen', 'diclofenac', 'ketorolac', 'indomethacin', 'celecoxib', 'meloxicam'],
    'opioid': ['morphine', 'codeine', 'oxycodone', 'hydromorphone', 'fentanyl', 'tramadol', 'hydrocodone'],
    'acetaminophen/paracetamol': ['acetaminophen', 'paracetamol', 'tylenol', 'panadol', 'doliprane'],
    'ssri': ['sertraline', 'fluoxetine', 'citalopram', 'escitalopram', 'paroxetine'],
    'ace inhibitor / arb': ['lisinopril', 'enalapril', 'ramipril', 'losartan', 'valsartan', 'candesartan'],
    'benzodiazepine': ['lorazepam', 'diazepam', 'midazolam', 'alprazolam', 'clonazepam'],
  };

  /// Based on widely used high-alert medication categories (e.g. ISMP lists).
  static const Map<String, List<String>> highAlert = {
    'insulin': ['insulin', 'glargine', 'lispro', 'aspart', 'detemir', 'degludec'],
    'anticoagulant': ['warfarin', 'heparin', 'enoxaparin', 'apixaban', 'rivaroxaban', 'dabigatran'],
    'opioid': ['morphine', 'hydromorphone', 'fentanyl', 'oxycodone', 'methadone'],
    'concentrated electrolyte': ['potassium chloride', 'kcl', 'hypertonic saline', 'magnesium sulfate'],
    'oral methotrexate (weekly dosing)': ['methotrexate'],
    'sedative': ['midazolam', 'propofol', 'dexmedetomidine'],
    'antidiabetic (sulfonylurea)': ['glipizide', 'glyburide', 'glibenclamide', 'gliclazide'],
    'antiarrhythmic': ['amiodarone', 'digoxin'],
  };

  static String _n(String s) => s.toLowerCase();

  static bool _mentions(String text, String term) =>
      RegExp('\\b${RegExp.escape(term)}', caseSensitive: false).hasMatch(text);

  static bool isNoKnownAllergy(String v) =>
      RegExp(r'\b(nkda|nka|no known (drug )?allerg)', caseSensitive: false).hasMatch(v);

  static bool isNone(String v) => RegExp(r'^\s*(none|nil|no medications?)\s*$', caseSensitive: false).hasMatch(v);

  static String? _classOf(String text, Map<String, List<String>> classes) {
    for (final entry in classes.entries) {
      if (_mentions(text, entry.key) || entry.value.any((d) => _mentions(text, d))) return entry.key;
    }
    return null;
  }

  static String? allergyConflict(String allergy, String medication) {
    final a = _n(allergy), m = _n(medication);
    for (final entry in allergyClasses.entries) {
      final allergyHit = _mentions(a, entry.key) || entry.value.any((d) => _mentions(a, d));
      if (!allergyHit) continue;
      final drug = entry.value.firstWhere((d) => _mentions(m, d), orElse: () => '');
      if (drug.isNotEmpty) return '${entry.key} class';
      final cross = crossReactive[entry.key];
      if (cross != null && allergyClasses[cross]!.any((d) => _mentions(m, d))) {
        return 'possible ${entry.key}–$cross cross-reactivity';
      }
    }
    // Same-drug match for anything outside the curated classes.
    final first = RegExp(r'[a-z]{4,}').stringMatch(a);
    if (first != null && !isNoKnownAllergy(a) && _mentions(m, first)) return 'same agent';
    return null;
  }

  static String? duplicateTherapy(String a, String b) {
    final ca = _classOf(a, therapeuticClasses);
    if (ca == null) return null;
    final cb = _classOf(b, therapeuticClasses);
    return ca == cb ? ca : null;
  }

  static String? highAlertClass(String medication) => _classOf(medication, highAlert);

  /// Renally cleared or nephrotoxic agents needing caution when eGFR < 60 or < 30.
  static const Map<String, ({int thresholdEgfr, String guidance})> renalAlerts = {
    'metformin': (
      thresholdEgfr: 45,
      guidance: 'Metformin: max 1000 mg/day if eGFR 30–44; contraindicated if eGFR < 30 mL/min/1.73m² (lactic acidosis risk).',
    ),
    'ibuprofen': (
      thresholdEgfr: 60,
      guidance: 'NSAID (ibuprofen): avoid in CKD (eGFR < 60) — risk of AKI, hyperkalemia, and fluid retention.',
    ),
    'naproxen': (
      thresholdEgfr: 60,
      guidance: 'NSAID (naproxen): avoid in CKD (eGFR < 60) — risk of AKI and GI/renal toxicity.',
    ),
    'ketorolac': (
      thresholdEgfr: 60,
      guidance: 'NSAID (ketorolac): contraindicated in advanced renal impairment; high AKI risk.',
    ),
    'gabapentin': (
      thresholdEgfr: 60,
      guidance: 'Gabapentin is 100% renally cleared — reduce dose when eGFR < 60 to avoid sedation/myoclonus.',
    ),
    'pregabalin': (
      thresholdEgfr: 60,
      guidance: 'Pregabalin is renally cleared — dose-adjust when eGFR < 60.',
    ),
    'enoxaparin': (
      thresholdEgfr: 30,
      guidance: 'Enoxaparin accumulates when CrCl/eGFR < 30 — adjust to once daily or switch to unfractionated heparin.',
    ),
    'apixaban': (
      thresholdEgfr: 30,
      guidance: 'Apixaban: review renal dosing criteria (age >= 80, weight <= 60 kg, SCr >= 1.5) and avoid if severe ESRD without specialist review.',
    ),
    'rivaroxaban': (
      thresholdEgfr: 50,
      guidance: 'Rivaroxaban: dose reduction required when CrCl < 50; avoid if CrCl < 15.',
    ),
    'dabigatran': (
      thresholdEgfr: 30,
      guidance: 'Dabigatran is ~80% renally cleared — contraindicated/avoid if CrCl < 30.',
    ),
    'lisinopril': (
      thresholdEgfr: 45,
      guidance: 'ACE inhibitor (lisinopril): monitor serum K+ and SCr within 1–2 weeks of dose change; hold in acute dehydration/AKI.',
    ),
    'losartan': (
      thresholdEgfr: 45,
      guidance: 'ARB (losartan): monitor serum K+ and SCr; hold during acute volume depletion/AKI.',
    ),
    'spironolactone': (
      thresholdEgfr: 45,
      guidance: 'Spironolactone: high hyperkalemia risk when eGFR < 45, especially with ACEi/ARB.',
    ),
    'nitrofurantoin': (
      thresholdEgfr: 30,
      guidance: 'Nitrofurantoin: ineffective & higher toxicity when CrCl/eGFR < 30.',
    ),
    'digoxin': (
      thresholdEgfr: 50,
      guidance: 'Digoxin: renally cleared narrow therapeutic index — reduce dose & check trough level.',
    ),
    'vancomycin': (
      thresholdEgfr: 60,
      guidance: 'Vancomycin: nephrotoxic & renally cleared — AUC/MIC pharmacy dosing required.',
    ),
    'lithium': (
      thresholdEgfr: 60,
      guidance: 'Lithium: narrow therapeutic index, renally cleared — monitor level closely & avoid NSAIDs/ACEi/thiazides.',
    ),
  };

  /// Medications with known QTc-prolongation risk (stacking >= 2 merits ECG/electrolyte review).
  static const List<String> qtcProlonging = [
    'amiodarone', 'sotalol', 'haloperidol', 'quetiapine', 'ziprasidone',
    'citalopram', 'escitalopram', 'ondansetron', 'azithromycin',
    'clarithromycin', 'levofloxacin', 'moxifloxacin', 'ciprofloxacin',
    'methadone', 'fluconazole',
  ];

  /// High-risk geriatric medications (AGS Beers Criteria highlights for age >= 65).
  static const Map<String, String> beersGeriatric = {
    'diphenhydramine': 'Strong anticholinergic — high delirium, urinary retention, and fall risk in adults >= 65.',
    'hydroxyzine': 'Strong anticholinergic — avoid in older adults (>= 65) due to delirium/falls.',
    'amitriptyline': 'Strong anticholinergic & orthostatic hypotension risk (AGS Beers Criteria).',
    'lorazepam': 'Benzodiazepine — elevated risk of falls, fractures, and cognitive impairment in age >= 65.',
    'diazepam': 'Long-acting benzodiazepine — avoid in older adults (AGS Beers Criteria).',
    'alprazolam': 'Benzodiazepine — fall and delirium risk in older adults.',
    'zolpidem': 'Non-benzodiazepine hypnotic — delirium, falls, and fracture risk in older adults.',
    'glyburide': 'Long-acting sulfonylurea — high risk of prolonged severe hypoglycemia in age >= 65.',
    'glibenclamide': 'Long-acting sulfonylurea — high risk of prolonged severe hypoglycemia in age >= 65.',
  };

  /// Evaluates renal, QTc stacking, and geriatric safety across a medication list.
  static List<String> evaluateAdvancedSafety({
    required List<String> medications,
    double? egfr,
    int? ageYears,
  }) {
    final findings = <String>[];
    final lowerMeds = medications.map(_n).toList();

    if (egfr != null) {
      for (final med in lowerMeds) {
        for (final entry in renalAlerts.entries) {
          if (_mentions(med, entry.key) && egfr < entry.value.thresholdEgfr) {
            findings.add('Renal (eGFR ${egfr.toStringAsFixed(0)}): ${entry.value.guidance}');
          }
        }
      }
      // Triple Whammy check: ACEi/ARB + Diuretic + NSAID
      final hasAceArb = lowerMeds.any((m) => _classOf(m, {'a': therapeuticClasses['ace inhibitor / arb']!}) != null);
      final hasNsaid = lowerMeds.any((m) => _classOf(m, {'n': therapeuticClasses['nsaid']!}) != null);
      final hasDiuretic = lowerMeds.any((m) =>
          ['furosemide', 'hydrochlorothiazide', 'hctz', 'chlorthalidone', 'bumetanide', 'torsemide', 'spironolactone']
              .any((d) => _mentions(m, d)));
      if (hasAceArb && hasNsaid && hasDiuretic) {
        findings.add('Triple Whammy AKI Risk: ACEi/ARB + Diuretic + NSAID detected — high risk of acute kidney injury, especially with declining eGFR.');
      }
    }

    final qtcHits = <String>[];
    for (final med in lowerMeds) {
      for (final q in qtcProlonging) {
        if (_mentions(med, q) && !qtcHits.contains(q)) qtcHits.add(q);
      }
    }
    if (qtcHits.length >= 2) {
      findings.add('QTc Stacking (${qtcHits.join(' + ')}): >= 2 QTc-prolonging agents — consider baseline ECG and K+/Mg2+ check.');
    }

    if (ageYears != null && ageYears >= 65) {
      for (final med in lowerMeds) {
        for (final entry in beersGeriatric.entries) {
          if (_mentions(med, entry.key)) {
            findings.add('Geriatric (Beers, age $ageYears) — ${entry.key}: ${entry.value}');
          }
        }
      }
    }

    return findings;
  }
}

/// Text checks against error-prone dose expressions (ISMP-style).
class DoseTextChecks {
  static List<String> issues(String text) {
    final out = <String>[];
    if (RegExp(r'\d+\.0\b').hasMatch(text)) {
      out.add('trailing zero (e.g. "5.0 mg") can be misread as 10× dose — write "5 mg".');
    }
    if (RegExp(r'(^|[^\d])\.\d').hasMatch(text)) {
      out.add('missing leading zero (".5 mg") — write "0.5 mg".');
    }
    if (RegExp(r'\b\d+\s*(u|iu)\b', caseSensitive: false).hasMatch(text)) {
      out.add('"U"/"IU" abbreviation — write "units".');
    }
    if (RegExp(r'\b(qd|qod)\b', caseSensitive: false).hasMatch(text)) {
      out.add('"QD/QOD" abbreviation — write "daily" / "every other day".');
    }
    if (RegExp(r'\b(ug|µg|μg)\b', caseSensitive: false).hasMatch(text)) {
      out.add('"µg" can be misread as "mg" — write "mcg".');
    }
    return out;
  }
}
