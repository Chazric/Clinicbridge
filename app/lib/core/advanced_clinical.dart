import 'drug_knowledge.dart';
import 'models.dart';

// ---------------------------------------------------------------------------
// 1. Advanced Medication Reconciliation (Prompt 2E)
// ---------------------------------------------------------------------------

enum MedSource {
  patientHistory('Patient History'),
  hospitalRecord('Clinic / Hospital Record'),
  pharmacy('Pharmacy Fill History'),
  admission('Admission List'),
  transfer('Transfer List'),
  discharge('Discharge Instructions');

  const MedSource(this.label);
  final String label;
}

class MedicationSourceEntry {
  MedicationSourceEntry({
    required this.id,
    required this.encounterId,
    required this.source,
    required this.drugName,
    required this.doseAndSchedule,
    required this.recordedAt,
    required this.recordedBy,
  });

  final String id;
  final String encounterId;
  final MedSource source;
  final String drugName;
  final String doseAndSchedule;
  final DateTime recordedAt;
  final String recordedBy;

  Map<String, dynamic> toJson() => {
        'id': id,
        'encounterId': encounterId,
        'source': source.name,
        'drugName': drugName,
        'doseAndSchedule': doseAndSchedule,
        'recordedAt': recordedAt.toIso8601String(),
        'recordedBy': recordedBy,
      };

  factory MedicationSourceEntry.fromJson(Map<String, dynamic> j) => MedicationSourceEntry(
        id: j['id'] as String,
        encounterId: j['encounterId'] as String,
        source: MedSource.values.firstWhere((s) => s.name == j['source'], orElse: () => MedSource.patientHistory),
        drugName: j['drugName'] as String,
        doseAndSchedule: j['doseAndSchedule'] as String,
        recordedAt: DateTime.parse(j['recordedAt'] as String),
        recordedBy: j['recordedBy'] as String,
      );
}

class MedDiscrepancy {
  MedDiscrepancy({
    required this.id,
    required this.encounterId,
    required this.kind,
    required this.summary,
    required this.sourcesInvolved,
    required this.severity,
    this.resolution,
    this.resolvedBy,
    this.resolvedAt,
  });

  final String id;
  final String encounterId;
  final String kind; // Omission | Dose mismatch | Duplicate therapy | Allergy conflict | Renal/Safety
  final String summary;
  final List<MedSource> sourcesInvolved;
  final String severity; // Critical | High | Moderate
  String? resolution;
  String? resolvedBy;
  DateTime? resolvedAt;

  bool get isResolved => resolution != null && resolvedBy != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'encounterId': encounterId,
        'kind': kind,
        'summary': summary,
        'sourcesInvolved': sourcesInvolved.map((s) => s.name).toList(),
        'severity': severity,
        'resolution': resolution,
        'resolvedBy': resolvedBy,
        'resolvedAt': resolvedAt?.toIso8601String(),
      };

  factory MedDiscrepancy.fromJson(Map<String, dynamic> j) => MedDiscrepancy(
        id: j['id'] as String,
        encounterId: j['encounterId'] as String,
        kind: j['kind'] as String,
        summary: j['summary'] as String,
        sourcesInvolved: ((j['sourcesInvolved'] as List?) ?? const [])
            .map((e) => MedSource.values.firstWhere((s) => s.name == e, orElse: () => MedSource.patientHistory))
            .toList(),
        severity: j['severity'] as String,
        resolution: j['resolution'] as String?,
        resolvedBy: j['resolvedBy'] as String?,
        resolvedAt: j['resolvedAt'] == null ? null : DateTime.parse(j['resolvedAt'] as String),
      );
}

