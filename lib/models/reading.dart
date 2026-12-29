import 'package:material_ui/material_ui.dart';

enum SoilType { clay, normal, sand, rock }

extension SoilTypeX on SoilType {
  String get arabicName {
    switch (this) {
      case SoilType.clay:
        return 'تربة طينية';
      case SoilType.normal:
        return 'تربة حمراء / عادية';
      case SoilType.sand:
        return 'تربة رملية';
      case SoilType.rock:
        return 'تربة صخرية';
    }
  }

  String get shortName {
    switch (this) {
      case SoilType.clay:
        return 'طينية';
      case SoilType.normal:
        return 'عادية';
      case SoilType.sand:
        return 'رملية';
      case SoilType.rock:
        return 'صخرية';
    }
  }

  String get description {
    switch (this) {
      case SoilType.clay:
        return 'موصلية عالية؛ يتم خفض حد المعدن إلى 15 Ω لمنع الإنذارات الكاذبة.';
      case SoilType.normal:
        return 'توازن قياسي بين المقاومات؛ مناسب لمعظم الأراضي الزراعية والسهلية.';
      case SoilType.sand:
        return 'مقاومة عالية طبيعياً؛ يبدأ الفراغ من 2500 Ω والرطوبة من 1500 Ω.';
      case SoilType.rock:
        return 'مقاومة مرتفعة للطبقات الصخرية؛ يبدأ الفراغ من 3000 Ω والمعدن أقل من 60 Ω.';
    }
  }

  double get defaultMetalThreshold {
    switch (this) {
      case SoilType.clay:
        return 15;
      case SoilType.normal:
        return 40;
      case SoilType.sand:
        return 50;
      case SoilType.rock:
        return 60;
    }
  }

  double get defaultMoistureThreshold {
    switch (this) {
      case SoilType.clay:
        return 700;
      case SoilType.normal:
        return 1200;
      case SoilType.sand:
        return 1500;
      case SoilType.rock:
        return 1800;
    }
  }

  double get defaultVoidThreshold {
    switch (this) {
      case SoilType.clay:
        return 1000;
      case SoilType.normal:
        return 2000;
      case SoilType.sand:
        return 2500;
      case SoilType.rock:
        return 3000;
    }
  }

  static SoilType fromString(String? value) {
    return SoilType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SoilType.normal,
    );
  }
}

enum MetalType { gold, silver, iron, none }

extension MetalTypeX on MetalType {
  String get arabicName {
    switch (this) {
      case MetalType.gold:
        return 'ذهب / نحاس';
      case MetalType.silver:
        return 'فضة / معدن نفيس';
      case MetalType.iron:
        return 'حديد / هدف صلب';
      case MetalType.none:
        return 'لا يوجد';
    }
  }

  String get symbol {
    switch (this) {
      case MetalType.gold:
        return 'Au';
      case MetalType.silver:
        return 'Ag';
      case MetalType.iron:
        return 'Fe';
      case MetalType.none:
        return '';
    }
  }

  static MetalType fromString(String? value) {
    return MetalType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MetalType.none,
    );
  }
}

enum TargetCategory { metal, voidSpace, moisture, normal, error }

extension TargetCategoryX on TargetCategory {
  String get arabicName {
    switch (this) {
      case TargetCategory.metal:
        return 'معدن / هدف صلب';
      case TargetCategory.voidSpace:
        return 'فراغ / مغارة';
      case TargetCategory.moisture:
        return 'رطوبة / مياه';
      case TargetCategory.normal:
        return 'تربة طبيعية';
      case TargetCategory.error:
        return 'خطأ في القراءة';
    }
  }
}

class Interpretation {
  final TargetCategory type;
  final String label;
  final String depthLabel;
  final double depthMeters;

  const Interpretation({
    required this.type,
    required this.label,
    required this.depthLabel,
    required this.depthMeters,
  });
}

class SoilColorPalette {
  final Color metal;
  final Color voidColor;
  final Color moisture;
  final Color normal;

  const SoilColorPalette({
    this.metal = const Color(0xFFEF4444),
    this.voidColor = const Color(0xFF3B82F6),
    this.moisture = const Color(0xFFFBBF24),
    this.normal = const Color(0xFF10B981),
  });

