import 'advanced_clinical.dart';
import 'command_center.dart';
import 'drug_knowledge.dart';
import 'models.dart';
import 'safety_engine.dart';

enum AssistantMode {
  ask('Ask ClinicBridge', 'Clinical Q&A, drug safety, guidelines & reasoning'),
  caseDiscussion('Discuss a Case', 'Multi-turn differential, red flags & missing info'),
  research('Medical Research', 'Peer-reviewed guidelines & live PubMed citations'),
  dictation('Dictation & Docs', 'Voice/text to SOAP, referrals & discharge drafts'),
  responsibilities('Responsibilities', 'Closed-loop tasks, callbacks & shift handoffs');

  const AssistantMode(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

class ProposedTaskAction {
  const ProposedTaskAction({
    required this.title,
    required this.kind,
    required this.priority,
    required this.due,
    this.encounterId,
  });

  final String title;
  final TaskKind kind;
  final SafetyPriority priority;
  final DateTime due;
  final String? encounterId;
}

class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.isDoctor,
    required this.mode,
    required this.text,
    required this.timestamp,
    this.reasoning,
    this.assumptions = const [],
    this.missingInfo = const [],
    this.evidence = const [],
    this.proposedTasks = const [],
    this.documentDraft,
    this.isUrgentEscalation = false,
  });

  final String id;
  final bool isDoctor;
  final AssistantMode mode;
  final String text;
  final DateTime timestamp;
  final String? reasoning;
  final List<String> assumptions;
  final List<String> missingInfo;
  final List<EvidenceSource> evidence;
  final List<ProposedTaskAction> proposedTasks;
  final ClinicalDocumentDraft? documentDraft;
  final bool isUrgentEscalation;
}

/// Active multi-turn case memory for Mode B & Mode A conversations.
class CaseMemory {
  int? ageYears;
  String? sex;
  double? egfr;
  final Set<String> conditions = {};
  final Set<String> medications = {};
  final Set<String> symptoms = {};
  final Set<String> allergies = {};
  String lastReasoning = '';
  List<String> lastAssumptions = const [];
  ClinicalDocumentDraft? activeDraft;

  void clear() {
    ageYears = null;
    sex = null;
    egfr = null;
    conditions.clear();
    medications.clear();
    symptoms.clear();
    allergies.clear();
    lastReasoning = '';
    lastAssumptions = const [];
    activeDraft = null;
  }

  static final RegExp _clauseSplit = RegExp(
    r'[.!?\n;]+|\b(?:but|however|although|except|though|yet)\b',
    caseSensitive: false,
  );
  static final RegExp _negationCue = RegExp(
    r'\b(?:no|not|denies|denied|deny|without|negative\s+for|rules?\s+out|ruled\s+out|absent|absence\s+of|free\s+of|never|neither|nor|none|stopped|discontinued|off|held|holding|avoid|avoids|doesn\x27?t\s+(?:have|take)|does\s+not\s+(?:have|take))\b',
    caseSensitive: false,
  );
  static final RegExp _affirmationReset = RegExp(
    r'\b(?:has|have|had|reports?|reported|reporting|presents?\s+with|presenting\s+with|complains?\s+of|taking|takes|takes\s+daily|started|prescribed|positive\s+for|confirmed|diagnosed\s+with|with\s+active)\b',
    caseSensitive: false,
  );
  static final RegExp _trailingNegation = RegExp(
    r'^\s*(?:is|was|are|were)?\s*(?:absent|negative|ruled\s+out|denied|unlikely|resolved|discontinued|stopped|held)\b',
    caseSensitive: false,
  );

  /// Returns true only when [term] appears in [text] in a non-negated clinical context.
  /// Prevents ruled-out findings ("denies chest pain, no fever, not on warfarin") from
  /// being recorded as present in CaseMemory.
  static bool isTermAffirmed(String text, String term) {
    final termRe = RegExp('\\b${RegExp.escape(term)}\\b', caseSensitive: false);
    for (final clause in text.split(_clauseSplit)) {
      for (final match in termRe.allMatches(clause)) {
        final before = clause.substring(0, match.start);
        final after = clause.substring(match.end);
        if (_trailingNegation.hasMatch(after)) continue;

        final negMatches = _negationCue.allMatches(before).toList();
        if (negMatches.isEmpty) return true;

        final lastNegEnd = negMatches.last.end;
        final afterNeg = before.substring(lastNegEnd);
        if (_affirmationReset.hasMatch(afterNeg)) return true;
      }
    }
    return false;
  }