class MedicationReconciliationEngine {
  static String _normDrug(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim().split(' ').first;

  /// Compares multi-source medication lists + documented allergies + optional eGFR/age.
  static List<MedDiscrepancy> reconcile({
    required String encounterId,
    required List<MedicationSourceEntry> entries,
    required List<String> allergies,
    double? egfr,
    int? ageYears,
  }) {
    final out = <MedDiscrepancy>[];
    final byDrug = <String, List<MedicationSourceEntry>>{};
    for (final e in entries) {
      byDrug.putIfAbsent(_normDrug(e.drugName), () => []).add(e);
    }

    final presentSources = entries.map((e) => e.source).toSet();

    for (final group in byDrug.entries) {
      final list = group.value;
      final drugLabel = list.first.drugName;
      final sources = list.map((e) => e.source).toSet().toList();

      // 1. Dose / schedule mismatch across sources
      final doses = list.map((e) => e.doseAndSchedule.trim().toLowerCase()).toSet();
      if (doses.length > 1) {
        final detail = list.map((e) => '${e.source.label}: ${e.doseAndSchedule}').join(' vs ');
        out.add(MedDiscrepancy(
          id: 'dose_${encounterId}_${group.key}',
          encounterId: encounterId,
          kind: 'Dose mismatch',
          summary: '$drugLabel differs across sources ($detail). Verify intended dose with clinician/pharmacist.',
          sourcesInvolved: sources,
          severity: 'High',
        ));
      }

      // 2. Omission between pharmacy/patient history and hospital/discharge list
      if (presentSources.contains(MedSource.discharge) &&
          !sources.contains(MedSource.discharge) &&
          (sources.contains(MedSource.patientHistory) || sources.contains(MedSource.pharmacy))) {
        out.add(MedDiscrepancy(
          id: 'omit_${encounterId}_${group.key}',
          encounterId: encounterId,
          kind: 'Omission',
          summary: '$drugLabel present in ${sources.map((s) => s.label).join(' / ')} but missing from Discharge Instructions — confirm intentional stop vs omission.',
          sourcesInvolved: [...sources, MedSource.discharge],
          severity: 'High',
        ));
      }

      // 3. Allergy conflicts
      for (final allergy in allergies) {
        final hit = DrugKnowledge.allergyConflict(allergy, drugLabel);
        if (hit != null) {
          out.add(MedDiscrepancy(
            id: 'allergy_${encounterId}_${group.key}',
            encounterId: encounterId,
            kind: 'Allergy conflict',
            summary: '$drugLabel conflicts with documented allergy "$allergy" ($hit).',
            sourcesInvolved: sources,
            severity: 'Critical',
          ));
        }
      }
    }

    // 4. Duplicate therapy across distinct drug entries
    final keys = byDrug.keys.toList();
    for (var i = 0; i < keys.length; i++) {
      for (var j = i + 1; j < keys.length; j++) {
        final dup = DrugKnowledge.duplicateTherapy(
          byDrug[keys[i]]!.first.drugName,
          byDrug[keys[j]]!.first.drugName,
        );
        if (dup != null) {
          out.add(MedDiscrepancy(
            id: 'dup_${encounterId}_${keys[i]}_${keys[j]}',
            encounterId: encounterId,
            kind: 'Duplicate therapy',
            summary: 'Possible duplicate $dup therapy: ${byDrug[keys[i]]!.first.drugName} and ${byDrug[keys[j]]!.first.drugName}.',
            sourcesInvolved: {
              ...byDrug[keys[i]]!.map((e) => e.source),
              ...byDrug[keys[j]]!.map((e) => e.source),
            }.toList(),
            severity: 'High',
          ));
        }
      }
    }

    // 5. Renal, QTc, and Geriatric Beers safety findings
    final safetyFindings = DrugKnowledge.evaluateAdvancedSafety(
      medications: entries.map((e) => '${e.drugName} ${e.doseAndSchedule}').toList(),
      egfr: egfr,
      ageYears: ageYears,
    );
    for (var i = 0; i < safetyFindings.length; i++) {
      out.add(MedDiscrepancy(
        id: 'safety_${encounterId}_$i',
        encounterId: encounterId,
        kind: 'Renal / Clinical Safety',
        summary: safetyFindings[i],
        sourcesInvolved: presentSources.toList(),
        severity: safetyFindings[i].contains('Triple Whammy') || safetyFindings[i].contains('contraindicated')
            ? 'Critical'
            : 'High',
      ));
    }

    return out;
  }
}

// ---------------------------------------------------------------------------
// 2. Multilingual Patient Understanding & Communication (Prompt 2G)
// ---------------------------------------------------------------------------

enum CommType {
  medication('Medication Instructions'),
  discharge('Discharge Instructions'),
  followUp('Follow-Up Plan'),
  appointment('Appointment Reminder');

