import 'reading.dart';

class SurveyProject {
  final String id;
  final String name;
  final String location;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double spacing; // Distance between probes in meters (0.25 to 1.50)
  final SoilSettings settings;
  final List<Reading> rawReadings;

  const SurveyProject({
    required this.id,
    required this.name,
    this.location = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.spacing = 1.0,
    this.settings = const SoilSettings(),
    required this.rawReadings,
  });

  SurveyProject copyWith({
    String? id,
    String? name,
    String? location,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    double? spacing,
    SoilSettings? settings,
    List<Reading>? rawReadings,
  }) {
    return SurveyProject(
      id: id ?? this.id,
      name: name ?? this.name,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      spacing: spacing ?? this.spacing,
      settings: settings ?? this.settings,
      rawReadings: rawReadings ?? this.rawReadings,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': '4.0-mobile',
        'id': id,
        'name': name,
        'location': location,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'spacing': spacing,
        'settings': settings.toJson(),
        'readings': rawReadings.map((r) => r.toJson()).toList(),
      };

  factory SurveyProject.fromJson(Map<String, dynamic> json) {
    final readingsRaw = json['readings'] as List<dynamic>? ?? [];
    final readings = readingsRaw
        .map((e) => Reading.fromJson(e as Map<String, dynamic>))
        .toList();

    final normalizedReadings = readings.length == 28
        ? readings
        : createGridFromValues(readings.map((r) => r.value).toList());

    final now = DateTime.now();
    return SurveyProject(
      id: json['id'] as String? ??
          'proj_${now.millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'مسح جيوفيزيائي',
      location: json['location'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
      spacing: ((json['spacing'] as num?)?.toDouble() ?? 1.0).clamp(0.25, 1.50),
      settings:
          SoilSettings.fromJson(json['settings'] as Map<String, dynamic>?),
      rawReadings: normalizedReadings,
    );
  }
}
