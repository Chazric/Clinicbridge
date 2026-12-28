import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'interpreter.dart';
import 'platform_services.dart';

/// Four clinician-selectable voice personas for ClinicBridge AI Doctor briefings & alerts.
enum VoicePersona {
  sultryFemale(
    id: 'sultry_female',
    label: 'Sexy Woman',
    shortLabel: 'Sexy Woman',
    tagline: 'Warm, smooth, velvet bedside briefing cadence',
    preferredGender: 'female',
    pitch: 0.94,
    baseRate: 0.45,
    voiceHints: ['samantha', 'karen', 'victoria', 'ava', 'zira', 'female'],
  ),
  sultryMale(
    id: 'sultry_male',
    label: 'Sexy Man',
    shortLabel: 'Sexy Man',
    tagline: 'Deep, resonant, calm clinical briefing cadence',
    preferredGender: 'male',
    pitch: 0.78,
    baseRate: 0.44,
    voiceHints: ['daniel', 'alex', 'arthur', 'david', 'male'],
  ),
  militaryTactical(
    id: 'military_tactical',
    label: 'Military Tactical',
    shortLabel: 'Military',
    tagline: 'Crisp, high-urgency tactical command sitrep',
    preferredGender: 'male',
    pitch: 0.86,
    baseRate: 0.54,
    voiceHints: ['fred', 'aaron', 'daniel', 'mark', 'male'],
  ),
  executiveNeutral(
    id: 'executive_neutral',
    label: 'Executive',
    shortLabel: 'Executive',
    tagline: 'Clear, measured, authoritative executive brief',
    preferredGender: 'neutral',
    pitch: 1.0,
    baseRate: 0.49,
    voiceHints: ['ava', 'nicky', 'samantha', 'aria'],
  );