  SoilColorPalette copyWith({
    Color? metal,
    Color? voidColor,
    Color? moisture,
    Color? normal,
  }) {
    return SoilColorPalette(
      metal: metal ?? this.metal,
      voidColor: voidColor ?? this.voidColor,
      moisture: moisture ?? this.moisture,
      normal: normal ?? this.normal,
    );
  }

  Map<String, dynamic> toJson() => {
        'metal': _colorToHex(metal),
        'void': _colorToHex(voidColor),
        'moisture': _colorToHex(moisture),
        'normal': _colorToHex(normal),
      };

  factory SoilColorPalette.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SoilColorPalette();
    return SoilColorPalette(
      metal: _hexToColor(json['metal'] as String?, const Color(0xFFEF4444)),
      voidColor: _hexToColor(json['void'] as String?, const Color(0xFF3B82F6)),
      moisture:
          _hexToColor(json['moisture'] as String?, const Color(0xFFFBBF24)),
      normal: _hexToColor(json['normal'] as String?, const Color(0xFF10B981)),
    );
  }

  static String _colorToHex(Color c) {
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  static Color _hexToColor(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceFirst('#', '');
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (clean.length == 8) {
      final parsed = int.tryParse(clean, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }
}

class SoilSettings {
  final SoilType type;
  final double noiseThreshold;
  final double metalThreshold;
  final double moistureThreshold;
  final double voidThreshold;
  final bool movingAverage;
  final bool moistureFilter;
  final bool plateauRendering;
  final bool verticalClipping;
  final double soilTransparency; // 0.0 to 1.0
  final bool smoothHeatmap;
  final SoilColorPalette colors;

  const SoilSettings({
    this.type = SoilType.normal,
    this.noiseThreshold = 10,
    this.metalThreshold = 40,
    this.moistureThreshold = 1200,
    this.voidThreshold = 2000,
    this.movingAverage = false,
    this.moistureFilter = false,
    this.plateauRendering = true,
    this.verticalClipping = true,
    this.soilTransparency = 0.55,
    this.smoothHeatmap = true,
    this.colors = const SoilColorPalette(),
  });

  SoilSettings copyWith({
    SoilType? type,
    double? noiseThreshold,
    double? metalThreshold,
    double? moistureThreshold,
    double? voidThreshold,
    bool? movingAverage,
    bool? moistureFilter,
    bool? plateauRendering,
    bool? verticalClipping,
    double? soilTransparency,
    bool? smoothHeatmap,
    SoilColorPalette? colors,
  }) {
    return SoilSettings(
      type: type ?? this.type,
      noiseThreshold: noiseThreshold ?? this.noiseThreshold,
      metalThreshold: metalThreshold ?? this.metalThreshold,
      moistureThreshold: moistureThreshold ?? this.moistureThreshold,
      voidThreshold: voidThreshold ?? this.voidThreshold,
      movingAverage: movingAverage ?? this.movingAverage,
      moistureFilter: moistureFilter ?? this.moistureFilter,
      plateauRendering: plateauRendering ?? this.plateauRendering,
      verticalClipping: verticalClipping ?? this.verticalClipping,
      soilTransparency: soilTransparency ?? this.soilTransparency,
      smoothHeatmap: smoothHeatmap ?? this.smoothHeatmap,
      colors: colors ?? this.colors,
    );
  }

  SoilSettings applySoilTypeDefaults(SoilType newType) {
    return copyWith(
      type: newType,
      metalThreshold: newType.defaultMetalThreshold,
      moistureThreshold: newType.defaultMoistureThreshold,
      voidThreshold: newType.defaultVoidThreshold,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'noiseThreshold': noiseThreshold,
        'metalThreshold': metalThreshold,
        'moistureThreshold': moistureThreshold,
        'voidThreshold': voidThreshold,
        'movingAverage': movingAverage,
        'moistureFilter': moistureFilter,
        'plateauRendering': plateauRendering,
        'verticalClipping': verticalClipping,
        'soilTransparency': soilTransparency,
        'smoothHeatmap': smoothHeatmap,
        'colors': colors.toJson(),
      };

  factory SoilSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SoilSettings();
    final type = SoilTypeX.fromString(json['type'] as String?);
    return SoilSettings(
      type: type,
      noiseThreshold: (json['noiseThreshold'] as num?)?.toDouble() ?? 10,
      metalThreshold: (json['metalThreshold'] as num?)?.toDouble() ??
          type.defaultMetalThreshold,
      moistureThreshold: (json['moistureThreshold'] as num?)?.toDouble() ??
          type.defaultMoistureThreshold,
      voidThreshold: (json['voidThreshold'] as num?)?.toDouble() ??
          type.defaultVoidThreshold,
      movingAverage: json['movingAverage'] as bool? ?? false,
      moistureFilter: json['moistureFilter'] as bool? ?? false,
      plateauRendering: json['plateauRendering'] as bool? ?? true,
      verticalClipping: json['verticalClipping'] as bool? ?? true,
      soilTransparency:
          ((json['soilTransparency'] as num?)?.toDouble() ?? 0.55)
              .clamp(0.05, 1.0),
      smoothHeatmap: json['smoothHeatmap'] as bool? ?? true,
      colors: SoilColorPalette.fromJson(
          json['colors'] as Map<String, dynamic>?),
    );
  }
}

class Reading {
  final int id;
  final int stage; // 1 to 7
  final int point; // 0-indexed within stage
  final double x; // Horizontal position in meters
  final double z; // True depth in meters
  final double y; // Lateral position in meters (for 3D grid extension)
  final double value; // Resistance in Ohms (processed)
  final double rawValue; // Original raw resistance in Ohms
  final bool isError;
  final bool wasClipped;
  final MetalType metalType;
  final Interpretation? interpretation;

  const Reading({
    required this.id,
    required this.stage,
    required this.point,
    this.x = 0,
    this.z = 0,
    this.y = 0,
    required this.value,
    double? rawValue,
    this.isError = false,
    this.wasClipped = false,
    this.metalType = MetalType.none,
    this.interpretation,
  }) : rawValue = rawValue ?? value;

  Reading copyWith({
    int? id,
    int? stage,
    int? point,
    double? x,
    double? z,
    double? y,
    double? value,
    double? rawValue,
    bool? isError,
    bool? wasClipped,
    MetalType? metalType,
    Interpretation? interpretation,
  }) {
    return Reading(
      id: id ?? this.id,
      stage: stage ?? this.stage,
      point: point ?? this.point,
      x: x ?? this.x,
      z: z ?? this.z,
      y: y ?? this.y,
      value: value ?? this.value,
      rawValue: rawValue ?? this.rawValue,
      isError: isError ?? this.isError,
      wasClipped: wasClipped ?? this.wasClipped,
      metalType: metalType ?? this.metalType,
      interpretation: interpretation ?? this.interpretation,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'stage': stage,
        'point': point,
        'x': x,
        'z': z,
        'y': y,
        'value': value,
        'metalType': metalType.name,
      };

  factory Reading.fromJson(Map<String, dynamic> json) {
    final val = (json['value'] as num?)?.toDouble() ?? 0;
    return Reading(
      id: (json['id'] as num?)?.toInt() ?? 0,
      stage: (json['stage'] as num?)?.toInt() ?? 1,
      point: (json['point'] as num?)?.toInt() ?? 0,
      x: (json['x'] as num?)?.toDouble() ?? 0,
      z: (json['z'] as num?)?.toDouble() ?? 0,
      y: (json['y'] as num?)?.toDouble() ?? 0,
      value: val,
      rawValue: val,
      metalType: MetalTypeX.fromString(json['metalType'] as String?),
    );
  }
}

/// Generates the standard 28-point triangular Pseudosection template (7 stages).
List<Reading> createGridFromValues(List<double> values) {
  final list = <Reading>[];
  int id = 0;
  for (int stage = 1; stage <= 7; stage++) {
    final pointsInStage = 8 - stage;
    for (int p = 0; p < pointsInStage; p++) {
      final v = id < values.length ? values[id] : 200.0;
      list.add(Reading(
        id: id,
        stage: stage,
        point: p,
        value: v,
        rawValue: v,
      ));
      id++;
    }
  }
  return list;
}
