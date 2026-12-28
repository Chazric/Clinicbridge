import 'package:flutter/material.dart';

import '../core/assessments.dart';
import '../core/models.dart';
import '../core/rbac.dart';
import 'common.dart';

/// Standalone reference screen accessible from HomeScreen.
class BedsideAssessmentScreen extends StatelessWidget {
  const BedsideAssessmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bedside Assessments')),
      body: const BedsideAssessmentView(),
    );
  }
}

/// Composed Look · Feel · Listen bedside playbook, targeted maneuvers,
/// Influenza A Droplet Precautions & Bedside Hydration checklist, and
/// BP/Hydration context logger.
/// When [encounterId] is provided, clinicians can check findings and record them
/// directly to the patient's Clinical Truth Ledger.
class BedsideAssessmentView extends StatefulWidget {
  const BedsideAssessmentView({super.key, this.encounterId});
  final String? encounterId;

  @override
  State<BedsideAssessmentView> createState() => _BedsideAssessmentViewState();
}

class _BedsideAssessmentViewState extends State<BedsideAssessmentView> {
  AssessmentSystem _system = AssessmentSystem.cardiovascular;
  CareSetting _setting = CareSetting.er;
  ExamModality? _modality;
  bool _redFlagsOnly = false;
  final Set<String> _flaggedIds = <String>{};
  final Map<String, ManeuverOutcome> _maneuverOutcomes = <String, ManeuverOutcome>{};
  final TextEditingController _noteCtrl = TextEditingController();

  // Influenza A Droplet Precautions & Bedside Hydration state
  final Set<String> _fluCheckedIds = <String>{};
  bool _delayedTurgor = false;
  bool _airwayEarFlankConcern = false;
  final TextEditingController _fluNoteCtrl = TextEditingController();

  // Contextual BP & Hydration fields
  final TextEditingController _sbpCtrl = TextEditingController();
  final TextEditingController _dbpCtrl = TextEditingController();
  final TextEditingController _hrCtrl = TextEditingController();
  final TextEditingController _holdSbpCtrl = TextEditingController(text: '100');
  final TextEditingController _bpNoteCtrl = TextEditingController();
  final Set<String> _bpTriggers = <String>{};

  @override
  void dispose() {
    _noteCtrl.dispose();
    _fluNoteCtrl.dispose();
    _sbpCtrl.dispose();
    _dbpCtrl.dispose();
    _hrCtrl.dispose();
    _holdSbpCtrl.dispose();
    _bpNoteCtrl.dispose();
    super.dispose();
  }

