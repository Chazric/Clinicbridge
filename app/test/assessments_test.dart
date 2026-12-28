import 'package:clinicbridge/core/assessments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Bedside Assessments (Look · Feel · Listen) — Guide v5', () {
    test('covers all 10 systems and all 3 care settings across all 7 organ systems', () {
      for (final sys in AssessmentSystem.values) {
        final cues = cuesFor(system: sys);
        expect(cues, isNotEmpty, reason: 'Expected cues for ${sys.label}');
      }

      const organSystems = [
        AssessmentSystem.cardiovascular,
        AssessmentSystem.respiratory,
        AssessmentSystem.abdominal,
        AssessmentSystem.musculoskeletal,
        AssessmentSystem.entSwallowing,
        AssessmentSystem.neurology,
        AssessmentSystem.dermatology,
      ];
      for (final sys in organSystems) {
        expect(settingsForSystem(sys), [CareSetting.er, CareSetting.office, CareSetting.bedside]);
        for (final setting in [CareSetting.er, CareSetting.office, CareSetting.bedside]) {
          expect(
            cuesFor(system: sys, setting: setting),
            isNotEmpty,
            reason: 'Expected cues for ${sys.label} in ${setting.label}',
          );
        }
      }
      expect(coreSystemsOverview.length, 7);
    });

    test('enforces Abdomen auscultate-first exam sequence habit', () {
      final abd = examSequenceForSystem(AssessmentSystem.abdominal);
      expect(abd.isSpecialOrder, isTrue);
      expect(abd.steps[1], contains('Listen'));
      expect(abd.summary.toLowerCase(), contains('auscultate before palpating'));

      final resp = examSequenceForSystem(AssessmentSystem.respiratory);
      expect(resp.isSpecialOrder, isFalse);
      expect(resp.steps, ['1. Look (Inspect)', '2. Feel (Palpate)', '3. Listen (Auscultate)']);
    });

    test('includes all 18 targeted bedside maneuvers across Resp, Abdomen, MSK, and ENT', () {
      expect(maneuversFor(AssessmentSystem.respiratory).length, 5);
      expect(maneuversFor(AssessmentSystem.abdominal).length, 5);
      expect(maneuversFor(AssessmentSystem.musculoskeletal).length, 3);
      expect(maneuversFor(AssessmentSystem.entSwallowing).length, 5);

      expect(
        maneuversFor(AssessmentSystem.respiratory).map((m) => m.name),
        containsAll(['Tactile Fremitus', 'Egophony ("E" to "A")', 'Bronchophony', 'Whispered Pectoriloquy', 'Percussion Note Check']),
      );
      expect(
        maneuversFor(AssessmentSystem.abdominal).map((m) => m.name),
        containsAll(['Murphy Sign', 'McBurney Point', 'Rovsing Sign', 'Psoas & Obturator Signs', 'Shifting Dullness & Fluid Wave']),
      );
      expect(
        maneuversFor(AssessmentSystem.entSwallowing).map((m) => m.name),
        containsAll(['Pneumatic Otoscopy & Fluid Check', 'Timed Water Swallow Screen']),
      );
    });

    test('ER Cardiovascular includes Look, Feel, and Listen modalities plus red flags', () {
      final look = cuesFor(system: AssessmentSystem.cardiovascular, setting: CareSetting.er, modality: ExamModality.look);
      final feel = cuesFor(system: AssessmentSystem.cardiovascular, setting: CareSetting.er, modality: ExamModality.feel);
      final listen = cuesFor(system: AssessmentSystem.cardiovascular, setting: CareSetting.er, modality: ExamModality.listen);
      final redFlags = cuesFor(system: AssessmentSystem.cardiovascular, setting: CareSetting.er, redFlagsOnly: true);

      expect(look, isNotEmpty);
      expect(feel, isNotEmpty);
      expect(listen, isNotEmpty);
      expect(redFlags.length, greaterThanOrEqualTo(5));
      expect(listen.any((c) => c.clinicalMeaning.contains('Beck')), isTrue);
    });

    test('formats flagged cues, maneuver outcomes, and clinician notes for the Clinical Truth Ledger', () {
      final cues = cuesFor(system: AssessmentSystem.abdominal, setting: CareSetting.er).take(1).toList();
      final formatted = formatAssessmentLedgerEntry(
        system: AssessmentSystem.abdominal,
        setting: CareSetting.er,
        flaggedCues: cues,
        maneuverOutcomes: const {
          'man_abd_murphy': ManeuverOutcome.abnormal,
          'man_abd_ascites': ManeuverOutcome.normal,
        },
        freeNote: 'Auscultated prior to palpation',
      );
      expect(formatted, contains('Abdominal (Emergency Department)'));
      expect(formatted, contains('RED FLAG'));
      expect(formatted, contains('[Maneuver · Abnormal · RED FLAG] Murphy Sign'));
      expect(formatted, contains('[Maneuver · Normal] Shifting Dullness & Fluid Wave'));
      expect(formatted, contains('Auscultated prior to palpation'));
    });

    test('formats Influenza A Droplet Precautions & Bedside Hydration checklist for Truth Ledger', () {
      expect(dropletHydrationChecklist.length, 5);
      final entry = formatDropletHydrationLedgerEntry(
        completedIds: const {'flu_waste_bag', 'flu_spare_masks', 'flu_central_turgor'},
        delayedTurgor: true,
        airwayEarFlankConcern: true,
        note: 'Swapped damp mask, ordered IV fluids',
      );
      expect(entry, contains('Influenza A Droplet Precautions & Bedside Hydration'));
      expect(entry, contains('Delayed recoil (>=2s) — RED FLAG'));
      expect(entry, contains('Airway/ear/flank concern flagged'));
      expect(entry, contains('Checklist verified (3/5)'));
      expect(entry, contains('Swapped damp mask, ordered IV fluids'));
    });

    test('evaluates contextual BP, triggers, hold threshold, and hypertensive urgency', () {
      final low = evaluateBpContext(
        systolic: 96,
        diastolic: 60,
        heartRate: 84,
        holdSbp: 100,
        triggerIds: {'dehydration', 'post_bp_med'},
        note: 'Mild dizziness on standing',
      );
      expect(low.belowHoldThreshold, isTrue);
      expect(low.hypertensiveUrgency, isFalse);
      expect(low.advisory, contains('below documented hold parameter'));
      expect(low.formattedValue, contains('BP 96/60 mmHg'));
      expect(low.formattedValue, contains('Dehydration'));
      expect(low.formattedValue, contains('Post-BP Med'));

      final high = evaluateBpContext(
        systolic: 186,
        diastolic: 112,
        holdSbp: 100,
        triggerIds: {'pain_stress', 'steroids_nsaids'},
      );
      expect(high.belowHoldThreshold, isFalse);
      expect(high.hypertensiveUrgency, isTrue);
      expect(high.advisory, contains('Markedly elevated'));
    });
  });
}
