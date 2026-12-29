import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../models/simulation.dart';

/// Core geophysical signal processing engine for 7-stage, 28-point Pseudosections.
///
/// Key fixes over the original web prototype:
/// - True depth is calculated once as `(stage * spacing) * 0.6` (no double multiply).
/// - All processing passes are pure / non-mutating.
/// - Dedicated calibration thresholds for all 4 soil types including `rock`.
/// - Honors user-customized thresholds and color palettes consistently.
/// - Adds spatial anomaly clustering and IDW heatmap interpolation.
class GeophysicalProcessor {
  static const double depthFactor = 0.6;
  static const int totalStages = 7;
  static const int totalPoints = 28;

  /// Step 1: Compute physical X/Z coordinates in meters for every reading.
  static List<Reading> calculatePseudosectionCoords(
    List<Reading> readings,
    double spacing,
  ) {
    final safeSpacing = spacing.clamp(0.25, 1.50);
    return readings.map((r) {
      final depth = r.stage * safeSpacing * depthFactor;
      final x = r.point * safeSpacing + (r.stage * safeSpacing) / 2.0;
      return r.copyWith(x: x, z: depth, y: 0.0);
    }).toList();
  }

  /// Classifies resistance against soil settings and assigns metal type.
  static MetalType classifyMetal(double value, SoilSettings settings) {
    if (value <= 0 || value >= 9999) return MetalType.none;
    if (value > settings.metalThreshold) return MetalType.none;
    if (value >= 20 && value <= 40) return MetalType.gold;
    if (value >= 10 && value < 20) return MetalType.silver;
    if (value < 10) return MetalType.iron;
    // If user raised metal threshold above 40 (e.g. sand/rock), classify conservatively
    return MetalType.gold;
  }

  static Interpretation interpret(
    double value,
    SoilSettings settings,
    double depthMeters,
  ) {
    final depthLabel = '${depthMeters.toStringAsFixed(2)} م';
    if (value <= 0 || value >= 9999) {
      return Interpretation(
        type: TargetCategory.error,
        label: value <= 0 ? 'قراءة صفرية (خطأ اتصال)' : 'قيمة خارج النطاق (9999)',
        depthLabel: depthLabel,
        depthMeters: depthMeters,
      );
    }

    final metalLimit = settings.metalThreshold;
    final moistureLimit = settings.moistureThreshold;
    final voidLimit = settings.voidThreshold;

    if (value < metalLimit) {
      String label;
      switch (settings.type) {
        case SoilType.clay:
          label = 'معدن مؤكد (احتمال ذهب/نحاس)';
          break;
        case SoilType.sand:
          label = 'معدن (احتمال حديد/هدف صلب)';
          break;
        case SoilType.rock:
          label = 'شذوذ معدني داخل طبقة صخرية';
          break;
        case SoilType.normal:
          label = 'معدن / هدف صلب';
          break;
      }
      return Interpretation(
        type: TargetCategory.metal,
        label: label,
        depthLabel: depthLabel,
        depthMeters: depthMeters,
      );
    }

    if (value > voidLimit) {
      String label;
      switch (settings.type) {
        case SoilType.clay:
          label = 'فراغ / مغارة محتملة';
          break;
        case SoilType.sand:
          label = 'فراغ عميق / نفق رملي';
          break;
        case SoilType.rock:
          label = 'تجويف / كهف صخري عميق';
          break;
        case SoilType.normal:
          label = 'فراغ / تجويف أرضي';
          break;
      }
      return Interpretation(
        type: TargetCategory.voidSpace,
        label: label,
        depthLabel: depthLabel,
        depthMeters: depthMeters,
      );
    }

    if (value > moistureLimit && !settings.moistureFilter) {
      return Interpretation(
        type: TargetCategory.moisture,
        label: settings.type == SoilType.sand
            ? 'رطوبة عالية / مياه جوفية'
            : 'رطوبة / تجمع مائي',
        depthLabel: depthLabel,
        depthMeters: depthMeters,
      );
    }

    return Interpretation(
      type: TargetCategory.normal,
      label: 'تربة طبيعية (${settings.type.shortName})',
      depthLabel: depthLabel,
      depthMeters: depthMeters,
    );
  }