  const CommType(this.label);
  final String label;
}

/// Never treats "delivered" as proof of patient comprehension.
enum CommDeliveryStatus {
  sent('Sent — awaiting delivery'),
  delivered('Delivered — comprehension NOT yet confirmed'),
  acknowledged('Patient Acknowledged'),
  unsuccessful('Unsuccessful — follow-up callback needed');

  const CommDeliveryStatus(this.label);
  final String label;
}

class PatientCommunication {
  PatientCommunication({
    required this.id,
    required this.encounterId,
    required this.type,
    required this.languageCode,
    required this.englishText,
    required this.translatedText,
    required this.teachBackQuestion,
    required this.createdBy,
    required this.createdAt,
    this.status = CommDeliveryStatus.sent,
    this.teachBackPassed = false,
    this.statusNote,
  });

  final String id;
  final String encounterId;
  final CommType type;
  final String languageCode;
  final String englishText;
  String translatedText;
  final String teachBackQuestion;
  final String createdBy;
  final DateTime createdAt;
  CommDeliveryStatus status;
  bool teachBackPassed;
  String? statusNote;

  Map<String, dynamic> toJson() => {
        'id': id,
        'encounterId': encounterId,
        'type': type.name,
        'languageCode': languageCode,
        'englishText': englishText,
        'translatedText': translatedText,
        'teachBackQuestion': teachBackQuestion,
        'createdBy': createdBy,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'teachBackPassed': teachBackPassed,
        'statusNote': statusNote,
      };

  factory PatientCommunication.fromJson(Map<String, dynamic> j) => PatientCommunication(
        id: j['id'] as String,
        encounterId: j['encounterId'] as String,
        type: CommType.values.firstWhere((t) => t.name == j['type'], orElse: () => CommType.discharge),
        languageCode: j['languageCode'] as String? ?? 'en',
        englishText: j['englishText'] as String,
        translatedText: j['translatedText'] as String? ?? j['englishText'] as String,
        teachBackQuestion: j['teachBackQuestion'] as String? ?? '',
        createdBy: j['createdBy'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        status: CommDeliveryStatus.values.firstWhere((s) => s.name == j['status'], orElse: () => CommDeliveryStatus.sent),
        teachBackPassed: j['teachBackPassed'] == true,
        statusNote: j['statusNote'] as String?,
      );

  static String defaultTeachBack(CommType type) => switch (type) {
        CommType.medication => 'In your own words, how and when will you take each medicine, and what side effects should make you call the clinic?',
        CommType.discharge => 'Can you tell me the warning signs that mean you should return to urgent care or the ER right away?',
        CommType.followUp => 'When is your next follow-up check or lab test, and how will we reach you with results?',
        CommType.appointment => 'Can you confirm the date, time, and what to bring to your appointment?',
      };
}

// ---------------------------------------------------------------------------
// 3. Clinical Documentation Assistant (Prompt 1D & 2F)
// ---------------------------------------------------------------------------

enum ClinicalDocType {
  soap('SOAP Note'),
  progressNote('Clinical Progress Note'),
  assessment('Patient Assessment'),
  consultation('Consultation Note'),
  referral('Referral Letter'),
  dischargeSummary('Discharge Summary'),
  medRec('Medication Reconciliation Summary'),
  followUp('Follow-Up Instructions'),
  handoff('Clinical Handoff Note');

