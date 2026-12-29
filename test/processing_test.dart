import 'package:flutter_test/flutter_test.dart';
import 'package:geophysic_pro/models/reading.dart';
import 'package:geophysic_pro/models/simulation.dart';
import 'package:geophysic_pro/services/arduino_simulator.dart';
import 'package:geophysic_pro/services/file_io_service.dart';
import 'package:geophysic_pro/services/processing.dart';

void main() {
  group('GeophysicalProcessor', () {
    test('calculates true depth without double-multiplying spacing', () {
      final raw = createGridFromValues(List.filled(28, 200.0));
      const spacing = 1.2;
      const settings = SoilSettings(type: SoilType.normal);

      final processed = GeophysicalProcessor.processAll(raw, settings, spacing);
      expect(processed.length, 28);

      final stage1 = processed.firstWhere((r) => r.stage == 1 && r.point == 0);
      final stage7 = processed.firstWhere((r) => r.stage == 7 && r.point == 0);

      expect(stage1.z, closeTo(1 * spacing * 0.6, 0.001));
      expect(stage7.z, closeTo(7 * spacing * 0.6, 0.001));
      expect(stage7.interpretation!.depthMeters, closeTo(stage7.z, 0.001));
      expect(stage7.interpretation!.depthLabel, '5.04 م');
    });

    test('applies rock soil thresholds distinctly from normal soil', () {
      final rockSettings = const SoilSettings().applySoilTypeDefaults(SoilType.rock);
      expect(rockSettings.metalThreshold, 60);
      expect(rockSettings.voidThreshold, 3000);

      final voidInterp = GeophysicalProcessor.interpret(2500, rockSettings, 2.4);
      expect(voidInterp.type, TargetCategory.moisture);

      final deepVoidInterp = GeophysicalProcessor.interpret(3200, rockSettings, 2.4);
      expect(deepVoidInterp.type, TargetCategory.voidSpace);
    });

    test('plateau rendering does not mutate input list elements', () {
      final vals = List.filled(28, 200.0);
      vals[0] = 20;
      vals[1] = 24;
      vals[7] = 22;
      final input = GeophysicalProcessor.calculatePseudosectionCoords(
        createGridFromValues(vals),
        1.0,
      );
      final snapshot0 = input[0].value;
      const settings = SoilSettings(type: SoilType.normal, plateauRendering: true);

      GeophysicalProcessor.applyPlateauRendering(input, settings);
      expect(input[0].value, snapshot0);
    });

    test('detects clusters and prioritizes metal targets', () {
      final sim = ArduinoSimulatorService(seed: 42);
      final vals = sim.generateScenarioValues(SimulationScenario.mixed, noisePercent: 0.0);
      final settings = const SoilSettings(type: SoilType.normal);
      final processed = GeophysicalProcessor.processAll(
        createGridFromValues(vals),
        settings,
        1.0,
      );
      final stats = GeophysicalProcessor.computeStats(processed, 1.0);

      expect(stats.metalCount, greaterThan(0));
      expect(stats.voidCount, greaterThan(0));
      expect(stats.clusters, isNotEmpty);
      expect(stats.clusters.first.category, TargetCategory.metal);
    });
  });

  group('FileIoService & ArduinoSimulator', () {
    test('parses raw CSV serial frames into 28 values', () {
      final sim = ArduinoSimulatorService(seed: 7);
      final generated = sim.generateScenarioValues(SimulationScenario.goldTarget);
      final frame = sim.formatCsvFrame(generated);
      final parsed = sim.parseSerialFrame(frame);

      expect(parsed.length, 28);
      expect(parsed.first, closeTo(generated.first, 0.1));
    });

    test('parses RES2DINV .dat content', () {
      final lines = List.generate(28, (i) => '$i 1.0 ${150 + i * 2.5}').join('\n');
      final res = FileIoService.parseImportContent(lines, 'survey.dat');
      expect(res.formatLabel, 'RES2DINV (.dat)');
      expect(res.values.length, 28);
      expect(res.values.first, 150.0);
    });
  });
}