  const VoicePersona({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.tagline,
    required this.preferredGender,
    required this.pitch,
    required this.baseRate,
    required this.voiceHints,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String tagline;
  final String preferredGender;
  final double pitch;
  final double baseRate;
  final List<String> voiceHints;

  static VoicePersona fromId(String? id) => VoicePersona.values.firstWhere(
        (p) => p.id == id || p.name == id,
        orElse: () => VoicePersona.executiveNeutral,
      );
}

enum BriefingUrgency {
  routine('Routine'),
  high('High Priority'),
  critical('Critical Alert');

  const BriefingUrgency(this.label);
  final String label;
}

class VoiceLanguageOption {
  const VoiceLanguageOption(this.code, this.label);
  final String code;
  final String label;
}

/// 22 preset languages + open free-form support for any BCP-47 locale or language name.
const List<VoiceLanguageOption> kPresetVoiceLanguages = [
  VoiceLanguageOption('en-US', 'English (US)'),
  VoiceLanguageOption('en-GB', 'English (UK)'),
  VoiceLanguageOption('en-AU', 'English (Australia)'),
  VoiceLanguageOption('es-US', 'Spanish (US / LatAm)'),
  VoiceLanguageOption('es-ES', 'Spanish (Spain)'),
  VoiceLanguageOption('fr-FR', 'French'),
  VoiceLanguageOption('de-DE', 'German'),
  VoiceLanguageOption('it-IT', 'Italian'),
  VoiceLanguageOption('pt-BR', 'Portuguese (Brazil)'),
  VoiceLanguageOption('ar-SA', 'Arabic'),
  VoiceLanguageOption('zh-CN', 'Mandarin Chinese'),
  VoiceLanguageOption('zh-HK', 'Cantonese'),
  VoiceLanguageOption('ja-JP', 'Japanese'),
  VoiceLanguageOption('ko-KR', 'Korean'),
  VoiceLanguageOption('hi-IN', 'Hindi'),
  VoiceLanguageOption('ru-RU', 'Russian'),
  VoiceLanguageOption('vi-VN', 'Vietnamese'),
  VoiceLanguageOption('tl-PH', 'Tagalog'),
  VoiceLanguageOption('ht-HT', 'Haitian Creole'),
  VoiceLanguageOption('sw-KE', 'Swahili'),
  VoiceLanguageOption('pl-PL', 'Polish'),
  VoiceLanguageOption('tr-TR', 'Turkish'),
];

/// Preset language styles / dialects / registers; users can also type any custom style.
const List<String> kPresetLanguageStyles = [
  'Standard Clinical',
  'Bedside Warm & Conversational',
  'Southern US',
  'British RP',
  'New York / Fast-Paced ER',
  'Latin American Spanish',
  'Parisian / International French',
  'Formal Academic',
  'Plain-Language Patient-Friendly',
];

class VoiceBriefingValidator {
  static final RegExp bcp47Regex = RegExp(r'^[a-zA-Z]{2,3}(?:-[a-zA-Z0-9]{2,8})*$');
  static final RegExp _disallowed = RegExp(r'[\r\n<>]');

  static bool isValidBcp47(String code) {
    final t = code.trim();
    return t.length >= 2 && t.length <= 35 && bcp47Regex.hasMatch(t);
  }

  /// Accepts any BCP-47 locale OR free-form language name (2–64 chars).
  static bool isValidLanguageChoice(String lang) {
    final t = lang.trim();
    return t.length >= 2 && t.length <= 64 && !_disallowed.hasMatch(t);
  }

  /// Accepts any language style, dialect, or register description (up to 120 chars).
  static bool isValidLanguageStyle(String style) {
    final t = style.trim();
    return t.length <= 120 && !_disallowed.hasMatch(t);
  }

  /// Extracts a 2-letter primary language subtag when possible (e.g. 'es-MX' -> 'es').
  static String primarySubtag(String language) {
    final t = language.trim().toLowerCase();
    if (bcp47Regex.hasMatch(t)) return t.split('-').first;
    final lower = t.toLowerCase();
    const map = {
      'english': 'en',
      'spanish': 'es',
      'french': 'fr',
      'german': 'de',
      'italian': 'it',
      'portuguese': 'pt',
      'arabic': 'ar',
      'chinese': 'zh',
      'mandarin': 'zh',
      'japanese': 'ja',
      'korean': 'ko',
      'hindi': 'hi',
      'russian': 'ru',
      'vietnamese': 'vi',
      'tagalog': 'tl',
      'swahili': 'sw',
      'polish': 'pl',
      'turkish': 'tr',
      'creole': 'ht',
    };
    for (final e in map.entries) {
      if (lower.contains(e.key)) return e.value;
    }
    return 'en';
  }
}

/// Persisted clinician preferences for AI Assistant Doctor voice briefings & alerts.
class VoiceBriefingPreferences {
  const VoiceBriefingPreferences({
    this.persona = VoicePersona.executiveNeutral,
    this.languageCode = 'en-US',
    this.languageStyle = 'Standard Clinical',
    this.speechRate = 1.0,
    this.autoSpeakAssistant = false,
    this.autoSpeakCriticalAlerts = true,
    this.zeroDataRetention = true,
  });

  final VoicePersona persona;
  final String languageCode;
  final String languageStyle;
  final double speechRate;
  final bool autoSpeakAssistant;
  final bool autoSpeakCriticalAlerts;
  final bool zeroDataRetention;

  String get languageDisplay {
    for (final opt in kPresetVoiceLanguages) {
      if (opt.code.toLowerCase() == languageCode.toLowerCase()) return opt.label;
    }
    return languageCode;
  }

  VoiceBriefingPreferences copyWith({
    VoicePersona? persona,
    String? languageCode,
    String? languageStyle,
    double? speechRate,
    bool? autoSpeakAssistant,
    bool? autoSpeakCriticalAlerts,
  }) =>
      VoiceBriefingPreferences(
        persona: persona ?? this.persona,
        languageCode: (languageCode != null && VoiceBriefingValidator.isValidLanguageChoice(languageCode))
            ? languageCode.trim()
            : this.languageCode,
        languageStyle: (languageStyle != null && VoiceBriefingValidator.isValidLanguageStyle(languageStyle))
            ? (languageStyle.trim().isEmpty ? 'Standard Clinical' : languageStyle.trim())
            : this.languageStyle,
        speechRate: (speechRate ?? this.speechRate).clamp(0.7, 1.3),
        autoSpeakAssistant: autoSpeakAssistant ?? this.autoSpeakAssistant,
        autoSpeakCriticalAlerts: autoSpeakCriticalAlerts ?? this.autoSpeakCriticalAlerts,
        zeroDataRetention: true,
      );

  Map<String, dynamic> toJson() => {
        'persona': persona.id,
        'language': languageCode,
        'language_style': languageStyle,
        'speech_rate': speechRate,
        'auto_speak_assistant': autoSpeakAssistant,
        'auto_speak_critical_alerts': autoSpeakCriticalAlerts,
        'zero_data_retention': true,
      };

  factory VoiceBriefingPreferences.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const VoiceBriefingPreferences();
    final lang = (j['language'] ?? j['languageCode'] ?? 'en-US').toString().trim();
    final style = (j['language_style'] ?? j['languageStyle'] ?? 'Standard Clinical').toString().trim();
    final rate = (j['speech_rate'] ?? j['speechRate'] ?? 1.0);
    return VoiceBriefingPreferences(
      persona: VoicePersona.fromId(j['persona']?.toString()),
      languageCode: VoiceBriefingValidator.isValidLanguageChoice(lang) ? lang : 'en-US',
      languageStyle: VoiceBriefingValidator.isValidLanguageStyle(style) && style.isNotEmpty
          ? style
          : 'Standard Clinical',
      speechRate: rate is num ? rate.toDouble().clamp(0.7, 1.3) : 1.0,
      autoSpeakAssistant: j['auto_speak_assistant'] == true || j['autoSpeakAssistant'] == true,
      autoSpeakCriticalAlerts: j['auto_speak_critical_alerts'] != false && j['autoSpeakCriticalAlerts'] != false,
      zeroDataRetention: true,
    );
  }
}

/// Formats clinical AI Assistant Doctor responses & alerts for natural spoken delivery
/// without ever altering clinical numbers, drug names, or safety warnings.
class VoiceBriefingFormatter {
  static String cleanForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'[*_`#]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String formatBriefing({
    required String text,
    required VoicePersona persona,
    BriefingUrgency urgency = BriefingUrgency.routine,
    String? patientContext,
    int maxChars = 900,
  }) {
    final clean = cleanForSpeech(text);
    final clipped = clean.length > maxChars ? '${clean.substring(0, maxChars)}...' : clean;
    final ctx = (patientContext != null && patientContext.trim().isNotEmpty)
        ? '${cleanForSpeech(patientContext)}. '
        : '';

    return switch (persona) {
      VoicePersona.militaryTactical => switch (urgency) {
          BriefingUrgency.critical =>
            'PRIORITY ALPHA CLINICAL ALERT. Immediate action required. $ctx$clipped End of transmission.',
          BriefingUrgency.high => 'HIGH PRIORITY SITREP. $ctx$clipped End of transmission.',
          BriefingUrgency.routine => 'TACTICAL CLINICAL BRIEFING. $ctx$clipped End of transmission.',
        },
      VoicePersona.sultryFemale => switch (urgency) {
          BriefingUrgency.critical => 'Doctor, urgent clinical alert — stay with me on this one. $ctx$clipped',
          BriefingUrgency.high => 'Doctor, here is your priority clinical update. $ctx$clipped',
          BriefingUrgency.routine => 'Doctor, here is your clinical briefing. $ctx$clipped',
        },
      VoicePersona.sultryMale => switch (urgency) {
          BriefingUrgency.critical => 'Doctor, urgent clinical alert. Let us address this right away. $ctx$clipped',
          BriefingUrgency.high => 'Doctor, priority update for your review. $ctx$clipped',
          BriefingUrgency.routine => 'Doctor, your clinical briefing is ready. $ctx$clipped',
        },
      VoicePersona.executiveNeutral => switch (urgency) {
          BriefingUrgency.critical => 'Critical clinical alert. $ctx$clipped',
          BriefingUrgency.high => 'High-priority clinical briefing. $ctx$clipped',
          BriefingUrgency.routine => 'Executive clinical briefing. $ctx$clipped',
        },
    };
  }

  static String sampleText({required bool criticalAlert}) => criticalAlert
      ? 'Patient eGFR dropped to 34 with metformin and ibuprofen active. Renal safety review and potassium check recommended immediately.'
      : 'All morning medication reconciliations are complete. One renal dosing review and two follow-up lab checks remain open for your approval.';
}