  void _selectSystem(AssessmentSystem sys) {
    final allowed = settingsForSystem(sys);
    setState(() {
      _system = sys;
      _setting = allowed.first;
      _modality = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Services.of(context).state;
    final canRecord = widget.encounterId != null && s.can(Permission.addEntry);
    final allowedSettings = settingsForSystem(_system);
    final sequence = examSequenceForSystem(_system);
    final cues = cuesFor(
      system: _system,
      setting: _setting,
      modality: _modality,
      redFlagsOnly: _redFlagsOnly,
    );
    final maneuvers = maneuversFor(_system);
    final activeManeuverCount = maneuvers
        .where((m) => (_maneuverOutcomes[m.id] ?? ManeuverOutcome.notTested) != ManeuverOutcome.notTested)
        .length;
    final activeCueCount = assessmentCues
        .where((c) => c.system == _system && (_setting == CareSetting.all || c.setting == _setting) && _flaggedIds.contains(c.id))
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 32),
      children: [
        // System selector chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final sys in AssessmentSystem.values) ...[
              ChoiceChip(
                avatar: Icon(_systemIcon(sys), size: 16),
                label: Text(sys.shortLabel),
                selected: _system == sys,
                onSelected: (_) => _selectSystem(sys),
              ),
              const SizedBox(width: 6),
            ],
          ]),
        ),
        const SizedBox(height: 8),

        // Exam Sequence Habit Banner (highlights Abdomen auscultate-first rule)
        _buildSequenceBanner(sequence),
        const SizedBox(height: 8),

        // Collapsible Core Systems Overview Matrix (ER · Office · Bedside)
        _buildSystemsMatrixCard(),
        const SizedBox(height: 8),

        // Care setting selector (when system has multiple settings)
        if (allowedSettings.length > 1) ...[
          SegmentedButton<CareSetting>(
            segments: [
              for (final st in allowedSettings)
                ButtonSegment(value: st, label: Text(st.shortLabel)),
            ],
            selected: {_setting},
            onSelectionChanged: (sel) => setState(() => _setting = sel.first),
          ),
          const SizedBox(height: 8),
        ],

        // Modality & Red-Flag filter row
        Wrap(spacing: 6, runSpacing: 6, children: [
          FilterChip(
            label: const Text('All'),
            selected: _modality == null,
            onSelected: (_) => setState(() => _modality = null),
          ),
          for (final m in ExamModality.values)
            if (cuesFor(system: _system, setting: _setting, modality: m).isNotEmpty)
              FilterChip(
                avatar: Icon(_modalityIcon(m), size: 16),
                label: Text(m.shortLabel),
                selected: _modality == m,
                onSelected: (on) => setState(() => _modality = on ? m : null),
              ),
          FilterChip(
            avatar: Icon(Icons.warning_amber_rounded, size: 16, color: _redFlagsOnly ? Colors.red.shade700 : null),
            label: const Text('Red flags'),
            selected: _redFlagsOnly,
            onSelected: (on) => setState(() => _redFlagsOnly = on),
          ),
        ]),
        const SizedBox(height: 8),

        // Contextual BP & Hydration logger when BP & Hydration is selected
        if (_system == AssessmentSystem.bpHydration) ...[
          _buildBpLoggerCard(context, canRecord),
          const SizedBox(height: 10),
        ],

        // Cue cards
        if (cues.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No cues match the current filter.')),
          ),
        for (final cue in cues) _buildCueCard(cue, canRecord),

        // Interactive Influenza A Droplet Precautions & Bedside Hydration Checklist
        if (_system == AssessmentSystem.influenzaHydration) ...[
          const SizedBox(height: 10),
          _buildDropletHydrationChecklistCard(context, canRecord),
        ],

        // Composed Targeted Bedside Maneuvers section (Resp, Abd, MSK, ENT)
        if (maneuvers.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildManeuversSection(maneuvers, canRecord),
        ],

        // Record exam findings to Clinical Truth Ledger
        if (canRecord && _system != AssessmentSystem.bpHydration && _system != AssessmentSystem.influenzaHydration) ...[
          const SizedBox(height: 12),
          Card(
            color: brandNavy.withValues(alpha: 0.04),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                  'Document ${_system.label} (${_setting.shortLabel}) to Truth Ledger',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  activeCueCount == 0 && activeManeuverCount == 0
                      ? 'Check cues or record maneuver outcomes above, or log a routine review note.'
                      : '$activeCueCount cue(s) checked · $activeManeuverCount maneuver(s) recorded.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Clinician bedside note (optional)',
                    hintText: 'e.g. Bilateral breath sounds clear, abdomen soft/nontender, swallow clear',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Record to Clinical Truth Ledger'),
                  onPressed: () => _recordAssessment(context),
                ),
              ]),
            ),
          ),
        ],

        // Non-diagnostic disclaimer
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            'Reference and documentation aid only. Does not replace clinician judgment, emergency protocols, or specialist consultation.',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ),
      ],
    );
  }

  Widget _buildSequenceBanner(ExamSequenceHabit habit) {
    final bg = habit.isSpecialOrder ? Colors.amber.shade50 : brandNavy.withValues(alpha: 0.05);
    final border = habit.isSpecialOrder ? Colors.amber.shade400 : brandNavy.withValues(alpha: 0.18);
    final accent = habit.isSpecialOrder ? Colors.orange.shade900 : brandNavy;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final step in habit.steps)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border),
              ),
              child: Text(step, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(habit.summary, style: TextStyle(fontSize: 12, color: Colors.grey.shade800)),
      ]),
    );
  }

  Widget _buildSystemsMatrixCard() {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ExpansionTile(
        dense: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        leading: const Icon(Icons.grid_view_outlined, size: 18, color: brandNavy),
        title: const Text(
          'Core Systems Summary (ER · Office · Bedside)',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: Text(
          'Tap any system to jump directly to its playbook',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        children: [
          for (final row in coreSystemsOverview)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _selectSystem(row.system),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _system == row.system ? brandTeal.withValues(alpha: 0.08) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _system == row.system ? brandTeal.withValues(alpha: 0.4) : Colors.grey.shade200,
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(_systemIcon(row.system), size: 15, color: brandNavy),
                    const SizedBox(width: 6),
                    Text(row.system.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const Spacer(),
                    Icon(Icons.arrow_forward_ios, size: 11, color: Colors.grey.shade500),
                  ]),
                  const SizedBox(height: 4),
                  Text('ER: ${row.erFocus}', style: const TextStyle(fontSize: 11.5)),
                  const SizedBox(height: 2),
                  Text('Office: ${row.officeFocus}', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800)),
                  const SizedBox(height: 2),
                  Text('Bedside: ${row.bedsideFocus}', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800)),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildManeuversSection(List<BedsideManeuver> maneuvers, bool canRecord) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
        child: Row(children: [
          const Icon(Icons.biotech_outlined, size: 18, color: brandNavy),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Targeted ${_system.label} Bedside Maneuvers (${maneuvers.length})',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: brandNavy),
            ),
          ),
        ]),
      ),
      for (final m in maneuvers) _buildManeuverCard(m, canRecord),
    ]);
  }

  Widget _buildManeuverCard(BedsideManeuver m, bool canRecord) {
    final outcome = _maneuverOutcomes[m.id] ?? ManeuverOutcome.notTested;
    final isAbnormal = outcome == ManeuverOutcome.abnormal;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isAbnormal && m.abnormalRedFlag
              ? Colors.red.shade300
              : isAbnormal
                  ? Colors.amber.shade400
                  : Colors.grey.shade200,
          width: isAbnormal ? 1.4 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            if (m.abnormalRedFlag)
              const Pill('Escalate if abnormal', color: Colors.red, icon: Icons.priority_high),
          ]),
          const SizedBox(height: 6),
          Text('How to perform: ${m.howToPerform}', style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(
            'Expected vs. Abnormal: ${m.expectedVsAbnormal}',
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800),
          ),
          if (isAbnormal && m.abnormalActionHint != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                m.abnormalActionHint!,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red.shade900),
              ),
            ),
          ],
          if (canRecord) ...[
            const SizedBox(height: 8),
            SegmentedButton<ManeuverOutcome>(
              segments: const [
                ButtonSegment(value: ManeuverOutcome.notTested, label: Text('Not tested', style: TextStyle(fontSize: 11))),
                ButtonSegment(value: ManeuverOutcome.normal, label: Text('Normal', style: TextStyle(fontSize: 11))),
                ButtonSegment(value: ManeuverOutcome.abnormal, label: Text('Abnormal', style: TextStyle(fontSize: 11))),
              ],
              selected: {outcome},
              onSelectionChanged: (sel) => setState(() => _maneuverOutcomes[m.id] = sel.first),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _buildDropletHydrationChecklistCard(BuildContext context, bool canRecord) {
    return Card(
      color: brandTeal.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: brandTeal.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.masks_outlined, color: brandNavy, size: 20),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Quick Bedside Checklist (Influenza A & Hydration)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
              ),
            ),
            Text(
              '${_fluCheckedIds.length}/${dropletHydrationChecklist.length}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: brandNavy),
            ),
          ]),
          const SizedBox(height: 6),
          for (final item in dropletHydrationChecklist)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: _fluCheckedIds.contains(item.id),
              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: Text(item.detail, style: TextStyle(fontSize: 12, color: Colors.grey.shade800)),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _fluCheckedIds.add(item.id);
                } else {
                  _fluCheckedIds.remove(item.id);
                }
              }),
            ),
          const Divider(height: 16),
          const Text('Central Skin Turgor Recoil (Sternum / Forehead / Subclavicular):',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 6),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Normal (<2s)')),
              ButtonSegment(value: true, label: Text('Delayed (>=2s)')),
            ],
            selected: {_delayedTurgor},
            onSelectionChanged: (sel) => setState(() => _delayedTurgor = sel.first),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _airwayEarFlankConcern,
            title: const Text('Flag airway, swallowing, ear, chest, or CVA concern', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            subtitle: const Text('Generates a 15-minute clinician follow-up task when logged.', style: TextStyle(fontSize: 11.5)),
            onChanged: (v) => setState(() => _airwayEarFlankConcern = v),
          ),
          if (_delayedTurgor || _airwayEarFlankConcern) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                _delayedTurgor && _airwayEarFlankConcern
                    ? 'Delayed central turgor and airway/ear/flank concern flagged: pair with mucosa/vitals/I&O for prompt oral or ordered IV hydration and escalate airway/swallow evaluation.'
                    : _delayedTurgor
                        ? 'Delayed central turgor (>=2s): pair with oral mucosa, axillary dryness, orthostatics, and I&O totals to guide prompt oral or ordered IV hydration while chemistry labs are pending.'
                        : 'Airway, ear, or flank concern flagged: assess swallowing safety, voice change, chest tightness, and CVA tenderness promptly.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red.shade900),
              ),
            ),
          ],
          if (canRecord) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _fluNoteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Precautions & hydration note (optional)',
                hintText: 'e.g. Droplet sign posted, oral mucosa moist, urine output adequate',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Log Precautions & Hydration to Truth Ledger'),
              onPressed: () => _recordDropletHydration(context),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _buildCueCard(AssessmentCue cue, bool canRecord) {
    final checked = _flaggedIds.contains(cue.id);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: cue.redFlag ? Colors.red.shade200 : Colors.grey.shade200,
          width: cue.redFlag ? 1.2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (canRecord)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Checkbox(
                  value: checked,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _flaggedIds.add(cue.id);
                    } else {
                      _flaggedIds.remove(cue.id);
                    }
                  }),
                ),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Pill(cue.modality.shortLabel, color: _modalityColor(cue.modality), icon: _modalityIcon(cue.modality)),
                  if (cue.redFlag)
                    const Pill('Don\'t miss', color: Colors.red, icon: Icons.priority_high),
                ]),
                const SizedBox(height: 6),
                Text(cue.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ]),
            ),
          ]),
          const SizedBox(height: 6),
          Text('How: ${cue.technique}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 4),
          Text(cue.clinicalMeaning, style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
          if (cue.urgentHint != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                cue.urgentHint!,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red.shade900),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _buildBpLoggerCard(BuildContext context, bool canRecord) {
    final sbp = int.tryParse(_sbpCtrl.text.trim());
    final dbp = int.tryParse(_dbpCtrl.text.trim());
    final hr = int.tryParse(_hrCtrl.text.trim());
    final hold = int.tryParse(_holdSbpCtrl.text.trim());
    final preview = (sbp != null && dbp != null)
        ? evaluateBpContext(
            systolic: sbp,
            diastolic: dbp,
            heartRate: hr,
            holdSbp: hold,
            triggerIds: _bpTriggers,
            note: _bpNoteCtrl.text,
          )
        : null;

    return Card(
      color: brandTeal.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(
            'Contextual BP, Hydration & Hold-Parameter Log',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'Log BP alongside pain, hydration, diet, exertion, or steroid/NSAID context and clinician-ordered hold thresholds.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _sbpCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'SBP (mmHg)', isDense: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _dbpCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'DBP (mmHg)', isDense: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _hrCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'HR (opt)', isDense: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _holdSbpCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Clinician Hold Parameter (SBP < mmHg)',
              hintText: 'e.g. 100 or 110',
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          const Text('Triggers / Context:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in bpTriggerOptions)
              FilterChip(
                label: Text(t.label, style: const TextStyle(fontSize: 12)),
                selected: _bpTriggers.contains(t.id),
                onSelected: (on) => setState(() {
                  if (on) {
                    _bpTriggers.add(t.id);
                  } else {
                    _bpTriggers.remove(t.id);
                  }
                }),
              ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _bpNoteCtrl,
            decoration: const InputDecoration(
              labelText: 'Medications / symptom note (optional)',
              hintText: 'e.g. 2h post-dose, mild dizziness, prednisone taper',
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (preview?.advisory != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: preview!.hypertensiveUrgency ? Colors.red.shade50 : Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: preview.hypertensiveUrgency ? Colors.red.shade300 : Colors.amber.shade400,
                ),
              ),
              child: Text(
                preview.advisory!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: preview.hypertensiveUrgency ? Colors.red.shade900 : Colors.orange.shade900,
                ),
              ),
            ),
          ],
          if (canRecord) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              icon: const Icon(Icons.monitor_heart_outlined),
              label: const Text('Log Contextual BP to Truth Ledger'),
              onPressed: preview == null ? null : () => _recordBpContext(context, preview),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _recordAssessment(BuildContext context) async {
    final encounterId = widget.encounterId;
    if (encounterId == null) return;
    final s = Services.of(context).state;
    final flagged = assessmentCues
        .where((c) => c.system == _system && (_setting == CareSetting.all || c.setting == _setting) && _flaggedIds.contains(c.id))
        .toList();
    final systemManeuvers = maneuversFor(_system);
    final recordedManeuvers = <String, ManeuverOutcome>{
      for (final m in systemManeuvers)
        if ((_maneuverOutcomes[m.id] ?? ManeuverOutcome.notTested) != ManeuverOutcome.notTested)
          m.id: _maneuverOutcomes[m.id]!,
    };
    final value = formatAssessmentLedgerEntry(
      system: _system,
      setting: _setting,
      flaggedCues: flagged,
      maneuverOutcomes: recordedManeuvers,
      freeNote: _noteCtrl.text,
    );
    await guarded(
      context,
      () async {
        await s.record(
          encounterId: encounterId,
          category: ItemCategory.note,
          label: 'Bedside Exam — ${_system.shortLabel} (${_setting.shortLabel})',
          value: value,
          provenance: Provenance.clinicianObserved,
          source: 'bedside-assessment',
        );
        final cueRedFlags = flagged.where((c) => c.redFlag).length;
        final maneuverRedFlags = systemManeuvers
            .where((m) => m.abnormalRedFlag && recordedManeuvers[m.id] == ManeuverOutcome.abnormal)
            .length;
        final totalRedFlags = cueRedFlags + maneuverRedFlags;
        if (totalRedFlags > 0 && s.can(Permission.manageTasks)) {
          await s.addTask(
            encounterId,
            'Follow up $totalRedFlags ${_system.shortLabel} (${_setting.shortLabel}) red-flag exam finding(s)',
            TaskKind.followUp,
            due: DateTime.now().add(const Duration(minutes: 15)),
          );
        }
        setState(() {
          for (final c in flagged) {
            _flaggedIds.remove(c.id);
          }
          for (final m in systemManeuvers) {
            _maneuverOutcomes.remove(m.id);
          }
          _noteCtrl.clear();
        });
      },
      success: 'Bedside assessment recorded to Clinical Truth Ledger.',
    );
  }

  Future<void> _recordDropletHydration(BuildContext context) async {
    final encounterId = widget.encounterId;
    if (encounterId == null) return;
    final s = Services.of(context).state;
    final value = formatDropletHydrationLedgerEntry(
      completedIds: _fluCheckedIds,
      delayedTurgor: _delayedTurgor,
      airwayEarFlankConcern: _airwayEarFlankConcern,
      note: _fluNoteCtrl.text,
    );
    await guarded(
      context,
      () async {
        await s.record(
          encounterId: encounterId,
          category: ItemCategory.note,
          label: 'Influenza A Precautions & Hydration',
          value: value,
          provenance: Provenance.clinicianObserved,
          source: 'droplet-hydration-module',
        );
        if ((_delayedTurgor || _airwayEarFlankConcern) && s.can(Permission.manageTasks)) {
          await s.addTask(
            encounterId,
            _airwayEarFlankConcern
                ? 'Urgent airway/swallow/ear/flank & hydration reassessment (Influenza A module)'
                : 'Follow up delayed central skin turgor (>=2s) and oral/IV hydration plan',
            TaskKind.followUp,
            due: DateTime.now().add(const Duration(minutes: 15)),
          );
        }
        setState(() {
          _fluNoteCtrl.clear();
        });
      },
      success: 'Influenza A precautions & hydration check recorded to Truth Ledger.',
    );
  }

  Future<void> _recordBpContext(BuildContext context, BpContextAssessment result) async {
    final encounterId = widget.encounterId;
    if (encounterId == null) return;
    final s = Services.of(context).state;
    await guarded(
      context,
      () async {
        await s.record(
          encounterId: encounterId,
          category: ItemCategory.vital,
          label: 'Blood pressure (contextual)',
          value: result.formattedValue,
          provenance: Provenance.clinicianObserved,
          source: 'bp-hydration-context',
        );
        if ((result.belowHoldThreshold || result.hypertensiveUrgency) && s.can(Permission.manageTasks)) {
          await s.addTask(
            encounterId,
            result.belowHoldThreshold
                ? 'Review BP below hold parameter before next antihypertensive dose'
                : 'Urgent BP reassessment — markedly elevated reading',
            TaskKind.followUp,
            due: DateTime.now().add(const Duration(minutes: 15)),
          );
        }
        setState(() {
          _sbpCtrl.clear();
          _dbpCtrl.clear();
          _hrCtrl.clear();
          _bpNoteCtrl.clear();
          _bpTriggers.clear();
        });
      },
      success: 'Contextual BP logged to Clinical Truth Ledger.',
    );
  }

  IconData _systemIcon(AssessmentSystem sys) => switch (sys) {
        AssessmentSystem.cardiovascular => Icons.favorite_outline,
        AssessmentSystem.respiratory => Icons.air_outlined,
        AssessmentSystem.abdominal => Icons.medical_services_outlined,
        AssessmentSystem.musculoskeletal => Icons.accessibility_new_outlined,
        AssessmentSystem.entSwallowing => Icons.record_voice_over_outlined,
        AssessmentSystem.neurology => Icons.psychology_outlined,
        AssessmentSystem.dermatology => Icons.healing_outlined,
        AssessmentSystem.influenzaHydration => Icons.masks_outlined,
        AssessmentSystem.bpHydration => Icons.monitor_heart_outlined,
        AssessmentSystem.general => Icons.checklist_outlined,
      };

  IconData _modalityIcon(ExamModality m) => switch (m) {
        ExamModality.look => Icons.visibility_outlined,
        ExamModality.feel => Icons.pan_tool_alt_outlined,
        ExamModality.listen => Icons.hearing_outlined,
        ExamModality.guidance => Icons.medical_information_outlined,
      };

  Color _modalityColor(ExamModality m) => switch (m) {
        ExamModality.look => Colors.indigo,
        ExamModality.feel => brandTeal,
        ExamModality.listen => Colors.deepPurple,
        ExamModality.guidance => Colors.blueGrey,
      };
}
