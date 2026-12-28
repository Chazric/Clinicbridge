import 'models.dart';
import 'workflow_intel.dart';

/// Care setting adapts terminology, escalation timers, and workflows for
/// both small outpatient clinics and multi-department hospitals.
enum CareSetting {
  smallClinic('Small Clinic / Outpatient', 'Clinic Hub'),
  hospital('Hospital / Inpatient', 'Hospital Command Center');

  const CareSetting(this.label, this.hubTitle);
  final String label;
  final String hubTitle;
}

enum SafetyPriority {
  critical('Critical', 15),
  high('High', 60),
  moderate('Moderate', 240);

  const SafetyPriority(this.label, this.defaultEscalationMinutes);
  final String label;
  final int defaultEscalationMinutes;
}

/// Explainable predictive workflow safety warning (Prompt 2A).
/// Always states trigger, workflow, responsible owner, outstanding action,
/// and institutional escalation policy — never autonomously closes tasks.
class PredictiveSafetyWarning {
  const PredictiveSafetyWarning({
    required this.id,
    required this.priority,
    required this.trigger,
    required this.affectedWorkflow,
    required this.responsibleClinician,
    required this.outstandingAction,
    required this.escalationPolicy,
    this.encounterId,
    this.patientName,
  });

  final String id;
  final SafetyPriority priority;
  final String trigger;
  final String affectedWorkflow;
  final String responsibleClinician;
  final String outstandingAction;
  final String escalationPolicy;
  final String? encounterId;
  final String? patientName;
}

/// Closed-loop responsibility record layered over ClinicalTask (Prompt 1E & 2A).
/// Acknowledgment is tracked separately from documented action and completion.
class ResponsibilityLoop {
  ResponsibilityLoop({
    required this.taskId,
    this.priority = SafetyPriority.moderate,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.documentedAction,
    this.escalationMinutes = 120,
    List<String>? auditTrail,
  }) : auditTrail = auditTrail ?? [];

  final String taskId;
  SafetyPriority priority;
  String? acknowledgedBy;
  DateTime? acknowledgedAt;
  String? documentedAction;
  int escalationMinutes;
  final List<String> auditTrail;

  bool get isAcknowledged => acknowledgedBy != null;

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        'priority': priority.name,
        'acknowledgedBy': acknowledgedBy,
        'acknowledgedAt': acknowledgedAt?.toIso8601String(),
        'documentedAction': documentedAction,
        'escalationMinutes': escalationMinutes,
        'auditTrail': auditTrail,
      };

  factory ResponsibilityLoop.fromJson(Map<String, dynamic> j) => ResponsibilityLoop(
        taskId: j['taskId'] as String,
        priority: SafetyPriority.values.firstWhere(
          (p) => p.name == j['priority'],
          orElse: () => SafetyPriority.moderate,
        ),
        acknowledgedBy: j['acknowledgedBy'] as String?,
        acknowledgedAt: j['acknowledgedAt'] == null ? null : DateTime.parse(j['acknowledgedAt'] as String),
        documentedAction: j['documentedAction'] as String?,
        escalationMinutes: (j['escalationMinutes'] as num?)?.toInt() ?? 120,
        auditTrail: ((j['auditTrail'] as List?) ?? const []).cast<String>(),
      );
}

/// Chronological, auditable Patient Safety Timeline event (Prompt 2B).
class SafetyTimelineEvent {
  const SafetyTimelineEvent({
    required this.timestamp,
    required this.category,
    required this.title,
    required this.detail,
    required this.actor,
    required this.status,
    this.isException = false,
  });

  final DateTime timestamp;
  final String category; // Test | Result | Decision | Task | Communication | Referral | Handover | Exception
  final String title;
  final String detail;
  final String actor;
  final String status;
  final bool isException;
}

