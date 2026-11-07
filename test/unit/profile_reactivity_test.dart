import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/data/repositories/profile_repository.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/platform/storage_adapter_stub.dart';

void main() {
  group('Profile Reactivity & Multi-Profile CRUD Tests', () {
    test('ProfileRepository CRUD works seamlessly with InMemoryStorage', () async {
      final repo = ProfileRepository(storage: InMemoryStorageAdapter());
      await repo.initialize();

      // Pre-seeded with default profile
      expect(repo.profiles.length, 1);
      final defaultProfile = repo.activeProfile;
      expect(defaultProfile.weightKg, 91.0);
      expect(defaultProfile.heightCm, 172.0);
      expect(defaultProfile.effectiveLegLengthM, 0.80);
      expect(defaultProfile.sensorTier, SensorPlacementTier.tier1PelvicCoM);

      // Create new profile
      final newProfile = defaultProfile.copyWith(
        id: 'runner-lightweight',
        name: 'Lightweight Runner',
        weightKg: 62.0,
      );
      await repo.createProfile(newProfile);
      expect(repo.profiles.length, 2);
      expect(repo.activeProfile.id, 'runner-lightweight');

      // Duplicate profile
      final duplicated = await repo.duplicateProfile('runner-lightweight');
      expect(duplicated, isNotNull);
      expect(repo.profiles.length, 3);
      expect(duplicated!.name, contains('(Copy)'));

      // Delete profile
      final deleted = await repo.deleteProfile('runner-lightweight');
      expect(deleted, isTrue);
      expect(repo.profiles.length, 2);

      // Cannot delete the last remaining profile if only 1 exists
      await repo.deleteProfile(duplicated.id);
      expect(repo.profiles.length, 1);
      final deleteLast = await repo.deleteProfile(defaultProfile.id);
      expect(deleteLast, isFalse);
      expect(repo.profiles.length, 1);
    });

    test('Reactivity: Switching profile from 91kg to 70kg recomputes metrics instantaneously without re-parsing FIT bytes', () {
      final zipBytes = File('test/fixtures/24915433799.zip').readAsBytesSync();
      const ingestor = ActivityIngestor();
      const analyzer = ActivityAnalyzer();

      // Ingest once
      final rawActivity = ingestor.ingestBytes(zipBytes, fileName: '24915433799.zip');

      final profile91 = RunnerProfile.defaultReferenceProfile(); // 91 kg
      final profile70 = profile91.copyWith(id: 'p70', name: '70kg Runner', weightKg: 70.0);

      // Analyze with 91 kg
      final stopwatch = Stopwatch()..start();
      final analyzed91 = analyzer.analyze(rawActivity, profile91);

      // Re-analyze with 70 kg
      stopwatch.reset();
      final analyzed70 = analyzer.analyze(rawActivity, profile70);
      final elapsed70Ms = stopwatch.elapsedMilliseconds;

      // Re-calculation should execute instantaneously (< 1 second even in virtualized Docker test container)
      expect(elapsed70Ms, lessThan(1000), reason: 'Re-analysis must execute instantaneously');

      // Absolute metrics scale proportionally
      const ratio = 70.0 / 91.0;
      expect(analyzed70.peakForceN!, closeTo(analyzed91.peakForceN! * ratio, 1.0));
      expect(analyzed70.legStiffnessKNm!, closeTo(analyzed91.legStiffnessKNm! * ratio, 0.5));
      expect(analyzed70.verticalStiffnessKNm!, closeTo(analyzed91.verticalStiffnessKNm! * ratio, 0.5));

      // Mass-normalized stiffness must remain invariant
      expect(analyzed70.massNormalizedLegStiffness!, closeTo(analyzed91.massNormalizedLegStiffness!, 0.001));
      expect(analyzed70.massNormalizedVerticalStiffness!, closeTo(analyzed91.massNormalizedVerticalStiffness!, 0.001));
    });
  });
}
