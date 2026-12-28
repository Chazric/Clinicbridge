import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'safety_engine.dart';

// ---------------------------------------------------------------------------
// 1. Integration Reliability Monitor (Prompt 2D)
// ---------------------------------------------------------------------------

enum IntegrationType {
  hl7v2('HL7 v2'),
  fhirR4('FHIR R4'),
  lab('Laboratory'),
  radiology('Radiology'),
  identityMatching('Patient Identity Match');

  const IntegrationType(this.label);
  final String label;
}

/// Strictly distinguishes sent, delivered, acknowledged, failed, and unconfirmed.
/// Never represents an unconfirmed message as successfully delivered.
enum MessageDeliveryState {
  sent('Sent (in transit)'),
  delivered('Delivered (awaiting ACK)'),
  acknowledged('Acknowledged (confirmed)'),
  failed('Failed — retry/reconcile required'),
  unconfirmed('Unconfirmed — DO NOT treat as delivered');

  const MessageDeliveryState(this.label);
  final String label;
}

class IntegrationMessage {
  IntegrationMessage({
    required this.id,
    required this.idempotencyKey,
    required this.type,
    required this.endpoint,
    required this.summary,
    required this.state,
    required this.timestamp,
    this.retryCount = 0,
    this.duplicateGuardApplied = true,
    this.errorDetail,
  });

  final String id;
  final String idempotencyKey;
  final IntegrationType type;
  final String endpoint;
  final String summary;
  MessageDeliveryState state;
  DateTime timestamp;
  int retryCount;
  final bool duplicateGuardApplied;
  String? errorDetail;

  bool get isConfirmed => state == MessageDeliveryState.acknowledged;
  bool get needsAttention => state == MessageDeliveryState.failed || state == MessageDeliveryState.unconfirmed;

  Map<String, dynamic> toJson() => {
        'id': id,
        'idempotencyKey': idempotencyKey,
        'type': type.name,
        'endpoint': endpoint,
        'summary': summary,
        'state': state.name,
        'timestamp': timestamp.toIso8601String(),
        'retryCount': retryCount,
        'duplicateGuardApplied': duplicateGuardApplied,
        'errorDetail': errorDetail,
      };

  factory IntegrationMessage.fromJson(Map<String, dynamic> j) => IntegrationMessage(
        id: j['id'] as String,
        idempotencyKey: j['idempotencyKey'] as String? ?? j['id'] as String,
        type: IntegrationType.values.firstWhere((t) => t.name == j['type'], orElse: () => IntegrationType.fhirR4),
        endpoint: j['endpoint'] as String,
        summary: j['summary'] as String,
        state: MessageDeliveryState.values.firstWhere(
          (s) => s.name == j['state'],
          orElse: () => MessageDeliveryState.unconfirmed,
        ),
        timestamp: DateTime.parse(j['timestamp'] as String),
        retryCount: (j['retryCount'] as num?)?.toInt() ?? 0,
        duplicateGuardApplied: j['duplicateGuardApplied'] != false,
        errorDetail: j['errorDetail'] as String?,
      );
}

// ---------------------------------------------------------------------------
// 2. Hospital & Small Clinic Workflow Intelligence + Safety Reporting (2H, 2I)
// ---------------------------------------------------------------------------

class DepartmentBacklog {
  const DepartmentBacklog({
    required this.location,
    required this.activeEncounters,
    required this.openTasks,
    required this.overdueTasks,
    required this.unacceptedHandoffs,
  });

  final String location;
  final int activeEncounters;
  final int openTasks;
  final int overdueTasks;
  final int unacceptedHandoffs;
}

class SafetyPerformanceReport {
  const SafetyPerformanceReport({
    required this.generatedAt,
    required this.setting,
    required this.totalTasks,
    required this.acknowledgedTasks,
    required this.completedTasks,
    required this.overdueTasks,
    required this.unacceptedHandoffs,
    required this.totalIntegrations,
    required this.confirmedIntegrations,
    required this.failedOrUnconfirmedIntegrations,
    required this.totalPatientComms,
    required this.acknowledgedPatientComms,
    required this.departments,
    required this.dataCompletenessNotes,
  });