  const ClinicalDocType(this.label);
  final String label;
}

class ClinicalDocumentDraft {
  ClinicalDocumentDraft({
    required this.type,
    required this.title,
    required this.sections,
    required this.sourceTranscript,
    this.specialtyTarget,
    this.clinicianApproved = false,
  });

  ClinicalDocType type;
  String title;
  Map<String, String> sections;
  final String sourceTranscript;
  String? specialtyTarget;
  bool clinicianApproved;

  String renderPlainText() {
    final buf = StringBuffer()
      ..writeln(title)
      ..writeln('Status: ${clinicianApproved ? 'CLINICIAN-APPROVED' : 'AI DRAFT — REQUIRES CLINICIAN REVIEW & APPROVAL'}')
      ..writeln('');
    for (final e in sections.entries) {
      buf
        ..writeln('${e.key.toUpperCase()}:')
        ..writeln(e.value.trim().isEmpty ? '[To be completed by clinician]' : e.value.trim())
        ..writeln('');
    }
    return buf.toString().trim();
  }
}

class ClinicalDocumentationEngine {
  /// Structures natural spoken/typed dictation without inventing exam findings or labs.
  static ClinicalDocumentDraft draftFromDictation({
    required ClinicalDocType type,
    required String dictation,
    Patient? patient,
    List<LedgerEntry> activeItems = const [],
    String? specialty,
  }) {
    final clean = dictation.trim();
    final meds = activeItems.where((i) => i.category == ItemCategory.medication).map((i) => '${i.label}: ${i.value}').toList();
    final allergies = activeItems.where((i) => i.category == ItemCategory.allergy).map((i) => i.value).toList();
    final vitals = activeItems.where((i) => i.category == ItemCategory.vital).map((i) => '${i.label} ${i.value}').toList();
    final problems = activeItems.where((i) => i.category == ItemCategory.problem).map((i) => i.value).toList();

    final patientBanner = patient == null
        ? 'No active patient selected (verify two identifiers before chart entry).'
        : '${patient.fullName} (MRN ${patient.mrn}, ${patient.sex}, age ${patient.ageOn(DateTime.now())})';

    final sections = <String, String>{};
    switch (type) {
      case ClinicalDocType.soap:
      case ClinicalDocType.progressNote:
      case ClinicalDocType.assessment:
        sections['Patient'] = patientBanner;
        sections['Subjective'] = clean.isEmpty ? '[Clinician dictation pending]' : clean;
        sections['Objective'] = vitals.isEmpty
            ? 'Examination findings and vitals to be added by examining clinician (not invented).'
            : 'Recorded vitals: ${vitals.join('; ')}. Physical exam findings to be confirmed by clinician.';
        sections['Assessment'] = problems.isEmpty
            ? 'Working assessment pending clinician review of subjective history and exam findings.'
            : 'Active problems on record: ${problems.join(', ')}.';
        sections['Plan & Follow-Up'] =
            'Clinician to confirm diagnostics, medication changes, safety netting, and follow-up timeframe.'
            '${meds.isNotEmpty ? '\nActive medications on record: ${meds.join('; ')}.' : ''}'
            '${allergies.isNotEmpty ? '\nAllergies: ${allergies.join(', ')}.' : ''}';
      case ClinicalDocType.referral:
        final target = specialty ?? 'Specialist';
        sections['Referral To'] = target;
        sections['Patient'] = patientBanner;
        sections['Reason for Referral & History'] = clean.isEmpty ? '[Dictate reason for referral]' : clean;
        sections['Medications & Allergies'] =
            'Medications: ${meds.isEmpty ? '[None recorded]' : meds.join('; ')}\nAllergies: ${allergies.isEmpty ? '[Not documented — verify]' : allergies.join(', ')}';
        sections['Specific Questions Requested'] = 'Please evaluate and advise on diagnostic workup and management plan.';
      case ClinicalDocType.dischargeSummary:
        sections['Patient'] = patientBanner;
        sections['Hospital / Clinic Course'] = clean.isEmpty ? '[Dictate clinical course]' : clean;
        sections['Discharge Medications'] = meds.isEmpty ? '[Verify medication reconciliation prior to discharge]' : meds.join('\n');
        sections['Allergies'] = allergies.isEmpty ? '[Verify allergy status]' : allergies.join(', ');
        sections['Pending Results & Follow-Up'] = 'Review all pending labs/imaging; ensure closed-loop follow-up appointment and patient teach-back.';
      case ClinicalDocType.consultation:
      case ClinicalDocType.medRec:
      case ClinicalDocType.followUp:
      case ClinicalDocType.handoff:
        sections['Patient'] = patientBanner;
        sections['Summary'] = clean.isEmpty ? '[Dictate clinical summary]' : clean;
        sections['Active Medications'] = meds.isEmpty ? '[None on record]' : meds.join('; ');
        sections['Allergies'] = allergies.isEmpty ? '[Not documented]' : allergies.join(', ');
        sections['Action Items & Contingency'] = 'Clinician to verify outstanding responsibilities before approval.';
    }

    return ClinicalDocumentDraft(
      type: type,
      title: specialty != null && type == ClinicalDocType.referral ? 'Referral Letter — $specialty' : type.label,
      sections: sections,
      sourceTranscript: clean,
      specialtyTarget: specialty,
    );
  }