  /// Extracts structured clinical facts from natural conversational language
  /// without ever inventing unstated findings or recording negated/ruled-out terms.
  void ingestText(String text) {
    final lower = text.toLowerCase();

    // Age extraction (e.g., "who is 67", "67yo", "67-year-old", "age 67")
    final ageMatch = RegExp(
      r'(?:\b(?:is|age|aged)\s+(\d{1,3})\b|\b(\d{1,3})\s*(?:-?\s*year-?\s*old|yo|y/o)\b)',
      caseSensitive: false,
    ).firstMatch(text);
    final ageStr = ageMatch?.group(1) ?? ageMatch?.group(2);
    if (ageStr != null) {
      final parsed = int.tryParse(ageStr);
      if (parsed != null && parsed >= 0 && parsed <= 120) ageYears = parsed;
    }

    // Sex hints
    if (RegExp(r'\b(female|woman|she|her)\b').hasMatch(lower)) {
      sex = 'female';
    } else if (RegExp(r'\b(male|man|he|his)\b').hasMatch(lower)) {
      sex = 'male';
    }

    // eGFR extraction (e.g., "eGFR is 34", "GFR 34")
    final egfrMatch = RegExp(r'\be?gfr\s*(?:is|of|=|:)?\s*(\d{1,3}(?:\.\d+)?)', caseSensitive: false).firstMatch(text);
    if (egfrMatch != null) {
      egfr = double.tryParse(egfrMatch.group(1)!);
    }

    // Conditions (negation-aware)
    const condTerms = [
      'diabetic', 'diabetes', 'hypertensive', 'hypertension', 'ckd', 'kidney',
      'heart failure', 'chf', 'afib', 'atrial fibrillation', 'copd', 'asthma',
      'pneumonia', 'influenza', 'sepsis', 'pregnant', 'pregnancy',
    ];
    for (final c in condTerms) {
      if (isTermAffirmed(text, c)) {
        conditions.add(c);
      } else if (RegExp('\\b${RegExp.escape(c)}\\b', caseSensitive: false).hasMatch(lower)) {
        conditions.remove(c);
      }
    }

    // Symptoms / red flags (negation-aware)
    const sympTerms = [
      'chest pain', 'shortness of breath', 'dyspnea', 'abdominal pain',
      'abdominal discomfort', 'fever', 'confusion', 'syncope', 'weakness',
      'cough', 'dizziness', 'edema', 'bleeding', 'headache', 'hypotension',
    ];
    for (final s in sympTerms) {
      if (isTermAffirmed(text, s)) {
        symptoms.add(s);
      } else if (RegExp('\\b${RegExp.escape(s)}\\b', caseSensitive: false).hasMatch(lower)) {
        symptoms.remove(s);
      }
    }

    // Known medications from DrugKnowledge (negation-aware)
    final allDrugs = <String>{
      ...DrugKnowledge.renalAlerts.keys,
      ...DrugKnowledge.qtcProlonging,
      ...DrugKnowledge.beersGeriatric.keys,
      for (final v in DrugKnowledge.therapeuticClasses.values) ...v,
      for (final v in DrugKnowledge.allergyClasses.values) ...v,
    };
    for (final d in allDrugs) {
      if (isTermAffirmed(text, d)) {
        medications.add(d);
      } else if (RegExp('\\b${RegExp.escape(d)}\\b', caseSensitive: false).hasMatch(lower)) {
        medications.remove(d);
      }
    }
  }

  void hydrateFromPatient(Patient? patient, List<LedgerEntry> items) {
    if (patient == null) return;
    ageYears ??= patient.ageOn(DateTime.now());
    sex ??= patient.sex;
    for (final item in items) {
      if (item.category == ItemCategory.medication && !DrugKnowledge.isNone(item.value)) {
        medications.add(item.value);
      } else if (item.category == ItemCategory.allergy && !DrugKnowledge.isNoKnownAllergy(item.value)) {
        allergies.add(item.value);
      } else if (item.category == ItemCategory.problem) {
        conditions.add(item.value);
      } else if (item.category == ItemCategory.complaint) {
        symptoms.add(item.value);
      } else if (item.category == ItemCategory.investigation) {
        ingestText('${item.label} ${item.value}');
      }
    }
  }
}