  final DateTime generatedAt;
  final CareSetting setting;
  final int totalTasks;
  final int acknowledgedTasks;
  final int completedTasks;
  final int overdueTasks;
  final int unacceptedHandoffs;
  final int totalIntegrations;
  final int confirmedIntegrations;
  final int failedOrUnconfirmedIntegrations;
  final int totalPatientComms;
  final int acknowledgedPatientComms;
  final List<DepartmentBacklog> departments;
  final List<String> dataCompletenessNotes;

  /// Returns null instead of misleading 0% / 100% when denominator is 0.
  double? get taskCompletionRate => totalTasks == 0 ? null : (completedTasks / totalTasks) * 100.0;
  double? get acknowledgmentRate => totalTasks == 0 ? null : (acknowledgedTasks / totalTasks) * 100.0;
  double? get integrationReliabilityRate =>
      totalIntegrations == 0 ? null : (confirmedIntegrations / totalIntegrations) * 100.0;
  double? get patientCommAckRate =>
      totalPatientComms == 0 ? null : (acknowledgedPatientComms / totalPatientComms) * 100.0;

  static SafetyPerformanceReport compute({
    required CareSetting setting,
    required List<Encounter> encounters,
    required List<ClinicalTask> tasks,
    required Map<String, ResponsibilityLoop> loops,
    required List<Handoff> handoffs,
    required List<IntegrationMessage> integrations,
    required int totalPatientComms,
    required int acknowledgedPatientComms,
    DateTime? now,
  }) {
    final when = now ?? DateTime.now();
    final acked = tasks.where((t) => loops[t.id]?.isAcknowledged == true || t.status == TaskStatus.done).length;
    final done = tasks.where((t) => t.status == TaskStatus.done).length;
    final overdue = tasks.where((t) => t.isOpen && t.due != null && t.due!.isBefore(when)).length;
    final unaccepted = handoffs.where((h) => h.status == HandoffStatus.senderApproved).length;
    final confirmedInt = integrations.where((m) => m.isConfirmed).length;
    final attentionInt = integrations.where((m) => m.needsAttention).length;

    final locMap = <String, List<Encounter>>{};
    for (final e in encounters.where((e) => e.status != EncounterStatus.closed)) {
      locMap.putIfAbsent(e.location.isEmpty ? 'General Clinic' : e.location, () => []).add(e);
    }
    final depts = locMap.entries.map((entry) {
      final encIds = entry.value.map((e) => e.id).toSet();
      final locTasks = tasks.where((t) => encIds.contains(t.encounterId) && t.isOpen).toList();
      final locOverdue = locTasks.where((t) => t.due != null && t.due!.isBefore(when)).length;
      final locHandoffs = handoffs
          .where((h) => encIds.contains(h.encounterId) && h.status == HandoffStatus.senderApproved)
          .length;
      return DepartmentBacklog(
        location: entry.key,
        activeEncounters: entry.value.length,
        openTasks: locTasks.length,
        overdueTasks: locOverdue,
        unacceptedHandoffs: locHandoffs,
      );
    }).toList()
      ..sort((a, b) => b.overdueTasks.compareTo(a.overdueTasks));

    final notes = <String>[];
    if (tasks.isEmpty) notes.add('No clinical tasks recorded yet — completion & acknowledgment rates are marked N/A.');
    if (integrations.isEmpty) notes.add('No external HL7/FHIR messages logged yet — integration reliability is N/A.');
    if (totalPatientComms == 0) notes.add('No patient communications logged yet — patient acknowledgment rate is N/A.');
    if (notes.isEmpty) notes.add('All metrics computed directly from local encrypted ledger and audit records.');

    return SafetyPerformanceReport(
      generatedAt: when,
      setting: setting,
      totalTasks: tasks.length,
      acknowledgedTasks: acked,
      completedTasks: done,
      overdueTasks: overdue,
      unacceptedHandoffs: unaccepted,
      totalIntegrations: integrations.length,
      confirmedIntegrations: confirmedInt,
      failedOrUnconfirmedIntegrations: attentionInt,
      totalPatientComms: totalPatientComms,
      acknowledgedPatientComms: acknowledgedPatientComms,
      departments: depts,
      dataCompletenessNotes: notes,
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Global Clinical Knowledge Engine + Live PubMed/OpenFDA Lookup (1C, 2J)
// ---------------------------------------------------------------------------

enum ClinicalJurisdiction {
  global('WHO / International'),
  us('United States (AHA/ACC/IDSA/CDC/KDIGO)'),
  uk('United Kingdom (NICE / RCP)'),
  eu('European Union (ESC / ESH)'),
  canada('Canada (CCS / CTFPHC)');

  const ClinicalJurisdiction(this.label);
  final String label;
}

class EvidenceSource {
  const EvidenceSource({
    required this.id,
    required this.title,
    required this.issuingOrg,
    required this.publicationDate,
    required this.reviewDueDate,
    required this.version,
    required this.studyType,
    required this.jurisdiction,
    required this.keyFindings,
    required this.limitations,
    required this.uncertainty,
    required this.url,
    required this.keywords,
    this.isLiveResult = false,
  });

  final String id;
  final String title;
  final String issuingOrg;
  final String publicationDate;
  final String reviewDueDate;
  final String version;
  final String studyType; // Clinical Practice Guideline | Meta-Analysis | RCT | PubMed Record | FDA Label
  final ClinicalJurisdiction jurisdiction;
  final String keyFindings;
  final String limitations;
  final String uncertainty;
  final String url;
  final List<String> keywords;
  final bool isLiveResult;
}

class GlobalClinicalKnowledgeEngine {
  /// Curated, verified clinical practice guidelines (never invented).
  static const List<EvidenceSource> curatedGuidelines = [
    EvidenceSource(
      id: 'kdigo-ckd-2024',
      title: 'KDIGO 2024 Clinical Practice Guideline for the Evaluation and Management of Chronic Kidney Disease',
      issuingOrg: 'Kidney Disease: Improving Global Outcomes (KDIGO)',
      publicationDate: '2024-04',
      reviewDueDate: '2027-04',
      version: 'v2024.1',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.global,
      keyFindings:
          'Recommends CKD-EPI 2021 race-free eGFR + urine ACR staging, SGLT2i for diabetic & proteinuric CKD (eGFR >= 20), RASi titration with K+/SCr check in 1–2 weeks, and strict NSAID avoidance.',
      limitations: 'Creatinine-based eGFR is less accurate in acute kidney injury, amputees, or extreme muscle mass; cystatin C adds precision.',
      uncertainty: 'Optimal BP target (<120 vs <130 mmHg) requires individualizing for frailty and orthostatic hypotension.',
      url: 'https://kdigo.org/guidelines/ckd-evaluation-and-management/',
      keywords: ['ckd', 'kidney', 'renal', 'egfr', 'creatinine', 'metformin', 'diabetic', 'ace', 'arb', 'sglt2', 'nsaid'],
    ),
    EvidenceSource(
      id: 'ssc-sepsis-2021',
      title: 'Surviving Sepsis Campaign: International Guidelines for Management of Sepsis and Septic Shock',
      issuingOrg: 'SCCM / ESICM',
      publicationDate: '2021-10',
      reviewDueDate: '2026-10',
      version: 'v2021',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.global,
      keyFindings:
          'Recommends against qSOFA as a standalone screening tool; prompt antimicrobials (within 1h if septic shock, within 3h if possible sepsis without shock), balanced crystalloids, and lactate-guided resuscitation.',
      limitations: 'Fluid volume recommendations (30 mL/kg) require clinical adjustment in heart failure or ESRD.',
      uncertainty: 'Optimal timing of vasopressor initiation vs fluid bolus remains an active trial area.',
      url: 'https://www.sccm.org/SurvivingSepsisCampaign/Guidelines/Adult-Patients',
      keywords: ['sepsis', 'shock', 'qsofa', 'news2', 'lactate', 'infection', 'antibiotic', 'fever', 'hypotension'],
    ),
    EvidenceSource(
      id: 'acc-aha-afib-2023',
      title: '2023 ACC/AHA/ACCP/HRS Guideline for the Diagnosis and Management of Atrial Fibrillation',
      issuingOrg: 'ACC / AHA / ACCP / HRS',
      publicationDate: '2023-11',
      reviewDueDate: '2028-11',
      version: 'v2023',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.us,
      keyFindings:
          'Stages AFib from at-risk to permanent; prefers DOACs over warfarin in non-valvular AFib when CHA2DS2-VASc warrants anticoagulation; emphasizes renal dose adjustment and modifiable bleeding risk reduction.',
      limitations: 'DOAC dosing depends on Cockcroft-Gault CrCl, age, and weight rather than eGFR alone.',
      uncertainty: 'Net benefit of anticoagulation for short subclinical device-detected AFib episodes (<24h) is still evolving.',
      url: 'https://www.ahajournals.org/doi/10.1161/CIR.0000000000001193',
      keywords: ['afib', 'atrial fibrillation', 'anticoagulant', 'warfarin', 'apixaban', 'rivaroxaban', 'cha2ds2', 'stroke'],
    ),
    EvidenceSource(
      id: 'ats-idsa-cap-2019',
      title: 'Diagnosis and Treatment of Adults with Community-Acquired Pneumonia (CAP)',
      issuingOrg: 'ATS / IDSA',
      publicationDate: '2019-10',
      reviewDueDate: '2026-12',
      version: 'v2019',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.us,
      keyFindings:
          'Uses PSI/CURB-65 alongside clinical judgment for site-of-care; outpatient amoxicillin/doxycycline/macrolide (based on local resistance) and inpatient beta-lactam + macrolide or respiratory fluoroquinolone.',
      limitations: 'Local antibiograms and MRSA/Pseudomonas risk factors must be factored into empiric selection.',
      uncertainty: 'Role of adjunctive corticosteroids in severe non-shock CAP continues to be updated by recent RCTs.',
      url: 'https://www.idsociety.org/practice-guideline/community-acquired-pneumonia-cap-in-adults/',
      keywords: ['pneumonia', 'cap', 'curb65', 'cough', 'chest', 'respiratory', 'influenza', 'flu', 'antibiotic'],
    ),
    EvidenceSource(
      id: 'nice-ng136-htn',
      title: 'Hypertension in Adults: Diagnosis and Management (NG136)',
      issuingOrg: 'NICE (UK)',
      publicationDate: '2023-11',
      reviewDueDate: '2027-11',
      version: 'NG136-2023',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.uk,
      keyFindings:
          'Recommends ABPM/HBPM confirmation of hypertension; step-wise ACEi/ARB, CCB, and thiazide-like diuretic therapy tailored by age, diabetes, and renal status.',
      limitations: 'UK clinic BP thresholds (140/90) differ slightly from US ACC/AHA thresholds (130/80).',
      uncertainty: 'Intensive BP targets in frail patients >80 years carry increased fall and AKI risks.',
      url: 'https://www.nice.org.uk/guidance/ng136',
      keywords: ['hypertension', 'blood pressure', 'htn', 'bp', 'lisinopril', 'amlodipine', 'losartan', 'nice'],
    ),
    EvidenceSource(
      id: 'ags-beers-2023',
      title: 'American Geriatrics Society 2023 Updated AGS Beers Criteria for Potentially Inappropriate Medication Use in Older Adults',
      issuingOrg: 'American Geriatrics Society (AGS)',
      publicationDate: '2023-05',
      reviewDueDate: '2026-05',
      version: 'v2023',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.us,
      keyFindings:
          'Highlights medications to avoid or adjust in adults >= 65 (strong anticholinergics, benzodiazepines, long-acting sulfonylureas, NSAIDs, and renal-threshold drugs).',
      limitations: 'Explicit criteria support — never replace — individualized deprescribing and patient goals of care.',
      uncertainty: 'Deprescribing pace for chronic benzodiazepines requires tailored tapering to avoid withdrawal.',
      url: 'https://agsjournals.onlinelibrary.wiley.com/doi/10.1111/jgs.18372',
      keywords: ['geriatric', 'elderly', 'beers', 'fall', 'delirium', 'benzodiazepine', 'anticholinergic', 'polypharmacy', 'medication'],
    ),
    EvidenceSource(
      id: 'cdc-flu-2025',
      title: 'Influenza Antiviral Medications: Summary for Clinicians',
      issuingOrg: 'Centers for Disease Control and Prevention (CDC)',
      publicationDate: '2025-10',
      reviewDueDate: '2026-10',
      version: 'v2025-26',
      studyType: 'Clinical Practice Guideline',
      jurisdiction: ClinicalJurisdiction.us,
      keyFindings:
          'Start empiric antiviral therapy (e.g., oseltamivir — renally adjusted if CrCl < 60) as early as possible for hospitalized, severe, or high-risk patients with suspected/confirmed influenza without waiting for confirmatory test results.',
      limitations: 'Greatest symptom-duration reduction occurs when started within 48 hours of illness onset.',
      uncertainty: 'Resistance patterns vary by circulating seasonal influenza A/B strain.',
      url: 'https://www.cdc.gov/flu/hcp/antivirals/summary-clinicians.html',
      keywords: ['influenza', 'flu', 'oseltamivir', 'tamiflu', 'droplet', 'hydration', 'fever', 'cough'],
    ),
  ];

  /// Searches curated guidelines filtered by query and optional jurisdiction.
  static List<EvidenceSource> searchCurated(String query, {ClinicalJurisdiction? jurisdiction}) {
    final q = query.toLowerCase().trim();
    final tokens = q.split(RegExp(r'[^a-z0-9]+')).where((t) => t.length >= 2).toList();
    final scored = <(int, EvidenceSource)>[];

    for (final g in curatedGuidelines) {
      if (jurisdiction != null &&
          jurisdiction != ClinicalJurisdiction.global &&
          g.jurisdiction != jurisdiction &&
          g.jurisdiction != ClinicalJurisdiction.global) {
        continue;
      }
      if (tokens.isEmpty) {
        scored.add((1, g));
        continue;
      }
      var score = 0;
      final hay = '${g.title} ${g.issuingOrg} ${g.keyFindings} ${g.keywords.join(' ')}'.toLowerCase();
      for (final t in tokens) {
        if (g.keywords.contains(t)) {
          score += 3;
        } else if (hay.contains(t)) {
          score += 1;
        }
      }
      if (score > 0) scored.add((score, g));
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.map((e) => e.$2).toList();
  }

  /// Live PubMed NCBI E-utilities lookup (zero hallucinated papers; returns real PMIDs & URLs).
  /// Gracefully returns empty list if offline or timed out.
  static Future<List<EvidenceSource>> searchPubMedLive(String query, {int maxResults = 3}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final searchUri = Uri.https('eutils.ncbi.nlm.nih.gov', '/entrez/eutils/esearch.fcgi', {
        'db': 'pubmed',
        'term': q,
        'retmode': 'json',
        'retmax': '$maxResults',
        'sort': 'relevance',
      });
      final req = await client.getUrl(searchUri);
      final resp = await req.close().timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return const [];
      final searchJson = jsonDecode(await resp.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final ids = ((searchJson['esearchresult'] as Map?)?['idlist'] as List? ?? const []).cast<String>();
      if (ids.isEmpty) return const [];

      final sumUri = Uri.https('eutils.ncbi.nlm.nih.gov', '/entrez/eutils/esummary.fcgi', {
        'db': 'pubmed',
        'id': ids.join(','),
        'retmode': 'json',
      });
      final sReq = await client.getUrl(sumUri);
      final sResp = await sReq.close().timeout(const Duration(seconds: 6));
      if (sResp.statusCode != 200) return const [];
      final sumJson = jsonDecode(await sResp.transform(utf8.decoder).join()) as Map<String, dynamic>;
      final resultMap = (sumJson['result'] as Map?) ?? const {};

      final out = <EvidenceSource>[];
      for (final pmid in ids) {
        final item = resultMap[pmid];
        if (item is! Map) continue;
        final title = (item['title'] as String? ?? 'PubMed Record $pmid').trim();
        final journal = (item['fulljournalname'] as String? ?? item['source'] as String? ?? 'PubMed').trim();
        final pubdate = (item['pubdate'] as String? ?? 'Unknown date').trim();
        final authors = ((item['authors'] as List?) ?? const [])
            .take(3)
            .map((a) => (a as Map)['name'] as String? ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ');
        final pubTypes = ((item['pubtype'] as List?) ?? const []).cast<String>().join(', ');
        out.add(EvidenceSource(
          id: 'pmid-$pmid',
          title: title,
          issuingOrg: authors.isEmpty ? journal : '$authors · $journal',
          publicationDate: pubdate,
          reviewDueDate: 'Live PubMed index',
          version: 'PMID $pmid',
          studyType: pubTypes.isEmpty ? 'Peer-Reviewed Publication' : pubTypes,
          jurisdiction: ClinicalJurisdiction.global,
          keyFindings: 'Retrieved live from PubMed (PMID $pmid). Open the direct PubMed link to review full abstract and methods before applying clinically.',
          limitations: 'Metadata summary only — verify study population, bias risk, and full text on PubMed.',
          uncertainty: 'Individual study findings should be weighed against systematic reviews and local guidelines.',
          url: 'https://pubmed.ncbi.nlm.nih.gov/$pmid/',
          keywords: const [],
          isLiveResult: true,
        ));
      }
      return out;
    } catch (_) {
      return const [];
    } finally {
      client.close(force: true);
    }
  }
}
