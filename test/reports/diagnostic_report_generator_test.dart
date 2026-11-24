import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

import 'package:run_analyzer/data/fit/activity_ingestor.dart';
import 'package:run_analyzer/domain/models/runner_profile.dart';
import 'package:run_analyzer/domain/services/activity_analyzer.dart';
import 'package:run_analyzer/domain/services/diagnostic_exporter.dart';

void main() {
  test('Generates diagnostic-report.json and diagnostic-report.md from 24915433799.zip', () {
    final zipFile = File('test/fixtures/24915433799.zip');
    expect(zipFile.existsSync(), isTrue);
    final bytes = zipFile.readAsBytesSync();

    const ingestor = ActivityIngestor();
    const analyzer = ActivityAnalyzer();
    const exporter = DiagnosticExporter();

    // Default Reference Runner Profile: 91 kg, 172 cm, L0 = 80 cm
    final profile = RunnerProfile.defaultReferenceProfile();

    final rawActivity = ingestor.ingestBytes(bytes, fileName: '24915433799.zip');
    final analyzed = analyzer.analyze(rawActivity, profile);

    final jsonStr = exporter.toJson(analyzed);
    final mdStr = exporter.toMarkdown(analyzed);

    final outputDir = Directory('docs/04-reviews/screenshots');
    if (!outputDir.existsSync()) {
      outputDir.createSync(recursive: true);
    }

    final jsonFile = File('docs/04-reviews/screenshots/diagnostic-report.json');
    jsonFile.writeAsStringSync(jsonStr);

    final mdFile = File('docs/04-reviews/screenshots/diagnostic-report.md');
    mdFile.writeAsStringSync(mdStr);

    expect(jsonFile.existsSync(), isTrue);
    expect(mdFile.existsSync(), isTrue);

    expect(jsonFile.lengthSync(), greaterThan(1000));
    expect(mdFile.lengthSync(), greaterThan(1000));

    // Verify key report elements are populated
    expect(mdStr, contains('24915433799'));
    expect(mdStr, contains('Default Runner (Epix 2 Pro + HRM-200 + RD Pod)'));
    expect(mdStr, contains('Overall Biomechanical Health'));
    expect(mdStr, contains('Morin (2005)'));
    expect(mdStr, contains('Auto 1 km Splits Table'));
    expect(mdStr, contains('Garmin Running Dynamics Pod (Waist CoM Tier 1)'));
    expect(mdStr, contains('Garmin HRM-200 Chest Strap'));
    expect(mdStr, contains('Garmin Epix 2 Pro'));
    expect(mdStr, contains('Long Endurance Run (LL)'));
    expect(jsonStr, contains('metricStatusZones'));
    expect(jsonStr, contains('sessionRunType'));
    expect(jsonStr, contains('longRun'));
  });
}
