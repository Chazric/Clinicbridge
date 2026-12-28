import 'package:flutter/material.dart';

import '../core/advanced_clinical.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/platform_services.dart';

/// Per-patient Safety Suite: Patient Safety Timeline, Advanced Medication
/// Reconciliation (multi-source), and Multilingual Patient Instructions + Teach-Back.
class PatientSafetyToolsScreen extends StatefulWidget {
  const PatientSafetyToolsScreen({
    super.key,
    required this.state,
    required this.encounterId,
    required this.patient,
    this.initialTab = 0,
  });

  final AppState state;
  final String encounterId;
  final Patient patient;
  final int initialTab;

  @override
  State<PatientSafetyToolsScreen> createState() => _PatientSafetyToolsScreenState();
}

class _PatientSafetyToolsScreenState extends State<PatientSafetyToolsScreen> {
  final _drugCtrl = TextEditingController();
  final _doseCtrl = TextEditingController();
  final _egfrCtrl = TextEditingController();
  MedSource _source = MedSource.pharmacy;

  CommType _commType = CommType.discharge;
  final _commTextCtrl = TextEditingController(
    text: 'Take prescribed medications as directed. Return immediately for worsening shortness of breath, chest pain, high fever, or confusion.',
  );
  final _translator = OnDeviceTranslation();
  bool _translating = false;

  @override
  void dispose() {
    _drugCtrl.dispose();
    _doseCtrl.dispose();
    _egfrCtrl.dispose();
    _commTextCtrl.dispose();
    super.dispose();
  }

  Future<void> _addMedSource() async {
    if (_drugCtrl.text.trim().isEmpty) return;
    await widget.state.addMedicationSource(
      encounterId: widget.encounterId,
      source: _source,
      drugName: _drugCtrl.text,
      doseAndSchedule: _doseCtrl.text.isEmpty ? 'Dose unspecified' : _doseCtrl.text,
    );
    _drugCtrl.clear();
    _doseCtrl.clear();
  }

  Future<void> _runReconcile() async {
    final egfr = double.tryParse(_egfrCtrl.text.trim());
    await widget.state.runMedicationReconciliation(
      widget.encounterId,
      egfr: egfr,
      ageYears: widget.patient.ageOn(DateTime.now()),
    );
  }