class PredictiveSafetyEngine {
  /// Analyzes all active/closing encounters, tasks, handoffs, and integrations
  /// to surface explainable workflow reliability warnings.
  static List<PredictiveSafetyWarning> analyzeAll({
    required List<Encounter> encounters,
    required Patient Function(String patientId) patientOf,
    required List<LedgerEntry> Function(String encounterId) itemsOf,
    required List<ClinicalTask> tasks,
    required List<Handoff> handoffs,
    required Map<String, ResponsibilityLoop> loops,
    required Clinician? Function(String id) clinicianOf,
    required CareSetting setting,
    int failedIntegrationsCount = 0,
    int unconfirmedIntegrationsCount = 0,
    int openMedDiscrepanciesCount = 0,
    DateTime? now,
  }) {
    final when = now ?? DateTime.now();
    final warnings = <PredictiveSafetyWarning>[];
    final clinicTerm = setting == CareSetting.smallClinic ? 'Clinic Lead / On-Call Physician' : 'Charge Clinician / Department Lead';

    for (final enc in encounters) {
      final p = patientOf(enc.patientId);
      final items = itemsOf(enc.id);
      final encTasks = tasks.where((t) => t.encounterId == enc.id).toList();

      // 1. Discharged / closed encounter with unresolved results or tasks
      if (enc.status == EncounterStatus.closed) {
        final openAfterDischarge = encTasks.where((t) => t.isOpen).toList();
        for (final t in openAfterDischarge) {
          final owner = clinicianOf(t.ownerId)?.name ?? t.ownerId;
          warnings.add(PredictiveSafetyWarning(
            id: 'discharge_open_${t.id}',
            priority: SafetyPriority.critical,
            trigger: 'Patient discharged/encounter closed with unresolved "${t.title}".',
            affectedWorkflow: 'Discharge Follow-Up & Result Closure',
            responsibleClinician: owner,
            outstandingAction: 'Review result/follow-up, document clinical action, and confirm patient callback before closing.',
            escalationPolicy: 'Escalate to $clinicTerm within 60 min if unacknowledged.',
            encounterId: enc.id,
            patientName: p.fullName,
          ));
        }
        continue;
      }

      // 2. Unacknowledged critical tasks / pending investigations & overdue follow-ups
      for (final t in encTasks.where((t) => t.isOpen)) {
        final loop = loops[t.id];
        final owner = clinicianOf(t.ownerId)?.name ?? t.ownerId;
        final isCritical = loop?.priority == SafetyPriority.critical || t.kind == TaskKind.pendingInvestigation;
        final overdue = t.due != null && t.due!.isBefore(when);

        if (isCritical && (loop == null || !loop.isAcknowledged)) {
          warnings.add(PredictiveSafetyWarning(
            id: 'unack_${t.id}',
            priority: SafetyPriority.critical,
            trigger: 'Critical task / pending result "${t.title}" awaiting clinician acknowledgment.',
            affectedWorkflow: 'Closed-Loop Result & Task Tracking',
            responsibleClinician: owner,
            outstandingAction: 'Acknowledge receipt, document clinical decision, and keep open until fully resolved.',
            escalationPolicy: 'Auto-escalate to $clinicTerm after ${loop?.escalationMinutes ?? 30} min without acknowledgment.',
            encounterId: enc.id,
            patientName: p.fullName,
          ));
        } else if (overdue) {
          warnings.add(PredictiveSafetyWarning(
            id: 'overdue_${t.id}',
            priority: SafetyPriority.high,
            trigger: 'Follow-up task "${t.title}" is overdue (due ${t.due!.toLocal().toString().substring(0, 16)}).',
            affectedWorkflow: 'Follow-Up & Continuity of Care',
            responsibleClinician: owner,
            outstandingAction: 'Complete follow-up, contact patient if needed, and document outcome.',
            escalationPolicy: 'Notify $clinicTerm if > 24 h past due.',
            encounterId: enc.id,
            patientName: p.fullName,
          ));
        }
      }

      // 3. Unaccepted staff handoffs (Prompt 2C)
      for (final h in handoffs.where((h) => h.encounterId == enc.id && h.status == HandoffStatus.senderApproved)) {
        final sender = clinicianOf(h.fromId)?.name ?? h.fromId;
        final receiver = clinicianOf(h.toId)?.name ?? h.toId;
        final minsWaiting = when.difference(h.created).inMinutes;
        warnings.add(PredictiveSafetyWarning(
          id: 'handoff_wait_${h.id}',
          priority: minsWaiting >= 30 ? SafetyPriority.critical : SafetyPriority.high,
          trigger: '${h.format.label} handover from $sender to $receiver unaccepted ($minsWaiting min waiting).',
          affectedWorkflow: 'Staff Handover Protection',
          responsibleClinician: '$receiver (from $sender)',
          outstandingAction: 'Receiving clinician must review and explicitly accept responsibility — never silently transferred.',
          escalationPolicy: 'Escalate to $clinicTerm if unaccepted > 30 min before shift end.',
          encounterId: enc.id,
          patientName: p.fullName,
        ));
      }

      // 4. Critical deterministic record alerts (identity/allergy/drug conflicts)
      final alerts = WorkflowIntelligence.analyze(
        patient: p,
        encounter: enc,
        items: items,
        tasks: encTasks,
        allPatients: [p],
        now: when,
      );
      for (final a in alerts.where((a) => a.severity == AlertSeverity.critical)) {
        warnings.add(PredictiveSafetyWarning(
          id: 'alert_${enc.id}_${a.code}',
          priority: SafetyPriority.critical,
          trigger: a.message,
          affectedWorkflow: 'Clinical Safety Verification (${enc.location})',
          responsibleClinician: 'Assigned Clinician (${enc.location})',
          outstandingAction: 'Verify and resolve in the Patient Record before prescribing or discharge.',
          escalationPolicy: 'Hard stop before discharge/order sign-off per institutional safety policy.',
          encounterId: enc.id,
          patientName: p.fullName,
        ));
      }
    }

    if (failedIntegrationsCount > 0 || unconfirmedIntegrationsCount > 0) {
      warnings.add(PredictiveSafetyWarning(
        id: 'integration_reliability',
        priority: failedIntegrationsCount > 0 ? SafetyPriority.critical : SafetyPriority.high,
        trigger: '$failedIntegrationsCount failed and $unconfirmedIntegrationsCount unconfirmed HL7/FHIR/Lab transmissions.',
        affectedWorkflow: 'Integration Reliability Monitor',
        responsibleClinician: 'Clinic/Hospital IT & Safety Officer',
        outstandingAction: 'Reconcile and retry transmissions safely without duplicating clinical orders or results.',
        escalationPolicy: 'Immediate alert to $clinicTerm; never treat unconfirmed messages as delivered.',
      ));
    }

    if (openMedDiscrepanciesCount > 0) {
      warnings.add(PredictiveSafetyWarning(
        id: 'med_rec_discrepancies',
        priority: SafetyPriority.high,
        trigger: '$openMedDiscrepanciesCount unresolved medication reconciliation discrepanc${openMedDiscrepanciesCount == 1 ? 'y' : 'ies'}.',
        affectedWorkflow: 'Advanced Medication Reconciliation',
        responsibleClinician: 'Prescribing Clinician / Pharmacist',
        outstandingAction: 'Compare patient history, pharmacy, and clinic/hospital lists and record resolution.',
        escalationPolicy: 'Resolve before discharge instructions or new prescriptions are finalized.',
      ));
    }

    warnings.sort((a, b) => a.priority.index.compareTo(b.priority.index));
    return warnings;
  }