  /// Applies natural conversational edits ("make that shorter", "add the medication list",
  /// "put the assessment into a separate section", "rewrite this as a referral to cardiology").
  static ClinicalDocumentDraft reviseConversationally({
    required ClinicalDocumentDraft current,
    required String instruction,
    Patient? patient,
    List<LedgerEntry> activeItems = const [],
  }) {
    final lower = instruction.toLowerCase();

    // Rewrite as referral to <specialty>
    final refMatch = RegExp(r'referral\s+to\s+([a-zA-Z\s]+)').firstMatch(lower);
    if (refMatch != null) {
      final spec = refMatch.group(1)!.trim();
      final capSpec = spec.isEmpty ? 'Specialist' : '${spec[0].toUpperCase()}${spec.substring(1)}';
      return draftFromDictation(
        type: ClinicalDocType.referral,
        dictation: current.sourceTranscript,
        patient: patient,
        activeItems: activeItems,
        specialty: capSpec,
      );
    }

    final updated = Map<String, String>.from(current.sections);
    if (lower.contains('shorter') || lower.contains('concise') || lower.contains('brief')) {
      for (final k in updated.keys) {
        final v = updated[k]!;
        if (v.length > 160) {
          final sentences = v.split(RegExp(r'(?<=[.!?])\s+'));
          updated[k] = sentences.take(2).join(' ');
        }
      }
    }
    if (lower.contains('medication list') || lower.contains('add meds') || lower.contains('medications')) {
      final meds = activeItems.where((i) => i.category == ItemCategory.medication).map((i) => '${i.label}: ${i.value}').toList();
      updated['Medication List'] = meds.isEmpty
          ? 'No medications currently recorded in the active patient ledger — verify with patient.'
          : meds.join('\n');
    }
    if (lower.contains('assessment') && lower.contains('separate section')) {
      updated.putIfAbsent('Assessment', () => 'Clinician working assessment to be finalized after exam review.');
    }
    if (lower.contains('discharge')) {
      return draftFromDictation(
        type: ClinicalDocType.dischargeSummary,
        dictation: current.sourceTranscript,
        patient: patient,
        activeItems: activeItems,
      );
    }

    return ClinicalDocumentDraft(
      type: current.type,
      title: current.title,
      sections: updated,
      sourceTranscript: current.sourceTranscript,
      specialtyTarget: current.specialtyTarget,
      clinicianApproved: false,
    );
  }
}