/// On-device multilingual TTS & translation engine for AI Assistant Doctor briefings.
class VoiceBriefingEngine extends ChangeNotifier {
  VoiceBriefingEngine({FlutterTts? tts, TranslationService? translator})
      : _tts = tts ?? FlutterTts(),
        _translator = translator ?? OnDeviceTranslation() {
    _bindCallbacks();
  }

  final FlutterTts _tts;
  final TranslationService _translator;
  bool _speaking = false;
  String? _lastSpokenScript;

  bool get isSpeaking => _speaking;
  String? get lastSpokenScript => _lastSpokenScript;

  void _bindCallbacks() {
    try {
      _tts.setStartHandler(() {
        _speaking = true;
        notifyListeners();
      });
      _tts.setCompletionHandler(() {
        _speaking = false;
        notifyListeners();
      });
      _tts.setCancelHandler(() {
        _speaking = false;
        notifyListeners();
      });
      _tts.setErrorHandler((_) {
        _speaking = false;
        notifyListeners();
      });
    } catch (_) {
      // Headless / test environment without platform TTS channel.
    }
  }

  Future<void> _selectBestVoice(VoicePersona persona, String languageCode) async {
    try {
      final rawVoices = await _tts.getVoices;
      if (rawVoices is! List) return;
      final primary = VoiceBriefingValidator.primarySubtag(languageCode);
      Map<String, String>? best;
      int bestScore = -1;
      for (final item in rawVoices) {
        if (item is! Map) continue;
        final name = (item['name'] ?? '').toString();
        final locale = (item['locale'] ?? '').toString();
        if (name.isEmpty || locale.isEmpty) continue;
        final locLower = locale.toLowerCase();
        final nameLower = name.toLowerCase();
        int score = 0;
        if (locLower == languageCode.toLowerCase()) {
          score += 50;
        } else if (locLower.startsWith('$primary-') || locLower == primary) {
          score += 30;
        } else {
          continue;
        }
        for (final hint in persona.voiceHints) {
          if (nameLower.contains(hint)) {
            score += 20;
            break;
          }
        }
        if (nameLower.contains('enhanced') || nameLower.contains('premium')) {
          score += 10;
        }
        if (score > bestScore) {
          bestScore = score;
          best = {'name': name, 'locale': locale};
        }
      }
      if (best != null) {
        await _tts.setVoice(best);
      }
    } catch (_) {
      // Platform voice enumeration unavailable; language + pitch + rate still apply.
    }
  }