  /// Step 2: Soil intelligence filtering, metal discrimination, optional moving average.
  static List<Reading> applySoilIntelligence(
    List<Reading> readings,
    SoilSettings settings,
  ) {
    var processed = readings.map((r) {
      final raw = r.rawValue;
      final isError = raw <= 0 || raw >= 9999;
      double val = raw;

      if (!isError) {
        // Suppress mild false anomalies based on soil physics
        if (settings.type == SoilType.clay &&
            val >= settings.metalThreshold &&
            val < 100) {
          val = 150;
        } else if (settings.type == SoilType.sand &&
            val > 500 &&
            val < settings.moistureThreshold) {
          val = 320;
        } else if (settings.type == SoilType.rock &&
            val > 900 &&
            val < settings.moistureThreshold) {
          val = 500;
        }

        // Moisture isolation / suppression filter
        if (settings.moistureFilter &&
            val > settings.moistureThreshold &&
            val <= settings.voidThreshold) {
          val = 300;
        }
      }

      final metalType = isError ? MetalType.none : classifyMetal(val, settings);
      return r.copyWith(
        value: val,
        rawValue: raw,
        isError: isError,
        wasClipped: false,
        metalType: metalType,
        interpretation: interpret(val, settings, r.z),
      );
    }).toList();

    if (settings.movingAverage) {
      final snapshot = List<Reading>.from(processed);
      processed = processed.map((r) {
        if (r.isError) return r;
        final neighbors = snapshot.where((n) {
          if (n.isError) return false;
          return (n.x - r.x).abs() <= 1.5 && (n.z - r.z).abs() <= 1.5;
        }).toList();
        if (neighbors.isEmpty) return r;
        final avg =
            neighbors.fold<double>(0, (sum, n) => sum + n.value) / neighbors.length;
        return r.copyWith(
          value: avg,
          metalType: classifyMetal(avg, settings),
          interpretation: interpret(avg, settings, r.z),
        );
      }).toList();
    }

    return processed;
  }

  /// Step 3: Non-mutating plateau merging for adjacent low-resistance metal clusters.
  static List<Reading> applyPlateauRendering(
    List<Reading> readings,
    SoilSettings settings,
  ) {
    final threshold = math.max(settings.metalThreshold, 30.0);
    final result = List<Reading>.from(readings);

    for (int i = 0; i < readings.length; i++) {
      final current = readings[i];
      if (current.isError || current.value >= threshold) continue;

      final neighborIndices = <int>[];
      for (int j = 0; j < readings.length; j++) {
        if (i == j) continue;
        final n = readings[j];
        if (n.isError) continue;
        if ((n.x - current.x).abs() <= 1.5 &&
            (n.z - current.z).abs() <= 1.5 &&
            n.value < threshold * 1.45) {
          neighborIndices.add(j);
        }
      }

      if (neighborIndices.length >= 2) {
        double sum = current.value;
        for (final idx in neighborIndices) {
          sum += readings[idx].value;
        }
        final avg = sum / (neighborIndices.length + 1);
        result[i] = result[i].copyWith(
          value: avg,
          metalType: classifyMetal(avg, settings),
          interpretation: interpret(avg, settings, current.z),
        );
        for (final idx in neighborIndices) {
          result[idx] = result[idx].copyWith(
            value: avg,
            metalType: classifyMetal(avg, settings),
            interpretation: interpret(avg, settings, readings[idx].z),
          );
        }
      }
    }

    return result;
  }

  /// Step 4: Vertical clipping to reduce downward "shadow" bleed beneath strong conductors.
  static List<Reading> applyVerticalClipping(
    List<Reading> readings,
    SoilSettings settings,
  ) {
    final columns = <int, List<int>>{};
    for (int i = 0; i < readings.length; i++) {
      final colKey = (readings[i].x * 100).round();
      columns.putIfAbsent(colKey, () => []).add(i);
    }

    final result = List<Reading>.from(readings);
    for (final indices in columns.values) {
      indices.sort((a, b) => readings[a].z.compareTo(readings[b].z));
      for (int k = 1; k < indices.length; k++) {
        final prev = result[indices[k - 1]];
        final curr = result[indices[k]];
        if (prev.isError || curr.isError) continue;
        if (prev.value < settings.metalThreshold &&
            curr.value > prev.value * 3.0 &&
            curr.value < settings.voidThreshold) {
          final clippedVal = math.max(curr.value, settings.moistureThreshold * 0.65);
          result[indices[k]] = curr.copyWith(
            value: clippedVal,
            wasClipped: true,
            interpretation: interpret(clippedVal, settings, curr.z),
          );
        }
      }
    }
    return result;
  }