class ConversationalClinicalAssistant {
  /// Generates an explainable, clinically structured response across Modes A–E.
  /// Never invents patient findings, lab results, or citations; never independently
  /// prescribes or closes critical safety tasks.
  static Future<AssistantMessage> respond({
    required AssistantMode mode,
    required String doctorText,
    required CaseMemory memory,
    required ClinicalJurisdiction jurisdiction,
    required CareSetting careSetting,
    Patient? activePatient,
    Encounter? activeEncounter,
    List<LedgerEntry> activeItems = const [],
    List<ClinicalTask> allOpenTasks = const [],
    List<PredictiveSafetyWarning> activeWarnings = const [],
    ClinicalDocType selectedDocType = ClinicalDocType.soap,
    bool enableLivePubMed = true,
  }) async {
    final now = DateTime.now();
    final msgId = 'asst_${now.microsecondsSinceEpoch}';
    final lower = doctorText.toLowerCase().trim();

    memory.hydrateFromPatient(activePatient, activeItems);
    memory.ingestText(doctorText);

    // Universal: "Why do you think that?" reasoning transparency (Prompt 1A)
    if (RegExp(r'\bwhy do you think|explain your reasoning|how did you conclude\b', caseSensitive: false)
        .hasMatch(lower)) {
      final reasoning = memory.lastReasoning.isEmpty
          ? 'My responses combine confirmed facts from the active patient ledger and your current conversation with deterministic safety rules (DrugKnowledge, clinical calculators, and verified guidelines).'
          : memory.lastReasoning;
      return AssistantMessage(
        id: msgId,
        isDoctor: false,
        mode: mode,
        timestamp: now,
        text: 'Here is how I arrived at that assessment:\n\n'
            '• Reasoning: $reasoning\n'
            '• Assumptions: ${memory.lastAssumptions.isEmpty ? 'None beyond stated facts.' : memory.lastAssumptions.join('; ')}\n'
            '• Guardrail: I separate confirmed chart facts from working possibilities — please tell me which finding does not fit and we will revise immediately.',
        reasoning: reasoning,
        assumptions: memory.lastAssumptions,
      );
    }

    switch (mode) {
      case AssistantMode.ask:
        return _handleAsk(msgId, now, doctorText, memory, jurisdiction, activePatient);
      case AssistantMode.caseDiscussion:
        return _handleCase(msgId, now, doctorText, memory, jurisdiction, activePatient);
      case AssistantMode.research:
        return _handleResearch(msgId, now, doctorText, jurisdiction, enableLivePubMed);
      case AssistantMode.dictation:
        return _handleDictation(
          msgId,
          now,
          doctorText,
          memory,
          selectedDocType,
          activePatient,
          activeItems,
        );
      case AssistantMode.responsibilities:
        return _handleResponsibilities(
          msgId,
          now,
          doctorText,
          careSetting,
          activePatient,
          activeEncounter,
          allOpenTasks,
          activeWarnings,
        );
    }
  }

