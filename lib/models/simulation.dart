import 'reading.dart';

enum SimulationScenario {
  mixed,
  goldTarget,
  deepVoid,
  waterTable,
  ironDebris,
  cleanSoil,
}

extension SimulationScenarioX on SimulationScenario {
  String get arabicName {
    switch (this) {
      case SimulationScenario.mixed:
        return 'مسح مختلط (معدن + فراغ + مياه)';
      case SimulationScenario.goldTarget:
        return 'هدف ذهبي مدفون';
      case SimulationScenario.deepVoid:
        return 'مغارة / فراغ عميق';
      case SimulationScenario.waterTable:
        return 'رطوبة / مياه جوفية';
      case SimulationScenario.ironDebris:
        return 'خردة حديد سطحية';
      case SimulationScenario.cleanSoil:
        return 'تربة طبيعية متجانسة';
    }
  }

  String get subtitle {
    switch (this) {
      case SimulationScenario.mixed:
        return 'يحتوي على هدف معدني متوسط العمق مع تجويف جانبي ورطوبة';
      case SimulationScenario.goldTarget:
        return 'مقاومة منخفضة مستقرة (22-36 Ω) على عمق متوسط';
      case SimulationScenario.deepVoid:
        return 'تجمع عالي المقاومة (2200-3400 Ω) في الطبقات العميقة';
      case SimulationScenario.waterTable:
        return 'نطاق رطوبة ممتد أفقياً بين 1250 و 1750 Ω';
      case SimulationScenario.ironDebris:
        return 'شذوذ سطحي حاد (< 10 Ω) في المرحلتين 1 و 2';
      case SimulationScenario.cleanSoil:
        return 'قراءات هادئة مستقرة بين 170 و 260 Ω';
    }
  }
}

class SerialLogEntry {
  final DateTime timestamp;
  final String message;
  final bool isIncoming;
  final bool isWarning;

  const SerialLogEntry({
    required this.timestamp,
    required this.message,
    this.isIncoming = true,
    this.isWarning = false,
  });
}

class TargetCluster {
  final TargetCategory category;
  final List<Reading> points;
  final double centerX;
  final double centerZ;
  final double minValue;
  final double maxValue;
  final double avgValue;
  final MetalType dominantMetal;

  const TargetCluster({
    required this.category,
    required this.points,
    required this.centerX,
    required this.centerZ,
    required this.minValue,
    required this.maxValue,
    required this.avgValue,
    required this.dominantMetal,
  });

  String get summaryTitle {
    if (category == TargetCategory.metal) {
      return 'هدف معدني (${dominantMetal.arabicName})';
    }
    return category.arabicName;
  }
}

class SurveyStats {
  final int totalPoints;
  final int validPoints;
  final int errorPoints;
  final double minValue;
  final double maxValue;
  final double avgValue;
  final double maxDepthMeters;
  final double surveyLengthMeters;
  final int metalCount;
  final int voidCount;
  final int moistureCount;
  final int normalCount;
  final List<TargetCluster> clusters;

  const SurveyStats({
    required this.totalPoints,
    required this.validPoints,
    required this.errorPoints,
    required this.minValue,
    required this.maxValue,
    required this.avgValue,
    required this.maxDepthMeters,
    required this.surveyLengthMeters,
    required this.metalCount,
    required this.voidCount,
    required this.moistureCount,
    required this.normalCount,
    required this.clusters,
  });
}