  /// Speaks a clinical briefing or alert using the clinician's chosen persona, language, and style.
  Future<String> speakBriefing({
    required String text,
    required VoiceBriefingPreferences prefs,
    BriefingUrgency urgency = BriefingUrgency.routine,
    String? patientContext,
  }) async {
    String script = VoiceBriefingFormatter.formatBriefing(
      text: text,
      persona: prefs.persona,
      urgency: urgency,
      patientContext: patientContext,
    );

    final targetPrimary = VoiceBriefingValidator.primarySubtag(prefs.languageCode);
    if (targetPrimary != 'en' && OnDeviceTranslation.supports(targetPrimary)) {
      try {
        script = await _translator.translate(script, from: 'en', to: targetPrimary);
      } catch (_) {
        // Offline or model not yet downloaded — speak original text in target TTS locale.
      }
    }

    _lastSpokenScript = script;
    try {
      await _tts.stop();
      final ttsLocale = VoiceBriefingValidator.isValidBcp47(prefs.languageCode)
          ? prefs.languageCode
          : targetPrimary;
      await _tts.setLanguage(ttsLocale);
      await _tts.setPitch(prefs.persona.pitch);
      await _tts.setSpeechRate((prefs.persona.baseRate * prefs.speechRate).clamp(0.25, 0.95));
      await _selectBestVoice(prefs.persona, ttsLocale);
      _speaking = true;
      notifyListeners();
      await _tts.speak(script);
    } catch (_) {
      _speaking = false;
      notifyListeners();
    }
    return script;
  }

  Future<String> preview(VoiceBriefingPreferences prefs, {bool criticalAlert = false}) {
    return speakBriefing(
      text: VoiceBriefingFormatter.sampleText(criticalAlert: criticalAlert),
      prefs: prefs,
      urgency: criticalAlert ? BriefingUrgency.critical : BriefingUrgency.routine,
    );
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _speaking = false;
    notifyListeners();
  }
}