  static AssistantMessage _handleAsk(
    String id,
    DateTime now,
    String text,
    CaseMemory memory,
    ClinicalJurisdiction jurisdiction,
    Patient? patient,
  ) {
    final evidence = GlobalClinicalKnowledgeEngine.searchCurated(text, jurisdiction: jurisdiction).take(3).toList();
    final safetyFlags = DrugKnowledge.evaluateAdvancedSafety(
      medications: memory.medications.toList(),
      egfr: memory.egfr,
      ageYears: memory.ageYears,
    );
    final missing = <String>[];
    if (text.toLowerCase().contains('medication') || text.toLowerCase().contains('kidney') || text.toLowerCase().contains('renal')) {
      if (memory.medications.isEmpty) missing.add('Current medication list & doses');
      if (memory.egfr == null) missing.add('Most recent eGFR / serum creatinine trend');
    }

    final buf = StringBuffer();
    if (patient != null) {
      buf.writeln('Active context: ${patient.fullName} (age ${patient.ageOn(now)}, ${patient.sex}).\n');
    }
    if (safetyFlags.isNotEmpty) {
      buf.writeln('Medication & Clinical Safety Considerations:');
      for (final f in safetyFlags) {
        buf.writeln('• $f');
      }
      buf.writeln('');
    }
    if (evidence.isNotEmpty) {
      buf.writeln('Established Guideline Guidance (${jurisdiction.label}):');
      for (final e in evidence) {
        buf.writeln('• ${e.issuingOrg} (${e.publicationDate}): ${e.keyFindings}');
      }
      buf.writeln('');
    } else if (safetyFlags.isEmpty) {
      buf.writeln(
        'I can help review clinical questions, medication safety (renal/QTc/Beers/allergy checks), clinical scores (eGFR, NEWS2, qSOFA, CURB-65, CHA2DS2-VASc, Wells PE), and guideline comparisons.',
      );
    }
    if (missing.isNotEmpty) {
      buf.writeln('Missing information that would sharpen this review:\n• ${missing.join('\n• ')}');
    }
    buf.writeln('\nClinician judgment governs all diagnosis and prescribing decisions. Ask "Why do you think that?" anytime.');

    memory.lastReasoning =
        'Evaluated stated clinical terms against curated ${jurisdiction.label} guidelines and deterministic DrugKnowledge safety rules.';
    memory.lastAssumptions = [
      if (memory.egfr != null) 'Assumes eGFR ${memory.egfr!.toStringAsFixed(0)} reflects steady-state renal function (verify no AKI).',
      if (memory.medications.isEmpty) 'Full medication list not yet supplied.',
    ];

    return AssistantMessage(
      id: id,
      isDoctor: false,
      mode: AssistantMode.ask,
      timestamp: now,
      text: buf.toString().trim(),
      reasoning: memory.lastReasoning,
      assumptions: memory.lastAssumptions,
      missingInfo: missing,
      evidence: evidence,
    );
  }

  static AssistantMessage _handleCase(
    String id,
    DateTime now,
    String text,
    CaseMemory memory,
    ClinicalJurisdiction jurisdiction,
    Patient? patient,
  ) {
    final lower = text.toLowerCase();

    // Support challenging the assistant without defensiveness (Prompt 1B)
    if (RegExp(r"\bdon't think|disagree|doesn't explain|not convinced|wrong diagnosis\b", caseSensitive: false)
        .hasMatch(lower)) {
      memory.lastReasoning = 'Re-opening differential diagnosis after clinician challenge to avoid anchoring bias.';
      return AssistantMessage(
        id: id,
        isDoctor: false,
        mode: AssistantMode.caseDiscussion,
        timestamp: now,
        text: 'That is a very reasonable concern — let us set aside the earlier hypothesis and reconsider objectively.\n\n'
            '1. Which specific symptoms, exam findings, or labs do not fit the prior explanation?\n'
            '2. Are there timeline clues (onset, progression, exposures) or alternative organ systems we should widen the differential to include?\n\n'
            'Share those details and I will rebuild the differential and investigation checklist from scratch.',
        reasoning: memory.lastReasoning,
        missingInfo: const ['Discordant findings', 'Symptom timeline & progression'],
      );
    }

    final redFlags = <String>[];
    if (memory.symptoms.contains('chest pain') || memory.symptoms.contains('shortness of breath')) {
      redFlags.add('Cardiopulmonary red flag: evaluate ACS, PE, acute decompensated HF, and pneumothorax urgently.');
    }
    if (memory.symptoms.contains('confusion') || memory.symptoms.contains('hypotension')) {
      redFlags.add('Hemodynamic/neurologic red flag: check NEWS2/qSOFA, lactate, capillary glucose, and immediate escalation.');
    }
    if (memory.egfr != null && memory.egfr! < 30) {
      redFlags.add('Severe renal impairment (eGFR < 30): check for AKI, hyperkalemia, acidosis, and contraindicated drugs (e.g., metformin, NSAIDs).');
    }

    final missing = <String>[];
    if (memory.medications.isEmpty) missing.add('Current medication list & recent dose changes');
    if (memory.allergies.isEmpty) missing.add('Confirmed drug allergy status');
    if (memory.egfr == null && (memory.conditions.contains('kidney') || memory.conditions.contains('diabetic') || memory.conditions.contains('ckd'))) {
      missing.add('Most recent eGFR, serum creatinine trend & K+');
    }
    if (memory.symptoms.isEmpty) missing.add('Primary presenting symptoms, onset & current vitals');

    final safetyFlags = DrugKnowledge.evaluateAdvancedSafety(
      medications: memory.medications.toList(),
      egfr: memory.egfr,
      ageYears: memory.ageYears,
    );
    final evidence = GlobalClinicalKnowledgeEngine.searchCurated(
      '${memory.conditions.join(' ')} ${memory.symptoms.join(' ')} $text',
      jurisdiction: jurisdiction,
    ).take(3).toList();

    final buf = StringBuffer()
      ..writeln('Structured Case Snapshot (Confirmed Facts Only):')
      ..writeln('• Patient: ${patient?.fullName ?? 'Active discussion'}'
          '${memory.ageYears != null ? ', ${memory.ageYears}y' : ''}'
          '${memory.sex != null ? ' ${memory.sex}' : ''}')
      ..writeln('• Conditions noted: ${memory.conditions.isEmpty ? 'None stated yet' : memory.conditions.join(', ')}')
      ..writeln('• Symptoms noted: ${memory.symptoms.isEmpty ? 'None stated yet' : memory.symptoms.join(', ')}')
      ..writeln('• Medications noted: ${memory.medications.isEmpty ? 'None stated yet' : memory.medications.join(', ')}')
      ..writeln('• Renal function: ${memory.egfr != null ? 'eGFR ${memory.egfr!.toStringAsFixed(0)} mL/min/1.73m²' : 'Not yet provided'}');

    if (redFlags.isNotEmpty) {
      buf.writeln('\nURGENT RED FLAGS TO CONSIDER:');
      for (final r in redFlags) {
        buf.writeln('• $r');
      }
    }
    if (safetyFlags.isNotEmpty) {
      buf.writeln('\nMedication Safety Considerations:');
      for (final s in safetyFlags) {
        buf.writeln('• $s');
      }
    }
    if (missing.isNotEmpty) {
      buf.writeln('\nKey Missing Information (would improve accuracy):');
      for (final m in missing) {
        buf.writeln('• $m');
      }
    }
    buf.writeln('\nNote: Working considerations only — not a confirmed diagnosis or treatment order.');

    memory.lastReasoning =
        'Synthesized stated patient history (${memory.conditions.length} conditions, ${memory.medications.length} meds, eGFR=${memory.egfr ?? 'unknown'}) and screened for red flags & renal/interaction risks.';
    memory.lastAssumptions = [
      'Only explicitly stated or ledger-recorded facts were included; unstated labs/exams were not assumed.',
    ];

    return AssistantMessage(
      id: id,
      isDoctor: false,
      mode: AssistantMode.caseDiscussion,
      timestamp: now,
      text: buf.toString().trim(),
      reasoning: memory.lastReasoning,
      assumptions: memory.lastAssumptions,
      missingInfo: missing,
      evidence: evidence,
      isUrgentEscalation: redFlags.isNotEmpty,
    );
  }

