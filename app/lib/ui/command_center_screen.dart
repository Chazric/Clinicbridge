import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/command_center.dart';
import '../core/safety_engine.dart';
import '../core/voice_briefing.dart';
import 'voice_briefing_sheet.dart';

/// Unified Clinic Hub (Small Clinics / Outpatient) & Hospital Command Center (Inpatient).
class CommandCenterScreen extends StatefulWidget {
  const CommandCenterScreen({super.key, required this.state});
  final AppState state;

  @override
  State<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends State<CommandCenterScreen> {
  final _guidelineQuery = TextEditingController();
  final _voiceEngine = VoiceBriefingEngine();
  List<EvidenceSource> _liveResults = const [];
  bool _searchingLive = false;

  @override
  void dispose() {
    _guidelineQuery.dispose();
    _voiceEngine.stop();
    _voiceEngine.dispose();
    super.dispose();
  }

  Future<void> _speakSafetyRadar(List<PredictiveSafetyWarning> warnings) async {
    final prefs = widget.state.settings.voiceBriefing;
    if (warnings.isEmpty) {
      await _voiceEngine.speakBriefing(
        text: 'No active predictive safety warnings. All tracked responsibilities are on schedule.',
        prefs: prefs,
        urgency: BriefingUrgency.routine,
      );
      return;
    }
    final hasCritical = warnings.any((w) => w.priority == SafetyPriority.critical);
    final summary = warnings
        .take(4)
        .map((w) => '${w.priority.label}: ${w.patientName ?? w.affectedWorkflow}. ${w.trigger}. ${w.outstandingAction}')
        .join(' ');
    await _voiceEngine.speakBriefing(
      text: summary,
      prefs: prefs,
      urgency: hasCritical ? BriefingUrgency.critical : BriefingUrgency.high,
    );
  }

  Future<void> _searchPubMed() async {
    final q = _guidelineQuery.text.trim();
    if (q.isEmpty) return;
    setState(() => _searchingLive = true);
    final res = await GlobalClinicalKnowledgeEngine.searchPubMedLive(q, maxResults: 4);
    if (!mounted) return;
    setState(() {
      _liveResults = res;
      _searchingLive = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final setting = widget.state.settings.careSetting;
        final warnings = widget.state.predictiveWarnings();
        final report = widget.state.safetyPerformanceReport();
        final integrations = widget.state.integrationMessages;
        final curated = GlobalClinicalKnowledgeEngine.searchCurated(
          _guidelineQuery.text,
          jurisdiction: widget.state.settings.jurisdiction,
        );

        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(setting.hubTitle),
              actions: [
                IconButton(
                  tooltip: 'Read Safety Radar Voice Briefing',
                  icon: const Icon(Icons.campaign_outlined),
                  onPressed: () => _speakSafetyRadar(warnings),
                ),
                IconButton(
                  tooltip: 'Voice Briefing Persona & Language',
                  icon: const Icon(Icons.record_voice_over_outlined),
                  onPressed: () => showVoiceBriefingSheet(
                    context,
                    state: widget.state,
                    engine: _voiceEngine,
                  ),
                ),
                TextButton.icon(
                  icon: Icon(setting == CareSetting.smallClinic ? Icons.local_hospital_outlined : Icons.medical_services_outlined),
                  label: Text(setting == CareSetting.smallClinic ? 'Switch to Hospital' : 'Switch to Clinic'),
                  onPressed: () => widget.state.updateSettings((s) {
                    s.careSetting =
                        s.careSetting == CareSetting.smallClinic ? CareSetting.hospital : CareSetting.smallClinic;
                  }),
                ),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabs: [
                  Tab(icon: Icon(Icons.radar), text: 'Safety Radar'),
                  Tab(icon: Icon(Icons.analytics_outlined), text: 'Performance'),
                  Tab(icon: Icon(Icons.sync_problem_outlined), text: 'Integrations'),
                  Tab(icon: Icon(Icons.menu_book_outlined), text: 'Guidelines'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // 1. Predictive Workflow Safety Radar
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.apartment_outlined),
                        title: Text('Active Mode: ${setting.label}'),
                        subtitle: Text(
                          setting == CareSetting.smallClinic
                              ? 'Small clinic workflow active: streamlined outpatient follow-up, callback & lead-clinician escalation.'
                              : 'Hospital workflow active: multi-ward command view, shift handover protection & charge-clinician escalation.',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (warnings.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No active predictive safety warnings. All tracked responsibilities are on schedule.'),
                        ),
                      )
                    else
                      for (final w in warnings)
                        Card(
                          color: w.priority == SafetyPriority.critical
                              ? Colors.red.shade50
                              : w.priority == SafetyPriority.high
                                  ? Colors.orange.shade50
                                  : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(w.priority.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        w.patientName == null ? w.affectedWorkflow : '${w.patientName} · ${w.affectedWorkflow}',
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text('Trigger: ${w.trigger}'),
                                Text('Responsible: ${w.responsibleClinician}'),
                                Text('Action needed: ${w.outstandingAction}'),
                                Text(
                                  'Escalation policy: ${w.escalationPolicy}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),

                // 2. Auditable Safety Performance Report
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _MetricTile('Task Completion', _pct(report.taskCompletionRate), '${report.completedTasks}/${report.totalTasks}'),
                        _MetricTile('Acknowledged', _pct(report.acknowledgmentRate), '${report.acknowledgedTasks}/${report.totalTasks}'),
                        _MetricTile('Overdue Tasks', '${report.overdueTasks}', 'Immediate review'),
                        _MetricTile('Unaccepted Handoffs', '${report.unacceptedHandoffs}', 'Awaiting receiver'),
                        _MetricTile('HL7/FHIR Confirmed', _pct(report.integrationReliabilityRate), '${report.confirmedIntegrations}/${report.totalIntegrations}'),
                        _MetricTile('Patient Ack Rate', _pct(report.patientCommAckRate), '${report.acknowledgedPatientComms}/${report.totalPatientComms}'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      setting == CareSetting.smallClinic ? 'Clinic Room / Care Team Backlog' : 'Department / Ward Backlog',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    if (report.departments.isEmpty)
                      const Text('No active encounters.')
                    else
                      for (final d in report.departments)
                        Card(
                          child: ListTile(
                            title: Text(d.location),
                            subtitle: Text(
                              '${d.activeEncounters} active · ${d.openTasks} open tasks · ${d.overdueTasks} overdue · ${d.unacceptedHandoffs} unaccepted handoffs',
                            ),
                          ),
                        ),
                    const SizedBox(height: 14),
                    Text('Data Completeness & Audit Disclosure', style: Theme.of(context).textTheme.titleSmall),
                    for (final n in report.dataCompletenessNotes)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $n', style: Theme.of(context).textTheme.bodySmall),
                      ),
                  ],
                ),

                // 3. Integration Reliability Monitor (HL7 / FHIR / Lab / Radiology)
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tracks Sent, Delivered, Acknowledged, Failed & Unconfirmed states. Unconfirmed messages are never treated as delivered.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.add),
                          label: const Text('Log Test Feed'),
                          onPressed: () => widget.state.logIntegrationMessage(
                            type: IntegrationType.lab,
                            endpoint: 'HL7-ORU-Lab-Gateway',
                            summary: 'Synthetic critical K+ 6.2 mmol/L result feed (unconfirmed ACK)',
                            state: MessageDeliveryState.unconfirmed,
                            idempotencyKey: 'synth_lab_${DateTime.now().millisecondsSinceEpoch}',
                            errorDetail: 'Gateway timeout before ACK — verify delivery before clinical closure.',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (integrations.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No HL7/FHIR integration events logged yet. Tap "Log Test Feed" to test safe retry & reconciliation.'),
                        ),
                      )
                    else
                      for (final m in integrations.reversed)
                        Card(
                          color: m.needsAttention ? Colors.red.shade50 : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.type.label} · ${m.endpoint}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(m.summary),
                                const SizedBox(height: 4),
                                Text('State: ${m.state.label} (Retries: ${m.retryCount})', style: const TextStyle(fontSize: 12)),
                                if (m.errorDetail != null)
                                  Text(m.errorDetail!, style: TextStyle(fontSize: 12, color: Colors.red.shade800)),
                                const SizedBox(height: 8),
                                if (!m.isConfirmed)
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      OutlinedButton.icon(
                                        icon: const Icon(Icons.refresh, size: 16),
                                        label: const Text('Duplicate-Safe Retry'),
                                        onPressed: () => widget.state.retryIntegrationMessage(m.id),
                                      ),
                                      FilledButton.icon(
                                        icon: const Icon(Icons.check, size: 16),
                                        label: const Text('Confirm ACK'),
                                        onPressed: () => widget.state.confirmIntegrationMessage(m.id),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),

                // 4. Global Clinical Knowledge Engine (Jurisdiction Guidelines + Live PubMed)
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Row(
                      children: [
                        const Text('Jurisdiction: ', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButton<ClinicalJurisdiction>(
                            isExpanded: true,
                            value: widget.state.settings.jurisdiction,
                            items: [
                              for (final j in ClinicalJurisdiction.values)
                                DropdownMenuItem(value: j, child: Text(j.label)),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                widget.state.updateSettings((s) => s.jurisdiction = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _guidelineQuery,
                            decoration: const InputDecoration(
                              hintText: 'Search guidelines & live PubMed (e.g., CKD, sepsis, AFib)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _searchPubMed(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _searchingLive ? null : _searchPubMed,
                          child: _searchingLive
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('PubMed'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('Verified Clinical Practice Guidelines (${curated.length})', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final g in curated) _EvidenceCard(source: g),
                    if (_liveResults.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Live PubMed Results (${_liveResults.length})', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      for (final g in _liveResults) _EvidenceCard(source: g),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _pct(double? v) => v == null ? 'N/A' : '${v.toStringAsFixed(0)}%';
}

class _MetricTile extends StatelessWidget {
  const _MetricTile(this.label, this.value, this.sub);
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 165,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(sub, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({required this.source});
  final EvidenceSource source;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(source.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              '${source.issuingOrg} · ${source.publicationDate} · ${source.version} · Review: ${source.reviewDueDate}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(source.keyFindings),
            const SizedBox(height: 4),
            Text('Limitations: ${source.limitations}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Open Primary Source'),
                onPressed: () => launchUrl(Uri.parse(source.url), mode: LaunchMode.externalApplication),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
