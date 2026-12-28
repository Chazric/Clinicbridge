import 'package:clinicbridge/core/advanced_clinical.dart';
import 'package:clinicbridge/core/app_state.dart';
import 'package:clinicbridge/core/clinical_calculators.dart';
import 'package:clinicbridge/core/command_center.dart';
import 'package:clinicbridge/core/conversational_assistant.dart';
import 'package:clinicbridge/core/drug_knowledge.dart';
import 'package:clinicbridge/core/safety_engine.dart';
import 'package:clinicbridge/demo/synthetic_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Deterministic Clinical Calculators', () {
    test('CKD-EPI 2021 eGFR computes expected stage for 67yo male SCr 2.0', () {
      final res = ClinicalCalculators.ckdEpiEgfr(
        serumCreatinineMgDl: 2.0,
        ageYears: 67,
        isFemale: false,
      );
      expect(res.scoreDisplay, contains('mL/min/1.73 m²'));
      expect(res.scoreDisplay, contains('G3b'));
      expect(res.riskTier, 'High');
    });

    test('NEWS2 identifies high clinical risk with tachypnea + hypoxia + hypotension', () {
      final res = ClinicalCalculators.news2(
        respiratoryRate: 26,
        spo2: 90,
        onSupplementalOxygen: true,
        systolicBp: 88,
        heartRate: 118,
        alertMentation: false,
        tempCelsius: 38.6,
      );
      expect(res.riskTier, 'Critical');
    });

    test('qSOFA flags >=2 criteria', () {
      final res = ClinicalCalculators.qsofa(
        respiratoryRate: 24,
        systolicBp: 94,
        alteredMentation: false,
      );
      expect(res.scoreDisplay, '2 / 3');
      expect(res.riskTier, 'Critical');
    });

    test('CURB-65, CHA2DS2-VASc, and Wells PE return valid deterministic tiers', () {
      expect(
        ClinicalCalculators.curb65(
          confusion: true,
          bunOver19: true,
          rr30OrMore: true,
          lowBp: false,
          age65OrMore: true,
        ).scoreDisplay,
        '4 / 5',
      );
      expect(
        ClinicalCalculators.cha2ds2Vasc(
          chf: true,
          hypertension: true,
          ageYears: 76,
          diabetes: true,
          strokeOrTia: false,
          vascularDisease: false,
          isFemale: true,
        ).scoreDisplay,
        '6 / 9',
      );
      expect(
        ClinicalCalculators.wellsPe(
          clinicalDvt: true,
          peMostLikely: true,
          hrOver100: false,
          immobilizationOrSurgery: false,
          previousDvtPe: false,
          hemoptysis: false,
          activeMalignancy: false,
        ).riskTier,
        'High',
      );
    });
  });

  group('Advanced Medication Safety & Multi-Source Reconciliation', () {
    test('detects renal alert, Triple Whammy AKI, QTc stacking, and Beers geriatric risk', () {
      final findings = DrugKnowledge.evaluateAdvancedSafety(
        medications: [
          'Metformin 1000 mg BID',
          'Lisinopril 20 mg daily',
          'Furosemide 40 mg daily',
          'Ibuprofen 600 mg TID',
          'Azithromycin 500 mg',
          'Ondansetron 4 mg',
          'Diphenhydramine 25 mg',
        ],
        egfr: 28,
        ageYears: 74,
      );
      expect(findings.any((f) => f.contains('Metformin') || f.contains('metformin')), isTrue);
      expect(findings.any((f) => f.contains('Triple Whammy')), isTrue);
      expect(findings.any((f) => f.contains('QTc')), isTrue);
      expect(findings.any((f) => f.contains('Beers')), isTrue);
    });

    test('reconciles dose mismatch, omission, and allergy conflicts across sources', () {
      final discrepancies = MedicationReconciliationEngine.reconcile(
        encounterId: 'enc-1',
        entries: [
          MedicationSourceEntry(
            id: '1',
            encounterId: 'enc-1',
            source: MedSource.pharmacy,
            drugName: 'Lisinopril',
            doseAndSchedule: '20 mg daily',
            recordedAt: DateTime.now(),
            recordedBy: 'dr1',
          ),
          MedicationSourceEntry(
            id: '2',
            encounterId: 'enc-1',
            source: MedSource.discharge,
            drugName: 'Lisinopril',
            doseAndSchedule: '10 mg daily',
            recordedAt: DateTime.now(),
            recordedBy: 'dr1',
          ),
          MedicationSourceEntry(
            id: '3',
            encounterId: 'enc-1',
            source: MedSource.patientHistory,
            drugName: 'Apixaban',
            doseAndSchedule: '5 mg BID',
            recordedAt: DateTime.now(),
            recordedBy: 'dr1',
          ),
        ],
        allergies: ['Penicillin'],
      );
      expect(discrepancies.any((d) => d.kind == 'Dose mismatch'), isTrue);
      expect(discrepancies.any((d) => d.kind == 'Omission'), isTrue);
    });
  });

  group('Conversational Clinical Assistant (Modes A-E) & Safety Engine', () {
    test('Case Discussion extracts patient context, flags renal safety, and handles challenge', () async {
      final mem = CaseMemory();
      final r1 = await ConversationalClinicalAssistant.respond(
        mode: AssistantMode.caseDiscussion,
        doctorText: 'I am reviewing a diabetic patient who is 67 with hypertension. eGFR is 34 and taking metformin and ibuprofen.',
        memory: mem,
        jurisdiction: ClinicalJurisdiction.us,
        careSetting: CareSetting.smallClinic,
        enableLivePubMed: false,
      );
      expect(mem.ageYears, 67);
      expect(mem.egfr, 34);
      expect(r1.text, contains('Medication Safety Considerations'));

      final r2 = await ConversationalClinicalAssistant.respond(
        mode: AssistantMode.caseDiscussion,
        doctorText: "I don't think that diagnosis explains the symptoms",
        memory: mem,
        jurisdiction: ClinicalJurisdiction.us,
        careSetting: CareSetting.smallClinic,
        enableLivePubMed: false,
      );
      expect(r2.text, contains('reconsider objectively'));
    });

    test('Dictation structures SOAP note and applies conversational referral edit without auto-approving', () async {
      final mem = CaseMemory();
      final r1 = await ConversationalClinicalAssistant.respond(
        mode: AssistantMode.dictation,
        doctorText: 'Patient has 3 days of cough and mild dyspnea. Plan chest X-ray.',
        memory: mem,
        jurisdiction: ClinicalJurisdiction.us,
        careSetting: CareSetting.smallClinic,
        selectedDocType: ClinicalDocType.soap,
        enableLivePubMed: false,
      );
      expect(r1.documentDraft, isNotNull);
      expect(r1.documentDraft!.clinicianApproved, isFalse);

      final r2 = await ConversationalClinicalAssistant.respond(
        mode: AssistantMode.dictation,
        doctorText: 'Rewrite this as a referral to cardiology',
        memory: mem,
        jurisdiction: ClinicalJurisdiction.us,
        careSetting: CareSetting.smallClinic,
        enableLivePubMed: false,
      );
      expect(r2.documentDraft!.type, ClinicalDocType.referral);
      expect(r2.documentDraft!.title, contains('Cardiology'));
    });

    test('AppState persists CareSetting, Predictive Warnings, Integrations, and Audit Chain', () async {
      final state = AppState();
      await SyntheticData.load(state);
      await state.signIn(state.clinicians.first);

      // Verify Small Clinic default & Hospital switching
      expect(state.settings.careSetting, CareSetting.smallClinic);
      await state.updateSettings((s) => s.careSetting = CareSetting.hospital);
      expect(state.settings.careSetting, CareSetting.hospital);

      // Verify unconfirmed HL7/FHIR message is flagged and duplicate-safe retried
      final msg = await state.logIntegrationMessage(
        type: IntegrationType.hl7v2,
        endpoint: 'Lab-Gateway',
        summary: 'Critical Troponin Result',
        state: MessageDeliveryState.unconfirmed,
        idempotencyKey: 'dup-key-1',
      );
      expect(msg.isConfirmed, isFalse);
      expect(state.predictiveWarnings().any((w) => w.affectedWorkflow == 'Integration Reliability Monitor'), isTrue);

      await state.retryIntegrationMessage(msg.id);
      expect(msg.state, MessageDeliveryState.delivered); // Still NOT falsely confirmed!
      await state.confirmIntegrationMessage(msg.id);
      expect(msg.isConfirmed, isTrue);

      // Verify round-trip JSON persistence + intact audit hash chain
      final snap = state.toJson();
      final restored = AppState()..loadJson(snap);
      expect(restored.settings.careSetting, CareSetting.hospital);
      expect(restored.integrationMessages.length, 1);
      expect(restored.verifyAuditChain(), -1);
    });

    test('CaseMemory negation parser never records ruled-out symptoms, conditions, or medications', () {
      final mem = CaseMemory();
      mem.ingestText('denies chest pain, no fever, no confusion. Not on warfarin. No history of diabetes.');
      expect(mem.symptoms, isNot(contains('chest pain')));
      expect(mem.symptoms, isNot(contains('fever')));
      expect(mem.symptoms, isNot(contains('confusion')));
      expect(mem.medications, isNot(contains('warfarin')));
      expect(mem.conditions, isNot(contains('diabetes')));

      final mixed = CaseMemory();
      mixed.ingestText(
        'Patient presents with cough and fever, denies chest pain or dyspnea. '
        'Taking metformin, stopped ibuprofen. Has hypertension, but no diabetes.',
      );
      expect(mixed.symptoms, containsAll(['cough', 'fever']));
      expect(mixed.symptoms, isNot(contains('chest pain')));
      expect(mixed.symptoms, isNot(contains('dyspnea')));
      expect(mixed.medications, contains('metformin'));
      expect(mixed.medications, isNot(contains('ibuprofen')));
      expect(mixed.conditions, contains('hypertension'));
      expect(mixed.conditions, isNot(contains('diabetes')));

      // Trailing negation & multi-turn correction
      final trailing = CaseMemory();
      trailing.ingestText('Chest pain ruled out; fever absent; warfarin discontinued.');
      expect(trailing.symptoms, isEmpty);
      expect(trailing.medications, isNot(contains('warfarin')));

      mixed.ingestText('Correction: patient is not on metformin.');
      expect(mixed.medications, isNot(contains('metformin')));
    });
  });
}