  static Future<AssistantMessage> _handleResearch(
    String id,
    DateTime now,
    String text,
    ClinicalJurisdiction jurisdiction,
    bool enableLivePubMed,
  ) async {
    final curated = GlobalClinicalKnowledgeEngine.searchCurated(text, jurisdiction: jurisdiction);
    final live = enableLivePubMed ? await GlobalClinicalKnowledgeEngine.searchPubMedLive(text, maxResults: 3) : const <EvidenceSource>[];
    final combined = [...curated.take(3), ...live];

    final buf = StringBuffer();
    if (combined.isEmpty) {
      buf.writeln(
        'No matching curated guideline or live PubMed record was returned for "$text". '
        'I will not invent citations — try specific clinical terms (e.g., "CKD eGFR metformin", "sepsis qSOFA", "atrial fibrillation DOAC", "community-acquired pneumonia").',
      );
    } else {
      buf.writeln('Evidence Summary (${curated.length} curated guideline matches, ${live.length} live PubMed results):\n');
      for (final src in combined) {
        buf
          ..writeln('• [${src.studyType}] ${src.title}')
          ..writeln('  Source: ${src.issuingOrg} (${src.publicationDate}, ${src.version})')
          ..writeln('  Findings: ${src.keyFindings}')
          ..writeln('  Limitations: ${src.limitations}')
          ..writeln('  Uncertainty: ${src.uncertainty}')
          ..writeln('  Link: ${src.url}\n');
      }
      buf.writeln('Established guidelines are separated from individual PubMed studies. Tap any card in the Evidence Panel to open the primary source.');
    }

    return AssistantMessage(
      id: id,
      isDoctor: false,
      mode: AssistantMode.research,
      timestamp: now,
      text: buf.toString().trim(),
      evidence: combined,
      reasoning: 'Queried verified local clinical guidelines (${jurisdiction.label}) and live NCBI PubMed E-utilities.',
    );
  }

