import 'dart:math' as math;

/// Deterministic, auditable bedside clinical calculators.
/// Every calculation is pure math with explicit inputs, interpretation,
/// clinical caveats, and source citations — never guessed by an LLM.
class CalculatorResult {
  const CalculatorResult({
    required this.name,
    required this.scoreDisplay,
    required this.riskTier,
    required this.interpretation,
    required this.caveats,
    required this.source,
    required this.inputs,
  });

  final String name;
  final String scoreDisplay;
  final String riskTier; // Low | Moderate | High | Critical
  final String interpretation;
  final List<String> caveats;
  final String source;
  final Map<String, String> inputs;
}

class ClinicalCalculators {
  /// CKD-EPI 2021 race-free creatinine equation (mL/min/1.73 m²).
  static CalculatorResult ckdEpiEgfr({
    required double serumCreatinineMgDl,
    required int ageYears,
    required bool isFemale,
  }) {
    final kappa = isFemale ? 0.7 : 0.9;
    final alpha = isFemale ? -0.241 : -0.302;
    final ratio = serumCreatinineMgDl / kappa;
    final minPart = math.pow(math.min(ratio, 1.0), alpha);
    final maxPart = math.pow(math.max(ratio, 1.0), -1.200);
    final sexFactor = isFemale ? 1.012 : 1.0;
    final egfr = 142.0 * minPart * maxPart * math.pow(0.9938, ageYears) * sexFactor;

    final String stage;
    final String tier;
    final String interp;
    if (egfr >= 90) {
      stage = 'G1 (Normal or high)';
      tier = 'Low';
      interp = 'eGFR >= 90 mL/min/1.73 m² ($stage). Standard renal dosing applies unless proteinuria or AKI is present.';
    } else if (egfr >= 60) {
      stage = 'G2 (Mildly decreased)';
      tier = 'Low';
      interp = 'eGFR 60–89 mL/min/1.73 m² ($stage). Monitor trend; check nephrotoxins if creatinine is rising.';
    } else if (egfr >= 45) {
      stage = 'G3a (Mild–moderate decrease)';
      tier = 'Moderate';
      interp = 'eGFR 45–59 mL/min/1.73 m² ($stage). Review renally cleared drugs (DOACs, gabapentin, sulfonylureas, NSAIDs).';
    } else if (egfr >= 30) {
      stage = 'G3b (Moderate–severe decrease)';
      tier = 'High';
      interp = 'eGFR 30–44 mL/min/1.73 m² ($stage). Dose-adjust renally cleared drugs; check metformin max dose, avoid NSAIDs, monitor K+ and Cr.';
    } else if (egfr >= 15) {
      stage = 'G4 (Severely decreased)';
      tier = 'Critical';
      interp = 'eGFR 15–29 mL/min/1.73 m² ($stage). Metformin contraindicated (<30); nephrology co-management & pharmacist renal dosing review recommended.';
    } else {
      stage = 'G5 (Kidney failure)';
      tier = 'Critical';
      interp = 'eGFR < 15 mL/min/1.73 m² ($stage). Urgent nephrology review; strict renal/dialysis dosing required.';
    }

    return CalculatorResult(
      name: 'CKD-EPI 2021 eGFR',
      scoreDisplay: '${egfr.toStringAsFixed(1)} mL/min/1.73 m² ($stage)',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Assumes steady-state serum creatinine — unreliable in acute kidney injury (AKI) or extreme muscle mass.',
        'For narrow-therapeutic-index drugs, verify Cockcroft-Gault CrCl or cystatin C per institutional policy.',
      ],
      source: 'Inker LA et al. NEJM 2021;385:1737-1749 (KDIGO 2024 CKD Guideline)',
      inputs: {
        'SCr': '${serumCreatinineMgDl.toStringAsFixed(2)} mg/dL',
        'Age': '$ageYears yrs',
        'Sex': isFemale ? 'Female' : 'Male',
      },
    );
  }

  /// National Early Warning Score 2 (NEWS2).
  static CalculatorResult news2({
    required int respiratoryRate,
    required int spo2,
    required bool onSupplementalOxygen,
    required int systolicBp,
    required int heartRate,
    required bool alertMentation,
    required double tempCelsius,
  }) {
    int rrScore(int r) => (r <= 8 || r >= 25) ? 3 : (r >= 21 ? 2 : (r <= 11 ? 1 : 0));
    int spo2Score(int s) => s <= 91 ? 3 : (s <= 93 ? 2 : (s <= 95 ? 1 : 0));
    int bpScore(int b) => (b <= 90 || b >= 220) ? 3 : (b <= 100 ? 2 : (b <= 110 ? 1 : 0));
    int hrScore(int h) => (h <= 40 || h >= 131) ? 3 : (h >= 111 ? 2 : ((h <= 50 || h >= 91) ? 1 : 0));
    int tempScore(double t) => t <= 35.0 ? 3 : (t >= 39.1 ? 2 : ((t <= 36.0 || t >= 38.1) ? 1 : 0));

    final parts = [
      rrScore(respiratoryRate),
      spo2Score(spo2),
      onSupplementalOxygen ? 2 : 0,
      bpScore(systolicBp),
      hrScore(heartRate),
      alertMentation ? 0 : 3,
      tempScore(tempCelsius),
    ];
    final total = parts.fold<int>(0, (a, b) => a + b);
    final anyThree = parts.any((p) => p == 3);

    final String tier;
    final String interp;
    if (total >= 7) {
      tier = 'Critical';
      interp = 'High clinical risk (NEWS2 >= 7): immediate emergency/critical care team assessment & continuous monitoring.';
    } else if (total >= 5 || anyThree) {
      tier = 'High';
      interp = anyThree && total < 5
          ? 'Low–medium risk with a red score (3 in a single parameter): urgent clinician bedside review.'
          : 'Medium clinical risk (NEWS2 5–6): urgent clinician review and consider sepsis/escalation pathway.';
    } else if (total >= 1) {
      tier = 'Moderate';
      interp = 'Low clinical risk (NEWS2 1–4): registered nurse assessment and 4–6 hourly observations.';
    } else {
      tier = 'Low';
      interp = 'NEWS2 0: routine monitoring per institutional policy.';
    }

    return CalculatorResult(
      name: 'NEWS2 Early Warning Score',
      scoreDisplay: '$total / 20${anyThree ? ' (includes single-parameter 3)' : ''}',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Use SpO2 Scale 2 (target 88–92%) for patients with confirmed hypercapnic respiratory failure (e.g., COPD).',
        'A low NEWS2 never overrides clinician concern.',
      ],
      source: 'Royal College of Physicians (UK) — NEWS2 (2017, updated 2020)',
      inputs: {
        'RR': '$respiratoryRate/min',
        'SpO2': '$spo2%${onSupplementalOxygen ? ' (O2)' : ' (RA)'}',
        'SBP': '$systolicBp mmHg',
        'HR': '$heartRate bpm',
        'Temp': '${tempCelsius.toStringAsFixed(1)} °C',
        'Consciousness': alertMentation ? 'Alert' : 'CVPU (Altered)',
      },
    );
  }

  /// Quick SOFA (qSOFA) for bedside sepsis screening.
  static CalculatorResult qsofa({
    required int respiratoryRate,
    required int systolicBp,
    required bool alteredMentation,
  }) {
    final score = (respiratoryRate >= 22 ? 1 : 0) +
        (systolicBp <= 100 ? 1 : 0) +
        (alteredMentation ? 1 : 0);
    final tier = score >= 2 ? 'Critical' : (score == 1 ? 'Moderate' : 'Low');
    final interp = score >= 2
        ? 'qSOFA >= 2: elevated risk of poor outcome in suspected infection — assess full SOFA, lactate, blood cultures, and Sepsis-3 escalation.'
        : 'qSOFA < 2: does not rule out sepsis (low sensitivity); correlate with full clinical picture and NEWS2/SIRS.';
    return CalculatorResult(
      name: 'qSOFA (Sepsis-3)',
      scoreDisplay: '$score / 3',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Surviving Sepsis Campaign 2021 recommends against using qSOFA as a single screening tool alone.',
      ],
      source: 'Singer M et al. JAMA 2016 (Sepsis-3); Surviving Sepsis Campaign 2021',
      inputs: {
        'RR >= 22': respiratoryRate >= 22 ? 'Yes ($respiratoryRate)' : 'No ($respiratoryRate)',
        'SBP <= 100': systolicBp <= 100 ? 'Yes ($systolicBp)' : 'No ($systolicBp)',
        'Altered mentation': alteredMentation ? 'Yes' : 'No',
      },
    );
  }

  /// CURB-65 for Community-Acquired Pneumonia severity.
  static CalculatorResult curb65({
    required bool confusion,
    required bool bunOver19,
    required bool rr30OrMore,
    required bool lowBp,
    required bool age65OrMore,
  }) {
    final score = [confusion, bunOver19, rr30OrMore, lowBp, age65OrMore].where((b) => b).length;
    final tier = score >= 3 ? 'Critical' : (score == 2 ? 'High' : 'Low');
    final interp = score >= 3
        ? 'CURB-65 $score: Severe pneumonia (~15–40% 30-day mortality) — inpatient admission; consider ICU if score 4–5.'
        : (score == 2
            ? 'CURB-65 2: Moderate severity (~9% mortality) — consider short inpatient stay or closely supervised outpatient care.'
            : 'CURB-65 $score: Low severity (<3% mortality) — outpatient management may be appropriate if clinically stable & able to take PO.');
    return CalculatorResult(
      name: 'CURB-65 (CAP Severity)',
      scoreDisplay: '$score / 5',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Always incorporate oxygenation (SpO2), social support, oral intake, and comorbidities.',
      ],
      source: 'Lim WS et al. Thorax 2003; ATS/IDSA CAP Guideline 2019; NICE NG138',
      inputs: {
        'Confusion': confusion ? 'Yes' : 'No',
        'BUN > 19 mg/dL': bunOver19 ? 'Yes' : 'No',
        'RR >= 30': rr30OrMore ? 'Yes' : 'No',
        'SBP < 90 or DBP <= 60': lowBp ? 'Yes' : 'No',
        'Age >= 65': age65OrMore ? 'Yes' : 'No',
      },
    );
  }

  /// CHA2DS2-VASc score for atrial fibrillation stroke risk.
  static CalculatorResult cha2ds2Vasc({
    required bool chf,
    required bool hypertension,
    required int ageYears,
    required bool diabetes,
    required bool strokeOrTia,
    required bool vascularDisease,
    required bool isFemale,
  }) {
    var score = 0;
    if (chf) score += 1;
    if (hypertension) score += 1;
    if (ageYears >= 75) {
      score += 2;
    } else if (ageYears >= 65) {
      score += 1;
    }
    if (diabetes) score += 1;
    if (strokeOrTia) score += 2;
    if (vascularDisease) score += 1;
    if (isFemale) score += 1;

    final nonSexScore = score - (isFemale ? 1 : 0);
    final tier = nonSexScore >= 2 ? 'High' : (nonSexScore == 1 ? 'Moderate' : 'Low');
    final interp = nonSexScore >= 2
        ? 'Score $score (non-sex $nonSexScore): Oral anticoagulation is generally recommended (assess bleeding risk & renal function).'
        : (nonSexScore == 1
            ? 'Score $score (non-sex 1): Consider oral anticoagulation based on net clinical benefit and patient preference.'
            : 'Score $score (non-sex 0): Low stroke risk — anticoagulation generally not indicated.');
    return CalculatorResult(
      name: 'CHA₂DS₂-VASc (AFib Stroke Risk)',
      scoreDisplay: '$score / 9',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Applies to non-valvular atrial fibrillation; pair with HAS-BLED to address modifiable bleeding risks.',
      ],
      source: 'Lip GYH et al. Chest 2010; ACC/AHA/ACCP/HRS 2023 AFib Guideline',
      inputs: {
        'Age': '$ageYears yrs',
        'Sex': isFemale ? 'Female (+1)' : 'Male',
        'CHF/HTN/DM': '${chf ? 'CHF ' : ''}${hypertension ? 'HTN ' : ''}${diabetes ? 'DM' : ''}'.trim().isEmpty
            ? 'None'
            : '${chf ? 'CHF ' : ''}${hypertension ? 'HTN ' : ''}${diabetes ? 'DM' : ''}'.trim(),
        'Prior Stroke/TIA': strokeOrTia ? 'Yes (+2)' : 'No',
        'Vascular disease': vascularDisease ? 'Yes (+1)' : 'No',
      },
    );
  }

  /// Wells Score for Pulmonary Embolism (PE).
  static CalculatorResult wellsPe({
    required bool clinicalDvt,
    required bool peMostLikely,
    required bool hrOver100,
    required bool immobilizationOrSurgery,
    required bool previousDvtPe,
    required bool hemoptysis,
    required bool activeMalignancy,
  }) {
    var score = 0.0;
    if (clinicalDvt) score += 3.0;
    if (peMostLikely) score += 3.0;
    if (hrOver100) score += 1.5;
    if (immobilizationOrSurgery) score += 1.5;
    if (previousDvtPe) score += 1.5;
    if (hemoptysis) score += 1.0;
    if (activeMalignancy) score += 1.0;

    final tier = score > 6.0 ? 'High' : (score > 4.0 ? 'High' : (score >= 2.0 ? 'Moderate' : 'Low'));
    final interp = score > 4.0
        ? 'Wells PE ${score.toStringAsFixed(1)} (PE Likely): proceed directly to CTPA (or V/Q scan if contrast contraindicated) rather than D-dimer.'
        : 'Wells PE ${score.toStringAsFixed(1)} (PE Unlikely): consider PERC rule (if low risk) or age-adjusted D-dimer to rule out PE.';
    return CalculatorResult(
      name: 'Wells Score for PE',
      scoreDisplay: '${score.toStringAsFixed(1)} / 12.5',
      riskTier: tier,
      interpretation: interp,
      caveats: const [
        'Clinical gestalt ("PE #1 diagnosis") carries 3 points; check renal function/contrast allergy before CTPA.',
      ],
      source: 'Wells PS et al. Thromb Haemost 2000; ESC 2019 PE Guideline',
      inputs: {
        'DVT signs (+3)': clinicalDvt ? 'Yes' : 'No',
        'PE most likely (+3)': peMostLikely ? 'Yes' : 'No',
        'HR > 100 (+1.5)': hrOver100 ? 'Yes' : 'No',
        'Immob/Surgery (+1.5)': immobilizationOrSurgery ? 'Yes' : 'No',
        'Prior DVT/PE (+1.5)': previousDvtPe ? 'Yes' : 'No',
        'Hemoptysis (+1)': hemoptysis ? 'Yes' : 'No',
        'Malignancy (+1)': activeMalignancy ? 'Yes' : 'No',
      },
    );
  }
}