  /// Full processing pipeline.
  static List<Reading> processAll(
    List<Reading> rawReadings,
    SoilSettings settings,
    double spacing,
  ) {
    var data = calculatePseudosectionCoords(rawReadings, spacing);
    data = applySoilIntelligence(data, settings);
    if (settings.plateauRendering) {
      data = applyPlateauRendering(data, settings);
    }
    if (settings.verticalClipping) {
      data = applyVerticalClipping(data, settings);
    }
    return data;
  }

  /// Returns display color for a given resistance value and settings.
  static Color colorForValue(
    double value,
    SoilSettings settings, {
    bool applySoilAlpha = false,
  }) {
    if (value <= 0 || value >= 9999) {
      return const Color(0xFF64748B); // Muted slate for errors
    }

    if (value < settings.metalThreshold) {
      return settings.colors.metal;
    }
    if (value > settings.voidThreshold) {
      return settings.colors.voidColor;
    }
    if (value > settings.moistureThreshold && !settings.moistureFilter) {
      return settings.colors.moisture;
    }

    final normal = settings.colors.normal;
    if (applySoilAlpha) {
      return normal.withValues(alpha: settings.soilTransparency.clamp(0.05, 1.0));
    }
    return normal;
  }

  /// Smooth continuous color ramp for heatmap interpolation views.
  static Color heatmapColorForValue(double value, SoilSettings settings) {
    if (value <= 0 || value >= 9999) return const Color(0xFF334155);

    final m = settings.metalThreshold;
    final w = settings.moistureThreshold;
    final v = settings.voidThreshold;
    final normalMid = (m + w) * 0.35;

    if (value <= m) {
      return settings.colors.metal;
    }
    if (value <= normalMid) {
      final t = ((value - m) / math.max(1.0, normalMid - m)).clamp(0.0, 1.0);
      return Color.lerp(settings.colors.metal, settings.colors.normal, t)!;
    }
    if (value <= w) {
      if (settings.moistureFilter) {
        final t = ((value - normalMid) / math.max(1.0, v - normalMid)).clamp(0.0, 1.0);
        return Color.lerp(settings.colors.normal, settings.colors.voidColor, t)!;
      }
      final t = ((value - normalMid) / math.max(1.0, w - normalMid)).clamp(0.0, 1.0);
      return Color.lerp(settings.colors.normal, settings.colors.moisture, t)!;
    }
    if (value <= v) {
      if (settings.moistureFilter) {
        final t = ((value - w) / math.max(1.0, v - w)).clamp(0.0, 1.0);
        return Color.lerp(settings.colors.normal, settings.colors.voidColor, t)!;
      }
      final t = ((value - w) / math.max(1.0, v - w)).clamp(0.0, 1.0);
      return Color.lerp(settings.colors.moisture, settings.colors.voidColor, t)!;
    }
    return settings.colors.voidColor;
  }

  /// Inverse Distance Weighting (IDW) interpolation for smooth subsurface heatmaps.
  static double interpolateIDW(
    List<Reading> readings,
    double targetX,
    double targetZ, {
    double power = 2.2,
  }) {
    double weightedSum = 0;
    double weightTotal = 0;

    for (final r in readings) {
      if (r.isError) continue;
      final dx = targetX - r.x;
      final dz = targetZ - r.z;
      final distSq = dx * dx + dz * dz;
      if (distSq < 0.0001) return r.value;
      final w = 1.0 / math.pow(math.sqrt(distSq), power);
      weightedSum += w * r.value;
      weightTotal += w;
    }

    if (weightTotal == 0) return 0;
    return weightedSum / weightTotal;
  }