  static AssistantMessage _handleDictation(
    String id,
    DateTime now,
    String text,
    CaseMemory memory,
    ClinicalDocType selectedType,
    Patient? patient,
    List<LedgerEntry> activeItems,
  ) {
    final lower = text.toLowerCase();
    final isRevision = memory.activeDraft != null &&
        (lower.contains('shorter') ||
            lower.contains('concise') ||
            lower.contains('separate section') ||
            lower.contains('medication list') ||
            lower.contains('rewrite') ||
            lower.contains('referral to'));

    final draft = isRevision
        ? ClinicalDocumentationEngine.reviseConversationally(
            current: memory.activeDraft!,
            instruction: text,
            patient: patient,
            activeItems: activeItems,
          )
        : ClinicalDocumentationEngine.draftFromDictation(
            type: selectedType,
            dictation: text,
            patient: patient,
            activeItems: activeItems,
          );
    memory.activeDraft = draft;

    return AssistantMessage(
      id: id,
      isDoctor: false,
      mode: AssistantMode.dictation,
      timestamp: now,
      text: '${isRevision ? 'Updated' : 'Structured'} **${draft.title}** draft ready for clinician review.\n\n'
          '${draft.renderPlainText()}\n\n'
          'Say "make that shorter", "add the medication list", or "rewrite as a referral to cardiology" to revise — or tap **Review & Approve to Record** below.',
      documentDraft: draft,
      reasoning: 'Structured solely from dictated speech and verified active patient ledger entries without fabricating exam findings.',
    );
  }

  static AssistantMessage _handleResponsibilities(
    String id,
    DateTime now,
    String text,
    CareSetting careSetting,
    Patient? patient,
    Encounter? encounter,
    List<ClinicalTask> openTasks,
    List<PredictiveSafetyWarning> warnings,
  ) {
    final lower = text.toLowerCase();
    final proposed = <ProposedTaskAction>[];

    if (lower.contains('remind') || lower.contains('create') || lower.contains('follow-up') || lower.contains('follow up') || lower.contains('callback')) {
      final tomorrow = lower.contains('tomorrow');
      final due = tomorrow ? now.add(const Duration(days: 1)) : now.add(const Duration(hours: 4));
      final isLab = lower.contains('blood') || lower.contains('lab') || lower.contains('result');
      proposed.add(ProposedTaskAction(
        title: text.trim(),
        kind: isLab ? TaskKind.pendingInvestigation : TaskKind.followUp,
        priority: isLab ? SafetyPriority.critical : SafetyPriority.high,
        due: due,
        encounterId: encounter?.id,
      ));
    }

    final buf = StringBuffer();
    if (proposed.isNotEmpty) {
      buf.writeln('I have prepared ${proposed.length} clinical responsibility task for your review (${careSetting.label}):');
      for (final p in proposed) {
        buf.writeln('• [${p.priority.label}] ${p.title} (Due ${p.due.toLocal().toString().substring(0, 16)})');
      }
      buf.writeln('\nPlease review and tap **Confirm & Assign** below — I never assign or close safety tasks without clinician confirmation.');
    } else {
      buf.writeln('Outstanding Clinical Responsibilities (${careSetting.hubTitle}):');
      buf.writeln('• Open tasks: ${openTasks.length}');
      buf.writeln('• Active safety warnings: ${warnings.length}');
      if (warnings.isNotEmpty) {
        buf.writeln('\nTop priorities requiring attention:');
        for (final w in warnings.take(5)) {
          buf.writeln('• [${w.priority.label}] ${w.patientName != null ? '${w.patientName}: ' : ''}${w.trigger} (Owner: ${w.responsibleClinician})');
        }
      } else {
        buf.writeln('No critical workflow escalations active right now.');
      }
      buf.writeln('\nTry saying: "Remind me to review blood results tomorrow" or "Create a follow-up for the patient discharged today".');
    }

    return AssistantMessage(
      id: id,
      isDoctor: false,
      mode: AssistantMode.responsibilities,
      timestamp: now,
      text: buf.toString().trim(),
      proposedTasks: proposed,
      reasoning: 'Read directly from ClinicBridge Safety Tracker and Predictive Workflow Safety Engine.',
    );
  }
}