  Future<void> _createPatientComm() async {
    final english = _commTextCtrl.text.trim();
    if (english.isEmpty) return;
    final lang = widget.patient.preferredLanguage.isEmpty ? 'en' : widget.patient.preferredLanguage;
    var translated = english;
    if (lang != 'en' && OnDeviceTranslation.supports(lang)) {
      setState(() => _translating = true);
      try {
        translated = await _translator.translate(english, from: 'en', to: lang);
      } catch (_) {
        translated = '[On-device translation pending model download for $lang]\n$english';
      } finally {
        if (mounted) setState(() => _translating = false);
      }
    }
    await widget.state.recordPatientCommunication(
      encounterId: widget.encounterId,
      type: _commType,
      languageCode: lang,
      englishText: english,
      translatedText: translated,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final timeline = widget.state.patientSafetyTimeline(widget.encounterId);
        final medSources = widget.state.medSources.where((m) => m.encounterId == widget.encounterId).toList();
        final discrepancies = widget.state.medDiscrepancies.where((d) => d.encounterId == widget.encounterId).toList();
        final comms = widget.state.patientComms.where((c) => c.encounterId == widget.encounterId).toList();

        return DefaultTabController(
          length: 3,
          initialIndex: widget.initialTab,
          child: Scaffold(
            appBar: AppBar(
              title: Text('${widget.patient.fullName} · Safety Suite'),
              bottom: const TabBar(
                tabs: [
                  Tab(icon: Icon(Icons.timeline), text: 'Safety Timeline'),
                  Tab(icon: Icon(Icons.medication_outlined), text: 'Med Rec'),
                  Tab(icon: Icon(Icons.translate), text: 'Patient Comms'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // 1. Patient Safety Timeline
                ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: timeline.length,
                  itemBuilder: (_, idx) {
                    final e = timeline[idx];
                    return Card(
                      color: e.isException ? Colors.orange.shade50 : null,
                      child: ListTile(
                        leading: Icon(
                          e.isException ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                          color: e.isException ? Colors.deepOrange : Colors.teal,
                        ),
                        title: Text('[${e.category}] ${e.title}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${e.detail}\nActor: ${e.actor} · Status: ${e.status} · ${e.timestamp.toLocal().toString().substring(0, 16)}',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),

                // 2. Advanced Multi-Source Medication Reconciliation
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text('Add Source Medication Record', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<MedSource>(
                      initialValue: _source,
                      decoration: const InputDecoration(labelText: 'Source', border: OutlineInputBorder(), isDense: true),
                      items: [
                        for (final s in MedSource.values) DropdownMenuItem(value: s, child: Text(s.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _source = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _drugCtrl,
                            decoration: const InputDecoration(labelText: 'Medication', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _doseCtrl,
                            decoration: const InputDecoration(labelText: 'Dose & Schedule', border: OutlineInputBorder(), isDense: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _egfrCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Optional eGFR (mL/min)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(onPressed: _addMedSource, child: const Text('Add Source')),
                        const SizedBox(width: 6),
                        FilledButton(onPressed: _runReconcile, child: const Text('Reconcile')),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Discrepancies & Safety Findings (${discrepancies.length})', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    if (discrepancies.isEmpty)
                      const Text('Tap "Reconcile" to compare patient history, clinic/hospital meds, pharmacy, and discharge lists.')
                    else
                      for (final d in discrepancies)
                        Card(
                          color: d.isResolved
                              ? Colors.green.shade50
                              : d.severity == 'Critical'
                                  ? Colors.red.shade50
                                  : Colors.orange.shade50,
                          child: ListTile(
                            title: Text('[${d.severity}] ${d.kind}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              '${d.summary}${d.isResolved ? '\nResolved: ${d.resolution}' : ''}',
                            ),
                            trailing: d.isResolved
                                ? const Icon(Icons.verified, color: Colors.green)
                                : TextButton(
                                    onPressed: () => widget.state.resolveMedDiscrepancy(
                                      d.id,
                                      'Reviewed and reconciled by ${widget.state.user.name}',
                                    ),
                                    child: const Text('Resolve'),
                                  ),
                          ),
                        ),
                    if (medSources.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Preserved Source Records (${medSources.length})', style: Theme.of(context).textTheme.titleSmall),
                      for (final m in medSources)
                        ListTile(
                          dense: true,
                          title: Text('${m.drugName} · ${m.doseAndSchedule}'),
                          subtitle: Text('Source: ${m.source.label}'),
                        ),
                    ],
                  ],
                ),

                // 3. Multilingual Patient Understanding & Teach-Back
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text(
                      'Patient language: ${widget.patient.preferredLanguage.toUpperCase()} · Delivery is tracked separately from confirmed comprehension.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<CommType>(
                      initialValue: _commType,
                      decoration: const InputDecoration(labelText: 'Communication Type', border: OutlineInputBorder(), isDense: true),
                      items: [
                        for (final t in CommType.values) DropdownMenuItem(value: t, child: Text(t.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _commType = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _commTextCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Plain-language instructions (English source)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      icon: _translating
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_outlined),
                      label: const Text('Prepare Multilingual Instructions + Teach-Back'),
                      onPressed: _translating ? null : _createPatientComm,
                    ),
                    const SizedBox(height: 14),
                    for (final c in comms.reversed)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${c.type.label} (${c.languageCode.toUpperCase()})', style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(c.translatedText),
                              const SizedBox(height: 6),
                              Text('Teach-back prompt: ${c.teachBackQuestion}', style: Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 6),
                              Text('Status: ${c.status.label}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => widget.state.updatePatientCommunicationStatus(c.id, CommDeliveryStatus.delivered),
                                    child: const Text('Delivered'),
                                  ),
                                  FilledButton(
                                    onPressed: () => widget.state.updatePatientCommunicationStatus(
                                      c.id,
                                      CommDeliveryStatus.acknowledged,
                                      teachBackPassed: true,
                                    ),
                                    child: const Text('Teach-Back Confirmed'),
                                  ),
                                  TextButton(
                                    onPressed: () => widget.state.updatePatientCommunicationStatus(c.id, CommDeliveryStatus.unsuccessful),
                                    child: const Text('Unsuccessful'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