  /// Builds the chronological, auditable Patient Safety Timeline (Prompt 2B).
  static List<SafetyTimelineEvent> buildPatientTimeline({
    required List<LedgerEntry> ledgerHistory,
    required List<ClinicalTask> tasks,
    required Map<String, ResponsibilityLoop> loops,
    required List<Handoff> handoffs,
    required Clinician? Function(String id) clinicianOf,
  }) {
    final events = <SafetyTimelineEvent>[];

    for (final entry in ledgerHistory) {
      final actor = clinicianOf(entry.authorId)?.name ?? entry.authorId;
      final cat = switch (entry.category) {
        ItemCategory.investigation => 'Test / Result',
        ItemCategory.problem => 'Clinical Decision',
        ItemCategory.medication => 'Medication',
        ItemCategory.allergy => 'Safety / Allergy',
        _ => entry.category.label,
      };
      final correctionNote = entry.version > 1 ? ' (v${entry.version} correction: ${entry.changeReason ?? 'updated'})' : '';
      events.add(SafetyTimelineEvent(
        timestamp: entry.timestamp,
        category: cat,
        title: '${entry.label}$correctionNote',
        detail: '${entry.value} · ${entry.provenance.label}',
        actor: actor,
        status: entry.verification.label,
        isException: entry.verification == Verification.disputed || entry.pendingReview,
      ));
    }

    for (final t in tasks) {
      final owner = clinicianOf(t.ownerId)?.name ?? t.ownerId;
      final loop = loops[t.id];
      events.add(SafetyTimelineEvent(
        timestamp: t.created,
        category: t.kind == TaskKind.pendingInvestigation ? 'Test Ordered' : 'Follow-Up Assigned',
        title: t.title,
        detail: 'Owner: $owner${t.due != null ? ' · Due ${t.due!.toLocal().toString().substring(0, 16)}' : ''}',
        actor: owner,
        status: t.status.name.toUpperCase(),
        isException: t.isOpen && t.due != null && t.due!.isBefore(DateTime.now()),
      ));
      if (loop?.acknowledgedAt != null) {
        events.add(SafetyTimelineEvent(
          timestamp: loop!.acknowledgedAt!,
          category: 'Acknowledgment',
          title: 'Acknowledged: ${t.title}',
          detail: loop.documentedAction ?? 'Clinician acknowledged responsibility (not yet closed).',
          actor: clinicianOf(loop.acknowledgedBy!)?.name ?? loop.acknowledgedBy!,
          status: 'ACKNOWLEDGED',
        ));
      }
      if (t.completedAt != null) {
        events.add(SafetyTimelineEvent(
          timestamp: t.completedAt!,
          category: 'Task Resolved',
          title: 'Completed: ${t.title}',
          detail: loop?.documentedAction ?? 'Closed by clinician.',
          actor: clinicianOf(t.completedBy ?? t.ownerId)?.name ?? (t.completedBy ?? t.ownerId),
          status: 'RESOLVED',
        ));
      }
    }

    for (final h in handoffs) {
      final from = clinicianOf(h.fromId)?.name ?? h.fromId;
      final to = clinicianOf(h.toId)?.name ?? h.toId;
      events.add(SafetyTimelineEvent(
        timestamp: h.created,
        category: 'Handover',
        title: '${h.format.label} Handover: $from → $to',
        detail: h.status.label,
        actor: from,
        status: h.status.name.toUpperCase(),
        isException: h.status == HandoffStatus.senderApproved || h.status == HandoffStatus.rejected,
      ));
    }

    events.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return events;
  }
}
