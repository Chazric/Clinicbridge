import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/advanced_clinical.dart';
import '../core/app_state.dart';
import '../core/clinical_calculators.dart';
import '../core/conversational_assistant.dart';
import '../core/models.dart';
import '../core/rbac.dart';
import '../core/safety_engine.dart';
import '../core/voice_briefing.dart';
import 'voice_briefing_sheet.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.state,
    this.initialEncounterId,
    this.initialMode = AssistantMode.ask,
  });

  final AppState state;
  final String? initialEncounterId;
  final AssistantMode initialMode;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _memory = CaseMemory();
  final _messages = <AssistantMessage>[];
  final _stt = SpeechToText();
  final _voiceEngine = VoiceBriefingEngine();

  late AssistantMode _mode = widget.initialMode;
  ClinicalDocType _docType = ClinicalDocType.soap;
  String? _encounterId;
  bool _busy = false;
  bool _listening = false;
  bool _sttAvailable = false;

  VoiceBriefingPreferences get _voicePrefs => widget.state.settings.voiceBriefing;

  @override
  void initState() {
    super.initState();
    _encounterId = widget.initialEncounterId ??
        widget.state.encounters.where((e) => e.status != EncounterStatus.closed).firstOrNull?.id;
    _initSpeech();
    _messages.add(
      AssistantMessage(
        id: 'welcome',
        isDoctor: false,
        mode: _mode,
        timestamp: DateTime.now(),
        text: 'Welcome to ClinicBridge AI (${widget.state.settings.careSetting.label}). '
            'Speak or type in any mode — Ask ClinicBridge, Discuss a Case, Medical Research, Dictation & Docs, or Responsibilities. '
            'All clinical decisions, prescriptions, notes, and task closures remain under your review and approval.',
      ),
    );
  }

  Future<void> _initSpeech() async {
    try {
      final ok = await _stt.initialize();
      if (mounted) setState(() => _sttAvailable = ok);
    } catch (_) {
      // Simulator or mic permission denied — text mode remains fully functional.
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _voiceEngine.stop();
    _voiceEngine.dispose();
    super.dispose();
  }

  Encounter? get _activeEncounter =>
      _encounterId == null ? null : widget.state.encounters.where((e) => e.id == _encounterId).firstOrNull;

  Patient? get _activePatient {
    final enc = _activeEncounter;
    if (enc == null) return null;
    return widget.state.patients.where((p) => p.id == enc.patientId).firstOrNull;
  }

  Future<void> _toggleListen() async {
    if (_listening) {
      await _stt.stop();
      setState(() => _listening = false);
      return;
    }
    if (!_sttAvailable) {
      final ok = await _stt.initialize();
      setState(() => _sttAvailable = ok);
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone speech recognition is unavailable on this device — use text input.')),
          );
        }
        return;
      }
    }
    setState(() => _listening = true);
    await _stt.listen(
      onResult: (res) {
        if (!mounted) return;
        setState(() => _input.text = res.recognizedWords);
        if (res.finalResult) {
          setState(() => _listening = false);
        }
      },
    );
  }

  Future<void> _send([String? override]) async {
    final text = (override ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    if (_listening) {
      await _stt.stop();
      _listening = false;
    }
    _input.clear();

    final doctorMsg = AssistantMessage(
      id: 'doc_${DateTime.now().microsecondsSinceEpoch}',
      isDoctor: true,
      mode: _mode,
      timestamp: DateTime.now(),
      text: text,
    );

    setState(() {
      _messages.add(doctorMsg);
      _busy = true;
    });
    _scrollToBottom();

    final enc = _activeEncounter;
    final pat = _activePatient;
    final activeItems = enc == null ? const <LedgerEntry>[] : widget.state.items(enc.id);
    final openTasks = widget.state.tasks.where((t) => t.isOpen).toList();
    final warnings = widget.state.predictiveWarnings();

    final reply = await ConversationalClinicalAssistant.respond(
      mode: _mode,
      doctorText: text,
      memory: _memory,
      jurisdiction: widget.state.settings.jurisdiction,
      careSetting: widget.state.settings.careSetting,
      activePatient: pat,
      activeEncounter: enc,
      activeItems: activeItems,
      allOpenTasks: openTasks,
      activeWarnings: warnings,
      selectedDocType: _docType,
    );

    if (!mounted) return;
    setState(() {
      _messages.add(reply);
      _busy = false;
    });
    _scrollToBottom();

    final shouldSpeak = _voicePrefs.autoSpeakAssistant ||
        (reply.isUrgentEscalation && _voicePrefs.autoSpeakCriticalAlerts);
    if (shouldSpeak) {
      await _speakMessage(reply);
    }
  }

  Future<void> _speakMessage(AssistantMessage msg) async {
    await _voiceEngine.speakBriefing(
      text: msg.text,
      prefs: _voicePrefs,
      urgency: msg.isUrgentEscalation ? BriefingUrgency.critical : BriefingUrgency.routine,
      patientContext: _activePatient?.fullName,
    );
  }

  Future<void> _openVoiceSettings() async {
    await showVoiceBriefingSheet(context, state: widget.state, engine: _voiceEngine);
    if (mounted) setState(() {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _approveDraft(ClinicalDocumentDraft draft) async {
    final enc = _activeEncounter;
    if (enc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select an active patient encounter first to save this approved note to the record.')),
      );
      return;
    }
    if (!widget.state.can(Permission.verifyEntry)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your current role cannot approve clinical notes into the record.')),
      );
      return;
    }
    await widget.state.approveClinicalDocumentToLedger(encounterId: enc.id, draft: draft);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${draft.title} approved and committed to ${(_activePatient?.fullName ?? 'encounter')} ledger.')),
    );
  }

  Future<void> _confirmProposedTask(ProposedTaskAction action) async {
    final encId = action.encounterId ?? _activeEncounter?.id;
    if (encId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select an active patient encounter first to assign this responsibility.')),
      );
      return;
    }
    if (!widget.state.can(Permission.manageTasks)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your current role cannot assign clinical responsibilities.')),
      );
      return;
    }
    await widget.state.addTask(encId, action.title, action.kind, due: action.due);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Responsibility assigned to ${widget.state.user.name} (logged to audit trail).')),
    );
  }

  Future<void> _openCalculators() async {
    final res = await showModalBottomSheet<CalculatorResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ClinicalCalculatorsSheet(),
    );
    if (res == null || !mounted) return;
    setState(() {
      _messages.add(
        AssistantMessage(
          id: 'calc_${DateTime.now().microsecondsSinceEpoch}',
          isDoctor: false,
          mode: _mode,
          timestamp: DateTime.now(),
          text: '${res.name}: ${res.scoreDisplay} (${res.riskTier})\n'
              'Interpretation: ${res.interpretation}\n'
              'Inputs: ${res.inputs.entries.map((e) => '${e.key}=${e.value}').join(', ')}\n'
              'Caveats: ${res.caveats.join(' ')}\n'
              'Source: ${res.source}',
          reasoning: 'Deterministic clinical calculator — exact arithmetic verified without LLM estimation.',
        ),
      );
    });
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final activeEncounters = widget.state.encounters.where((e) => e.status != EncounterStatus.closed).toList();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ClinicBridge AI Assistant'),
        actions: [
          IconButton(
            tooltip: 'Clinical Calculators (eGFR, NEWS2, qSOFA, CURB-65, CHA2DS2-VASc, Wells)',
            icon: const Icon(Icons.calculate_outlined),
            onPressed: _openCalculators,
          ),
          IconButton(
            tooltip: 'Voice Briefing Persona, Language & Style',
            icon: const Icon(Icons.record_voice_over_outlined),
            onPressed: _openVoiceSettings,
          ),
          IconButton(
            tooltip: _voicePrefs.autoSpeakAssistant ? 'Auto voice briefing ON' : 'Auto voice briefing OFF',
            icon: Icon(_voicePrefs.autoSpeakAssistant ? Icons.volume_up : Icons.volume_off_outlined),
            onPressed: () async {
              final next = !_voicePrefs.autoSpeakAssistant;
              await widget.state.updateSettings(
                (s) => s.voiceBriefing = s.voiceBriefing.copyWith(autoSpeakAssistant: next),
              );
              if (!next) await _voiceEngine.stop();
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Active patient context & care setting bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
            child: Row(
              children: [
                const Icon(Icons.person_outline, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      isDense: true,
                      isExpanded: true,
                      value: _encounterId,
                      hint: const Text('No active patient context (general clinical Q&A)'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('General clinical Q&A (no patient linked)'),
                        ),
                        for (final e in activeEncounters)
                          DropdownMenuItem<String?>(
                            value: e.id,
                            child: Text(
                              '${widget.state.patients.where((p) => p.id == e.patientId).firstOrNull?.fullName ?? e.patientId} · ${e.location}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _encounterId = v;
                          _memory.clear();
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    widget.state.settings.careSetting == CareSetting.smallClinic ? 'Clinic' : 'Hospital',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),

          // Voice Briefing persona, language & style quick bar
          ListenableBuilder(
            listenable: Listenable.merge([widget.state, _voiceEngine]),
            builder: (context, _) {
              final vp = _voicePrefs;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                color: cs.secondaryContainer.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Icon(Icons.record_voice_over, size: 16, color: cs.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: InkWell(
                        onTap: _openVoiceSettings,
                        child: Text(
                          'Voice: ${vp.persona.shortLabel} · ${vp.languageDisplay} · ${vp.languageStyle}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    if (_voiceEngine.isSpeaking)
                      TextButton.icon(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        icon: const Icon(Icons.stop_circle_outlined, size: 16),
                        label: const Text('Stop', style: TextStyle(fontSize: 11)),
                        onPressed: _voiceEngine.stop,
                      )
                    else
                      TextButton(
                        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: _openVoiceSettings,
                        child: const Text('Persona & Language', style: TextStyle(fontSize: 11)),
                      ),
                  ],
                ),
              );
            },
          ),

          // 5-Mode Selector (Modes A-E)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                for (final m in AssistantMode.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selected: _mode == m,
                      label: Text(m.label),
                      onSelected: (_) => setState(() => _mode = m),
                    ),
                  ),
              ],
            ),
          ),

          if (_mode == AssistantMode.dictation)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  const Text('Document type: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<ClinicalDocType>(
                      isDense: true,
                      isExpanded: true,
                      value: _docType,
                      items: [
                        for (final t in ClinicalDocType.values)
                          DropdownMenuItem(value: t, child: Text(t.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _docType = v);
                      },
                    ),
                  ),
                ],
              ),
            ),

          // Quick starter prompts for active mode
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: _quickPrompts(_mode).map((p) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(p, style: const TextStyle(fontSize: 11)),
                    onPressed: () => _send(p),
                  ),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1),

          // Conversation timeline
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length + (_busy ? 1 : 0),
              itemBuilder: (context, idx) {
                if (_busy && idx == _messages.length) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Row(
                      children: [
                        SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 10),
                        Text('ClinicBridge AI is checking guidelines & safety rules…'),
                      ],
                    ),
                  );
                }
                final m = _messages[idx];
                return _MessageBubble(
                  message: m,
                  onApproveDraft: _approveDraft,
                  onConfirmTask: _confirmProposedTask,
                  onSpeak: m.isDoctor ? null : () => _speakMessage(m),
                );
              },
            ),
          ),

          // Voice + Text composer
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: _listening ? 'Stop dictation' : 'Speak to ClinicBridge AI',
                    icon: Icon(_listening ? Icons.stop_circle : Icons.mic),
                    color: _listening ? Colors.red : null,
                    onPressed: _toggleListen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _listening ? 'Listening… speak naturally' : _mode.subtitle,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send',
                    icon: const Icon(Icons.send),
                    onPressed: () => _send(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _quickPrompts(AssistantMode m) => switch (m) {
        AssistantMode.ask => const [
            'Metformin & lisinopril safety if eGFR is 34',
            'Why do you think that?',
            'Beers criteria medications to avoid in age 78',
          ],
        AssistantMode.caseDiscussion => const [
            '67yo diabetic with hypertension, eGFR 34, taking metformin and ibuprofen',
            'What red flags and missing info should we check?',
            "I don't think that diagnosis explains the symptoms",
          ],
        AssistantMode.research => const [
            'KDIGO 2024 CKD eGFR management',
            'Surviving Sepsis qSOFA screening',
            'Atrial fibrillation DOAC renal dosing',
          ],
        AssistantMode.dictation => const [
            'Patient presents with 3 days of productive cough and fever, denies chest pain. Plan chest X-ray and follow up in 48 hours.',
            'Make that shorter',
            'Rewrite this as a referral to pulmonology',
          ],
        AssistantMode.responsibilities => const [
            'What results or follow-ups am I still waiting on?',
            'Remind me to review blood results tomorrow',
            'Create a follow-up callback for the patient discharged today',
          ],
      };
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.onApproveDraft,
    required this.onConfirmTask,
    this.onSpeak,
  });

  final AssistantMessage message;
  final Future<void> Function(ClinicalDocumentDraft) onApproveDraft;
  final Future<void> Function(ProposedTaskAction) onConfirmTask;
  final Future<void> Function()? onSpeak;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final align = message.isDoctor ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final bg = message.isDoctor
        ? cs.primaryContainer
        : message.isUrgentEscalation
            ? Colors.red.shade50
            : cs.surfaceContainerLow;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: message.isUrgentEscalation ? Colors.red.shade300 : cs.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.isDoctor ? 'Clinician' : 'ClinicBridge AI · ${message.mode.label}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: message.isUrgentEscalation ? Colors.red.shade800 : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (onSpeak != null)
                      IconButton(
                        tooltip: 'Play Voice Briefing',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        icon: const Icon(Icons.volume_up_outlined, size: 18),
                        onPressed: onSpeak,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(message.text, style: const TextStyle(height: 1.38)),
                if (message.evidence.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Evidence & Sources:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  for (final src in message.evidence)
                    Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        leading: Icon(src.isLiveResult ? Icons.public : Icons.verified_outlined, size: 18),
                        title: Text(src.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text('${src.issuingOrg} · ${src.publicationDate} · ${src.studyType}'),
                        trailing: const Icon(Icons.open_in_new, size: 16),
                        onTap: () => launchUrl(Uri.parse(src.url), mode: LaunchMode.externalApplication),
                      ),
                    ),
                ],
                if (message.documentDraft != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton.icon(
                        icon: const Icon(Icons.verified_user_outlined, size: 18),
                        label: const Text('Review & Approve to Record'),
                        onPressed: () => onApproveDraft(message.documentDraft!),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.ios_share, size: 18),
                        label: const Text('Export Draft'),
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: message.documentDraft!.renderPlainText(), subject: message.documentDraft!.title),
                        ),
                      ),
                    ],
                  ),
                ],
                if (message.proposedTasks.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final p in message.proposedTasks)
                    FilledButton.icon(
                      icon: const Icon(Icons.add_task, size: 18),
                      label: Text('Confirm & Assign: ${p.priority.label}'),
                      onPressed: () => onConfirmTask(p),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClinicalCalculatorsSheet extends StatefulWidget {
  const _ClinicalCalculatorsSheet();

  @override
  State<_ClinicalCalculatorsSheet> createState() => _ClinicalCalculatorsSheetState();
}

class _ClinicalCalculatorsSheetState extends State<_ClinicalCalculatorsSheet> {
  String _selected = 'egfr';
  final _cr = TextEditingController(text: '1.8');
  final _age = TextEditingController(text: '67');
  bool _female = false;

  final _rr = TextEditingController(text: '22');
  final _spo2 = TextEditingController(text: '94');
  final _sbp = TextEditingController(text: '105');
  final _hr = TextEditingController(text: '102');
  final _temp = TextEditingController(text: '38.3');
  bool _o2 = false;
  bool _altered = false;

  @override
  void dispose() {
    _cr.dispose();
    _age.dispose();
    _rr.dispose();
    _spo2.dispose();
    _sbp.dispose();
    _hr.dispose();
    _temp.dispose();
    super.dispose();
  }

  void _run() {
    CalculatorResult res;
    if (_selected == 'egfr') {
      res = ClinicalCalculators.ckdEpiEgfr(
        serumCreatinineMgDl: double.tryParse(_cr.text) ?? 1.0,
        ageYears: int.tryParse(_age.text) ?? 60,
        isFemale: _female,
      );
    } else if (_selected == 'news2') {
      res = ClinicalCalculators.news2(
        respiratoryRate: int.tryParse(_rr.text) ?? 16,
        spo2: int.tryParse(_spo2.text) ?? 98,
        onSupplementalOxygen: _o2,
        systolicBp: int.tryParse(_sbp.text) ?? 120,
        heartRate: int.tryParse(_hr.text) ?? 78,
        alertMentation: !_altered,
        tempCelsius: double.tryParse(_temp.text) ?? 37.0,
      );
    } else {
      res = ClinicalCalculators.qsofa(
        respiratoryRate: int.tryParse(_rr.text) ?? 16,
        systolicBp: int.tryParse(_sbp.text) ?? 120,
        alteredMentation: _altered,
      );
    }
    Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Deterministic Clinical Calculators', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'egfr', label: Text('CKD-EPI eGFR')),
                ButtonSegment(value: 'news2', label: Text('NEWS2')),
                ButtonSegment(value: 'qsofa', label: Text('qSOFA')),
              ],
              selected: {_selected},
              onSelectionChanged: (s) => setState(() => _selected = s.first),
            ),
            const SizedBox(height: 12),
            if (_selected == 'egfr') ...[
              TextField(controller: _cr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Serum Creatinine (mg/dL)')),
              TextField(controller: _age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (years)')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Female sex'),
                value: _female,
                onChanged: (v) => setState(() => _female = v),
              ),
            ] else ...[
              TextField(controller: _rr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Respiratory Rate (/min)')),
              TextField(controller: _sbp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Systolic BP (mmHg)')),
              if (_selected == 'news2') ...[
                TextField(controller: _spo2, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'SpO2 (%)')),
                TextField(controller: _hr, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Heart Rate (bpm)')),
                TextField(controller: _temp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Temperature (°C)')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Supplemental Oxygen'),
                  value: _o2,
                  onChanged: (v) => setState(() => _o2 = v),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Altered Mentation / New Confusion'),
                value: _altered,
                onChanged: (v) => setState(() => _altered = v),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _run,
                child: const Text('Calculate & Insert into Conversation'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
