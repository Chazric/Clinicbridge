import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/voice_briefing.dart';

/// Opens the Multilingual Voice Briefing & Alert Studio bottom sheet for the AI Assistant Doctor.
Future<void> showVoiceBriefingSheet(
  BuildContext context, {
  required AppState state,
  required VoiceBriefingEngine engine,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _VoiceBriefingSheet(state: state, engine: engine),
  );
}

class _VoiceBriefingSheet extends StatefulWidget {
  const _VoiceBriefingSheet({required this.state, required this.engine});

  final AppState state;
  final VoiceBriefingEngine engine;

  @override
  State<_VoiceBriefingSheet> createState() => _VoiceBriefingSheetState();
}

class _VoiceBriefingSheetState extends State<_VoiceBriefingSheet> {
  late VoiceBriefingPreferences _prefs = widget.state.settings.voiceBriefing;
  late final TextEditingController _customLang;
  late final TextEditingController _customStyle;
  String? _status;

  @override
  void initState() {
    super.initState();
    final isPresetLang = kPresetVoiceLanguages.any(
      (l) => l.code.toLowerCase() == _prefs.languageCode.toLowerCase(),
    );
    _customLang = TextEditingController(text: isPresetLang ? '' : _prefs.languageCode);
    final isPresetStyle = kPresetLanguageStyles.contains(_prefs.languageStyle);
    _customStyle = TextEditingController(text: isPresetStyle ? '' : _prefs.languageStyle);
  }

  @override
  void dispose() {
    _customLang.dispose();
    _customStyle.dispose();
    super.dispose();
  }

  Future<void> _save(VoiceBriefingPreferences next) async {
    setState(() => _prefs = next);
    await widget.state.updateSettings((s) => s.voiceBriefing = next);
  }

  IconData _personaIcon(VoicePersona p) => switch (p) {
        VoicePersona.sultryFemale => Icons.woman_2_outlined,
        VoicePersona.sultryMale => Icons.man_2_outlined,
        VoicePersona.militaryTactical => Icons.shield_outlined,
        VoicePersona.executiveNeutral => Icons.business_center_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final selectedPresetLang = kPresetVoiceLanguages
        .where((l) => l.code.toLowerCase() == _prefs.languageCode.toLowerCase())
        .firstOrNull
        ?.code;
    final selectedPresetStyle =
        kPresetLanguageStyles.contains(_prefs.languageStyle) ? _prefs.languageStyle : null;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.record_voice_over),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI Doctor Voice Briefings & Alerts',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.lock_outline, size: 14),
                  label: const Text('Zero Retention', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Select a voice persona, any language, and any language style or dialect for AI Doctor briefings and critical patient alerts.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),

            // 1. 4 Voice Personas
            Text('Voice Persona', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.1,
              children: [
                for (final p in VoicePersona.values)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _save(_prefs.copyWith(persona: p)),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _prefs.persona == p ? cs.primaryContainer : cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _prefs.persona == p ? cs.primary : cs.outlineVariant,
                          width: _prefs.persona == p ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Icon(_personaIcon(p), size: 18, color: _prefs.persona == p ? cs.primary : null),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  p.label,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            p.tagline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 14),

            // 2. Any Language
            Text('Language (English or Any Language)', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: selectedPresetLang,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Preset languages',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              hint: Text('Custom: ${_prefs.languageCode}'),
              items: [
                for (final l in kPresetVoiceLanguages)
                  DropdownMenuItem(value: l.code, child: Text('${l.label} (${l.code})')),
              ],
              onChanged: (v) {
                if (v == null) return;
                _customLang.clear();
                _save(_prefs.copyWith(languageCode: v));
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _customLang,
              decoration: InputDecoration(
                labelText: 'Or type any custom language / BCP-47 locale',
                hintText: 'e.g. es-MX, fr-CA, en-IE, Yoruba, Cajun French',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  tooltip: 'Apply custom language',
                  icon: const Icon(Icons.check),
                  onPressed: () {
                    final v = _customLang.text.trim();
                    if (VoiceBriefingValidator.isValidLanguageChoice(v)) {
                      _save(_prefs.copyWith(languageCode: v));
                      setState(() => _status = 'Language set to $v');
                    }
                  },
                ),
              ),
              onSubmitted: (v) {
                if (VoiceBriefingValidator.isValidLanguageChoice(v)) {
                  _save(_prefs.copyWith(languageCode: v));
                  setState(() => _status = 'Language set to ${v.trim()}');
                }
              },
            ),

            const SizedBox(height: 14),

            // 3. Any Language Style / Dialect / Register
            Text('Language Style / Dialect / Register', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: selectedPresetStyle,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Preset styles',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              hint: Text('Custom: ${_prefs.languageStyle}'),
              items: [
                for (final style in kPresetLanguageStyles)
                  DropdownMenuItem(value: style, child: Text(style)),
              ],
              onChanged: (v) {
                if (v == null) return;
                _customStyle.clear();
                _save(_prefs.copyWith(languageStyle: v));
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _customStyle,
              decoration: InputDecoration(
                labelText: 'Or type any custom style of language',
                hintText: 'e.g. Warm South Carolina bedside, Fast ER, Formal Parisian',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  tooltip: 'Apply custom style',
                  icon: const Icon(Icons.check),
                  onPressed: () {
                    final v = _customStyle.text.trim();
                    if (v.isNotEmpty && VoiceBriefingValidator.isValidLanguageStyle(v)) {
                      _save(_prefs.copyWith(languageStyle: v));
                      setState(() => _status = 'Style set to $v');
                    }
                  },
                ),
              ),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty && VoiceBriefingValidator.isValidLanguageStyle(v)) {
                  _save(_prefs.copyWith(languageStyle: v));
                  setState(() => _status = 'Style set to ${v.trim()}');
                }
              },
            ),

            const SizedBox(height: 12),

            // 4. Speed & Auto-Briefing toggles
            Row(
              children: [
                const Text('Speaking speed', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const Spacer(),
                Text('${_prefs.speechRate.toStringAsFixed(2)}x', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            Slider(
              min: 0.7,
              max: 1.3,
              divisions: 12,
              value: _prefs.speechRate,
              onChanged: (v) => _save(_prefs.copyWith(speechRate: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Auto-read AI Assistant Doctor replies'),
              value: _prefs.autoSpeakAssistant,
              onChanged: (v) => _save(_prefs.copyWith(autoSpeakAssistant: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Auto-speak critical clinical alerts'),
              value: _prefs.autoSpeakCriticalAlerts,
              onChanged: (v) => _save(_prefs.copyWith(autoSpeakCriticalAlerts: v)),
            ),

            const SizedBox(height: 10),

            // 5. Live preview buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('Preview Briefing'),
                  onPressed: () async {
                    final spoken = await widget.engine.preview(_prefs, criticalAlert: false);
                    if (mounted) setState(() => _status = spoken);
                  },
                ),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: const Text('Test Critical Alert'),
                  onPressed: () async {
                    final spoken = await widget.engine.preview(_prefs, criticalAlert: true);
                    if (mounted) setState(() => _status = spoken);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.stop, size: 18),
                  label: const Text('Stop'),
                  onPressed: () async {
                    await widget.engine.stop();
                    if (mounted) setState(() => _status = 'Playback stopped.');
                  },
                ),
              ],
            ),
            if (_status != null) ...[
              const SizedBox(height: 8),
              Text(_status!, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
