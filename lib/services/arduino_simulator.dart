import 'dart:math' as math;
import '../models/simulation.dart';

/// Generates realistic 28-point Arduino resistivity frames for field simulation & testing.
class ArduinoSimulatorService {
  final math.Random _rng;

  ArduinoSimulatorService({int? seed}) : _rng = math.Random(seed);

  /// Generates a complete 28-value resistance array (in Ohms) for a given scenario.
  List<double> generateScenarioValues(
    SimulationScenario scenario, {
    double noisePercent = 0.06,
  }) {
    final base = _baseValuesForScenario(scenario);
    return base.map((v) {
      final jitter = (_rng.nextDouble() * 2 - 1) * noisePercent * v;
      final out = (v + jitter).clamp(2.0, 4800.0);
      return double.parse(out.toStringAsFixed(1));
    }).toList();
  }

  /// Formats 28 readings as an Arduino CSV serial frame.
  String formatCsvFrame(List<double> values) {
    return values.map((v) => v.toStringAsFixed(1)).join(',');
  }

  /// Parses an incoming Arduino serial CSV/space-separated frame into numeric readings.
  List<double> parseSerialFrame(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return [];
    final tokens = cleaned.split(RegExp(r'[,;\s]+'));
    final values = <double>[];
    for (final token in tokens) {
      final v = double.tryParse(token.trim());
      if (v != null && v.isFinite) {
        values.add(v);
      }
    }
    return values;
  }

  List<double> _baseValuesForScenario(SimulationScenario scenario) {
    // Index layout (28 points):
    // Stage 1 (7 pts): 0..6
    // Stage 2 (6 pts): 7..12
    // Stage 3 (5 pts): 13..17
    // Stage 4 (4 pts): 18..21
    // Stage 5 (3 pts): 22..24
    // Stage 6 (2 pts): 25..26
    // Stage 7 (1 pt):  27
    switch (scenario) {
      case SimulationScenario.mixed:
        return [
          // Stage 1: mostly normal, slight moisture edge
          210, 195, 180, 165, 220, 240, 260,
          // Stage 2: moisture + edge of gold target
          190, 140, 34, 175, 1320, 290,
          // Stage 3: strong gold cluster + void nearby
          205, 26, 29, 1480, 2380,
          // Stage 4: continuation + void
          230, 31, 2510, 2690,
          // Stage 5: deeper normal + void edge
          255, 1360, 2280,
          // Stage 6: normal deep bedrock
          310, 360,
          // Stage 7: deep stable rock
          420,
        ];

      case SimulationScenario.goldTarget:
        return [
          225, 218, 204, 195, 208, 220, 232,
          215, 185, 36, 31, 178, 224,
          205, 24, 27, 29, 198,
          230, 33, 28, 210,
          260, 245, 255,
          305, 315,
          360,
        ];

      case SimulationScenario.deepVoid:
        return [
          240, 255, 270, 265, 250, 242, 235,
          260, 290, 340, 355, 285, 255,
          310, 1380, 2180, 1420, 300,
          380, 2480, 3150, 2590,
          490, 2980, 3340,
          620, 2720,
          2410,
        ];

      case SimulationScenario.waterTable:
        return [
          210, 220, 205, 198, 212, 226, 215,
          235, 1240, 1380, 1410, 1290, 240,
          1310, 1520, 1690, 1580, 1360,
          1440, 1720, 1660, 1490,
          1340, 1480, 1310,
          480, 520,
          440,
        ];

      case SimulationScenario.ironDebris:
        return [
          220, 8, 6.5, 9, 215, 19, 230,
          240, 14, 7.2, 205, 225, 245,
          250, 185, 210, 230, 260,
          280, 275, 295, 305,
          320, 340, 335,
          380, 395,
          430,
        ];

      case SimulationScenario.cleanSoil:
        return [
          195, 204, 212, 208, 198, 215, 220,
          210, 222, 218, 225, 214, 209,
          228, 234, 230, 240, 232,
          245, 252, 248, 255,
          265, 270, 262,
          285, 292,
          310,
        ];
    }
  }
}