  /// Detects spatial clusters of anomalous targets (metals, voids, moisture).
  static List<TargetCluster> detectClusters(
    List<Reading> readings,
    double spacing,
  ) {
    final anomalies = readings.where((r) {
      final t = r.interpretation?.type;
      return t == TargetCategory.metal ||
          t == TargetCategory.voidSpace ||
          t == TargetCategory.moisture;
    }).toList();

    final visited = <int>{};
    final clusters = <TargetCluster>[];
    final maxNeighborDist = math.max(spacing * 1.45, 1.0);

    for (final seed in anomalies) {
      if (visited.contains(seed.id)) continue;
      final cat = seed.interpretation!.type;
      final queue = <Reading>[seed];
      final group = <Reading>[];
      visited.add(seed.id);

      while (queue.isNotEmpty) {
        final curr = queue.removeLast();
        group.add(curr);
        for (final cand in anomalies) {
          if (visited.contains(cand.id)) continue;
          if (cand.interpretation!.type != cat) continue;
          final dist = math.sqrt(
            math.pow(curr.x - cand.x, 2) + math.pow(curr.z - cand.z, 2),
          );
          if (dist <= maxNeighborDist) {
            visited.add(cand.id);
            queue.add(cand);
          }
        }
      }

      final avgX = group.fold<double>(0, (s, r) => s + r.x) / group.length;
      final avgZ = group.fold<double>(0, (s, r) => s + r.z) / group.length;
      final vals = group.map((r) => r.value).toList();
      final minV = vals.reduce(math.min);
      final maxV = vals.reduce(math.max);
      final avgV = vals.reduce((a, b) => a + b) / vals.length;

      MetalType dominant = MetalType.none;
      if (cat == TargetCategory.metal) {
        final counts = <MetalType, int>{};
        for (final r in group) {
          if (r.metalType != MetalType.none) {
            counts[r.metalType] = (counts[r.metalType] ?? 0) + 1;
          }
        }
        if (counts.isNotEmpty) {
          dominant = counts.entries
              .reduce((a, b) => a.value >= b.value ? a : b)
              .key;
        }
      }

      clusters.add(TargetCluster(
        category: cat,
        points: group,
        centerX: avgX,
        centerZ: avgZ,
        minValue: minV,
        maxValue: maxV,
        avgValue: avgV,
        dominantMetal: dominant,
      ));
    }

    // Prioritize metals first, then voids, then moisture, then largest group
    clusters.sort((a, b) {
      int rank(TargetCategory c) {
        switch (c) {
          case TargetCategory.metal:
            return 0;
          case TargetCategory.voidSpace:
            return 1;
          case TargetCategory.moisture:
            return 2;
          default:
            return 3;
        }
      }

      final cmp = rank(a.category).compareTo(rank(b.category));
      if (cmp != 0) return cmp;
      return b.points.length.compareTo(a.points.length);
    });

    return clusters;
  }

  /// Calculates comprehensive summary statistics for dashboards & reports.
  static SurveyStats computeStats(List<Reading> readings, double spacing) {
    final valid = readings.where((r) => !r.isError).toList();
    final errCount = readings.length - valid.length;

    double minV = 0;
    double maxV = 0;
    double avgV = 0;
    if (valid.isNotEmpty) {
      minV = valid.map((r) => r.value).reduce(math.min);
      maxV = valid.map((r) => r.value).reduce(math.max);
      avgV = valid.fold<double>(0, (s, r) => s + r.value) / valid.length;
    }

    final metalCount = readings
        .where((r) => r.interpretation?.type == TargetCategory.metal)
        .length;
    final voidCount = readings
        .where((r) => r.interpretation?.type == TargetCategory.voidSpace)
        .length;
    final moistureCount = readings
        .where((r) => r.interpretation?.type == TargetCategory.moisture)
        .length;
    final normalCount = readings
        .where((r) => r.interpretation?.type == TargetCategory.normal)
        .length;

    final maxX = readings.isEmpty
        ? 0.0
        : readings.map((r) => r.x).reduce(math.max);

    return SurveyStats(
      totalPoints: readings.length,
      validPoints: valid.length,
      errorPoints: errCount,
      minValue: minV,
      maxValue: maxV,
      avgValue: avgV,
      maxDepthMeters: totalStages * spacing * depthFactor,
      surveyLengthMeters: maxX + spacing * 0.5,
      metalCount: metalCount,
      voidCount: voidCount,
      moistureCount: moistureCount,
      normalCount: normalCount,
      clusters: detectClusters(readings, spacing),
    );
  }
}
