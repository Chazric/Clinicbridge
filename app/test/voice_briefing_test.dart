import 'package:clinicbridge/core/app_state.dart';
import 'package:clinicbridge/core/voice_briefing.dart';
import 'package:clinicbridge/demo/synthetic_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Multilingual Voice Briefing & Alert System', () {
    test('exposes all 4 personas with expected ids and labels', () {
      expect(
        VoicePersona.values.map((p) => p.id).toList(),
        ['sultry_female', 'sultry_male', 'military_tactical', 'executive_neutral'],
      );
      expect(
        VoicePersona.values.map((p) => p.label).toList(),
        ['Sexy Woman', 'Sexy Man', 'Military Tactical', 'Executive'],
      );
      expect(VoicePersona.fromId('sultry_female'), VoicePersona.sultryFemale);
      expect(VoicePersona.fromId('unknown'), VoicePersona.executiveNeutral);
    });

    test('accepts any language (BCP-47 or custom) and any language style', () {
      expect(VoiceBriefingValidator.isValidBcp47('en-US'), isTrue);
      expect(VoiceBriefingValidator.isValidBcp47('es-MX'), isTrue);
      expect(VoiceBriefingValidator.isValidBcp47('fr-CA'), isTrue);
      expect(VoiceBriefingValidator.isValidLanguageChoice('Cajun French'), isTrue);
      expect(VoiceBriefingValidator.isValidLanguageChoice('Yoruba'), isTrue);
      expect(VoiceBriefingValidator.isValidLanguageChoice('x'), isFalse);
      expect(VoiceBriefingValidator.isValidLanguageStyle('Warm South Carolina Bedside'), isTrue);
      expect(VoiceBriefingValidator.isValidLanguageStyle('Fast-paced ER Tactical'), isTrue);
      expect(VoiceBriefingValidator.primarySubtag('es-MX'), 'es');
      expect(VoiceBriefingValidator.primarySubtag('Cajun French'), 'fr');
    });

    test('formats clinical briefings & critical alerts per persona without altering numbers', () {
      const clinical = 'Patient eGFR 34 with **metformin** 1000 mg and ibuprofen.';

      final mil = VoiceBriefingFormatter.formatBriefing(
        text: clinical,
        persona: VoicePersona.militaryTactical,
        urgency: BriefingUrgency.critical,
      );
      expect(mil, contains('PRIORITY ALPHA CLINICAL ALERT'));
      expect(mil, contains('eGFR 34'));
      expect(mil, contains('1000 mg'));
      expect(mil, endsWith('End of transmission.'));

      final woman = VoiceBriefingFormatter.formatBriefing(
        text: clinical,
        persona: VoicePersona.sultryFemale,
        urgency: BriefingUrgency.routine,
      );
      expect(woman, startsWith('Doctor, here is your clinical briefing.'));
      expect(woman, contains('metformin'));

      final man = VoiceBriefingFormatter.formatBriefing(
        text: clinical,
        persona: VoicePersona.sultryMale,
        urgency: BriefingUrgency.high,
      );
      expect(man, startsWith('Doctor, priority update for your review.'));

      final exec = VoiceBriefingFormatter.formatBriefing(
        text: clinical,
        persona: VoicePersona.executiveNeutral,
        urgency: BriefingUrgency.critical,
      );
      expect(exec, startsWith('Critical clinical alert.'));
    });

    test('VoiceBriefingPreferences survives AppState JSON round trip', () async {
      final state = AppState();
      await SyntheticData.load(state);
      await state.updateSettings(
        (s) => s.voiceBriefing = const VoiceBriefingPreferences(
          persona: VoicePersona.sultryFemale,
          languageCode: 'fr-CA',
          languageStyle: 'Warm Québécois Bedside',
          speechRate: 0.95,
          autoSpeakAssistant: true,
          autoSpeakCriticalAlerts: true,
        ),
      );

      final restored = AppState()..loadJson(state.toJson());
      final vp = restored.settings.voiceBriefing;
      expect(vp.persona, VoicePersona.sultryFemale);
      expect(vp.languageCode, 'fr-CA');
      expect(vp.languageStyle, 'Warm Québécois Bedside');
      expect(vp.speechRate, 0.95);
      expect(vp.autoSpeakAssistant, isTrue);
      expect(vp.autoSpeakCriticalAlerts, isTrue);
      expect(vp.zeroDataRetention, isTrue);
    });
  });
}
