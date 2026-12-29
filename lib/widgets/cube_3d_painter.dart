import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../services/processing.dart';

class Vec3 {
  final double x;
  final double y;
  final double z;
  const Vec3(this.x, this.y, this.z);
}

class VoxelHit {
  final int readingId;
  final Offset center;
  final double radius;
  final double depth;

  const VoxelHit({
    required this.readingId,
    required this.center,
    required this.radius,
    required this.depth,
  });
}

/// Interactive 3D volumetric subsurface renderer using CustomPainter.
/// Supports orbiting (yaw/pitch), zooming, panning, depth grid, shaded 3D cubes,
/// IDW backdrop slice, floating target badges (Au/Ag/Fe/V), and exact tap hit-testing.
class Cube3DPainter extends CustomPainter {
  final List<Reading> readings;
  final SoilSettings settings;
  final double spacing;
  final double yaw; // horizontal rotation radians
  final double pitch; // vertical tilt radians
  final double zoom; // camera scale factor
  final Offset pan;
  final int? selectedId;
  final bool showHeatmapPlane;
  final bool showBadges;
  final bool showDepthGrid;
  final void Function(List<VoxelHit> hits)? onHitsUpdated;

  Cube3DPainter({
    required this.readings,
    required this.settings,
    required this.spacing,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.pan,
    this.selectedId,
    this.showHeatmapPlane = true,
    this.showBadges = true,
    this.showDepthGrid = true,
    this.onHitsUpdated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle dark radial vignette background
    final bgRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.15),
        radius: 1.0,
        colors: [Color(0xFF13223D), Color(0xFF060B16)],
      ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    if (readings.isEmpty) return;

    final maxX = readings.map((r) => r.x).reduce(math.max);
    final minX = readings.map((r) => r.x).reduce(math.min);
    final maxZ = readings.map((r) => r.z).reduce(math.max);
    final centerX = (maxX + minX) * 0.5;
    final centerZ = maxZ * 0.5;

    final baseScale = math.min(size.width, size.height) /
        math.max(maxX - minX + spacing * 2.8, maxZ + 3.0);
    final scale = baseScale * zoom * 0.88;
    final screenCenter = Offset(size.width * 0.5 + pan.dx, size.height * 0.50 + pan.dy);

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    // Projects world (x, y_up, z_lateral) to screen Offset + camera depth
    ({Offset pos, double depth, double pScale}) project(Vec3 w) {
      // Rotate around Y (vertical axis)
      final rx = w.x * cosY - w.z * sinY;
      final rz1 = w.x * sinY + w.z * cosY;
      // Rotate around X (pitch)
      final ry = w.y * cosP - rz1 * sinP;
      final rz = w.y * sinP + rz1 * cosP;

      final camDist = 18.0;
      final perspective = camDist / math.max(3.5, camDist - rz);
      final sx = screenCenter.dx + rx * scale * perspective;
      final sy = screenCenter.dy - ry * scale * perspective;
      return (pos: Offset(sx, sy), depth: rz, pScale: perspective);
    }

    // 1. Surface ground grid (y = centerZ + 0.5)
    final topY = centerZ + 0.55;
    final halfSpanX = (maxX - minX) * 0.5 + spacing * 0.9;
    final halfSpanZ = 2.6;

    if (showDepthGrid) {
      _drawGroundGrid(canvas, project, topY, halfSpanX, halfSpanZ);
      _drawDepthCage(canvas, project, topY, -centerZ - 0.55, halfSpanX, maxZ);
    }

    // 2. Optional translucent IDW heatmap curtain behind the voxels
    if (showHeatmapPlane) {
      _drawHeatmapCurtain(
        canvas,
        project,
        readings,
        centerX,
        centerZ,
        minX - spacing * 0.4,
        maxX + spacing * 0.4,
        maxZ + 0.25,
      );
    }

    // 3. Draw 3D shaded voxel cubes sorted back-to-front
    final cubeHalfW = spacing * 0.38;
    final cubeHalfH = math.max(0.22, spacing * depthFactorScaled(spacing));
    final cubeHalfD = 0.52;

    final drawable = <({Reading r, double depth})>[];
    for (final r in readings) {
      final wx = r.x - centerX;
      final wy = centerZ - r.z; // depth downward becomes negative Y in world space
      const wz = 0.0;
      final p = project(Vec3(wx, wy, wz));
      drawable.add((r: r, depth: p.depth));
    }
    drawable.sort((a, b) => a.depth.compareTo(b.depth)); // farthest first

    final hits = <VoxelHit>[];
    for (final item in drawable) {
      final r = item.r;
      final isSelected = r.id == selectedId;
      final isError = r.isError;
      final cat = r.interpretation?.type ?? TargetCategory.normal;
      final isNormal = cat == TargetCategory.normal;

      final wx = r.x - centerX;
      final wy = centerZ - r.z;
      const wz = 0.0;

      final baseColor = GeophysicalProcessor.colorForValue(
        r.value,
        settings,
        applySoilAlpha: isNormal && !isSelected,
      );
      final alpha = isError
          ? 0.28
          : isSelected
              ? 0.98
              : isNormal
                  ? settings.soilTransparency.clamp(0.08, 0.95)
                  : 0.92;
      final renderColor = baseColor.withValues(alpha: alpha);

      final sBoost = isSelected ? 1.14 : (cat == TargetCategory.metal ? 1.06 : 1.0);
      final hw = cubeHalfW * sBoost;
      final hh = cubeHalfH * sBoost;
      final hd = cubeHalfD * sBoost;

      final centerProj = project(Vec3(wx, wy, wz));
      hits.add(VoxelHit(
        readingId: r.id,
        center: centerProj.pos,
        radius: math.max(16.0, scale * math.max(hw, hh) * centerProj.pScale * 1.1),
        depth: centerProj.depth,
      ));

      // Elevation guide line for selected or target points
      if (isSelected || cat == TargetCategory.metal || cat == TargetCategory.voidSpace) {
        final topAnchor = project(Vec3(wx, topY, wz));
        final linePaint = Paint()
          ..color = isSelected
              ? Colors.white.withValues(alpha: 0.65)
              : baseColor.withValues(alpha: 0.25)
          ..strokeWidth = isSelected ? 1.5 : 0.8;
        canvas.drawLine(centerProj.pos, topAnchor.pos, linePaint);
      }

      // Compute 8 corners of the 3D box
      final corners = [
        project(Vec3(wx - hw, wy - hh, wz - hd)).pos, // 0 back-bottom-left
        project(Vec3(wx + hw, wy - hh, wz - hd)).pos, // 1 back-bottom-right
        project(Vec3(wx + hw, wy + hh, wz - hd)).pos, // 2 back-top-right
        project(Vec3(wx - hw, wy + hh, wz - hd)).pos, // 3 back-top-left
        project(Vec3(wx - hw, wy - hh, wz + hd)).pos, // 4 front-bottom-left
        project(Vec3(wx + hw, wy - hh, wz + hd)).pos, // 5 front-bottom-right
        project(Vec3(wx + hw, wy + hh, wz + hd)).pos, // 6 front-top-right
        project(Vec3(wx - hw, wy + hh, wz + hd)).pos, // 7 front-top-left
      ];

      final faces = <({List<int> idx, double shade, double zAvg})>[
        (idx: [4, 5, 6, 7], shade: 1.0, zAvg: project(Vec3(wx, wy, wz + hd)).depth), // front
        (idx: [0, 1, 2, 3], shade: 0.72, zAvg: project(Vec3(wx, wy, wz - hd)).depth), // back
        (idx: [3, 2, 6, 7], shade: 1.18, zAvg: project(Vec3(wx, wy + hh, wz)).depth), // top
        (idx: [0, 1, 5, 4], shade: 0.56, zAvg: project(Vec3(wx, wy - hh, wz)).depth), // bottom
        (idx: [1, 2, 6, 5], shade: 0.84, zAvg: project(Vec3(wx + hw, wy, wz)).depth), // right
        (idx: [0, 3, 7, 4], shade: 0.78, zAvg: project(Vec3(wx - hw, wy, wz)).depth), // left
      ];

      faces.sort((a, b) => a.zAvg.compareTo(b.zAvg));

      // Draw only the 3 closest visible faces (or all translucent if low alpha)
      final startFace = alpha < 0.7 ? 0 : 3;
      for (int i = startFace; i < faces.length; i++) {
        final f = faces[i];
        final path = Path()
          ..moveTo(corners[f.idx[0]].dx, corners[f.idx[0]].dy)
          ..lineTo(corners[f.idx[1]].dx, corners[f.idx[1]].dy)
          ..lineTo(corners[f.idx[2]].dx, corners[f.idx[2]].dy)
          ..lineTo(corners[f.idx[3]].dx, corners[f.idx[3]].dy)
          ..close();

        final shaded = _shadeColor(renderColor, f.shade);
        canvas.drawPath(path, Paint()..color = shaded);

        final stroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 1.8 : 0.75
          ..color = isSelected
              ? Colors.white.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: isNormal ? 0.08 : 0.25);
        canvas.drawPath(path, stroke);
      }

      // Draw glowing floating target badges (Au/Ag/Fe/V)
      if (showBadges &&
          !isError &&
          (cat == TargetCategory.metal ||
              cat == TargetCategory.voidSpace ||
              isSelected)) {
        String badge = '';
        Color badgeColor = baseColor;
        if (cat == TargetCategory.metal) {
          badge = r.metalType.symbol.isNotEmpty ? r.metalType.symbol : 'M';
          badgeColor = r.metalType == MetalType.gold
              ? const Color(0xFFFBBF24)
              : r.metalType == MetalType.silver
                  ? const Color(0xFFE2E8F0)
                  : const Color(0xFFF87171);
        } else if (cat == TargetCategory.voidSpace) {
          badge = 'V';
          badgeColor = const Color(0xFF60A5FA);
        } else if (isSelected) {
          badge = '${r.value.round()}Ω';
          badgeColor = Colors.white;
        }
        if (badge.isNotEmpty) {
          final labelPos = project(Vec3(wx, wy + hh + 0.34, wz)).pos;
          _drawBadge(canvas, labelPos, badge, badgeColor, isSelected: isSelected);
        }
      }
    }

    onHitsUpdated?.call(hits);
  }

  double depthFactorScaled(double sp) => 0.27 * sp.clamp(0.4, 1.35);

  Color _shadeColor(Color c, double factor) {
    return Color.fromARGB(
      (c.a * 255).round(),
      (c.r * 255 * factor).round().clamp(0, 255),
      (c.g * 255 * factor).round().clamp(0, 255),
      (c.b * 255 * factor).round().clamp(0, 255),
    );
  }

  void _drawGroundGrid(
    Canvas canvas,
    ({Offset pos, double depth, double pScale}) Function(Vec3) project,
    double topY,
    double halfSpanX,
    double halfSpanZ,
  ) {
    final paint = Paint()
      ..color = const Color(0xFF334155).withValues(alpha: 0.55)
      ..strokeWidth = 0.9;

    const divisions = 6;
    for (int i = -divisions; i <= divisions; i++) {
      final gx = (i / divisions) * halfSpanX;
      final a = project(Vec3(gx, topY, -halfSpanZ)).pos;
      final b = project(Vec3(gx, topY, halfSpanZ)).pos;
      canvas.drawLine(a, b, paint);
    }
    for (int i = -2; i <= 2; i++) {
      final gz = (i / 2) * halfSpanZ;
      final a = project(Vec3(-halfSpanX, topY, gz)).pos;
      final b = project(Vec3(halfSpanX, topY, gz)).pos;
      canvas.drawLine(a, b, paint);
    }

    // Surface glow border
    final borderPaint = Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final p0 = project(Vec3(-halfSpanX, topY, -halfSpanZ)).pos;
    final p1 = project(Vec3(halfSpanX, topY, -halfSpanZ)).pos;
    final p2 = project(Vec3(halfSpanX, topY, halfSpanZ)).pos;
    final p3 = project(Vec3(-halfSpanX, topY, halfSpanZ)).pos;
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();
    canvas.drawPath(path, borderPaint);
  }

  void _drawDepthCage(
    Canvas canvas,
    ({Offset pos, double depth, double pScale}) Function(Vec3) project,
    double topY,
    double bottomY,
    double halfSpanX,
    double maxZ,
  ) {
    final edgePaint = Paint()
      ..color = const Color(0xFF475569).withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    // Vertical left/right boundary poles
    for (final sx in [-halfSpanX, halfSpanX]) {
      final top = project(Vec3(sx, topY, 0)).pos;
      final bot = project(Vec3(sx, bottomY, 0)).pos;
      canvas.drawLine(top, bot, edgePaint);
    }

    // Depth ticks along the left side
    final steps = 4;
    for (int i = 0; i <= steps; i++) {
      final frac = i / steps;
      final wy = topY - (topY - bottomY) * frac;
      final depthM = maxZ * frac;
      final tickStart = project(Vec3(-halfSpanX - 0.18, wy, 0)).pos;
      final tickEnd = project(Vec3(halfSpanX, wy, 0)).pos;
      canvas.drawLine(
        project(Vec3(-halfSpanX, wy, 0)).pos,
        tickEnd,
        Paint()
          ..color = const Color(0xFF334155).withValues(alpha: 0.25)
          ..strokeWidth = 0.7,
      );
      _drawText(
        canvas,
        '${depthM.toStringAsFixed(1)} م',
        tickStart.translate(-22, -6),
        const Color(0xFF94A3B8),
        9.5,
      );
    }
  }

  void _drawHeatmapCurtain(
    Canvas canvas,
    ({Offset pos, double depth, double pScale}) Function(Vec3) project,
    List<Reading> readings,
    double centerX,
    double centerZ,
    double xStart,
    double xEnd,
    double zEnd,
  ) {
    const cols = 16;
    const rows = 8;
    const backZ = -1.15;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final x0 = xStart + (xEnd - xStart) * (c / cols);
        final x1 = xStart + (xEnd - xStart) * ((c + 1) / cols);
        final z0 = zEnd * (r / rows);
        final z1 = zEnd * ((r + 1) / rows);

        final midX = (x0 + x1) * 0.5;
        final midZ = (z0 + z1) * 0.5;
        final val = GeophysicalProcessor.interpolateIDW(readings, midX, midZ);
        final color = GeophysicalProcessor.heatmapColorForValue(val, settings)
            .withValues(alpha: 0.24);

        final p0 = project(Vec3(x0 - centerX, centerZ - z0, backZ)).pos;
        final p1 = project(Vec3(x1 - centerX, centerZ - z0, backZ)).pos;
        final p2 = project(Vec3(x1 - centerX, centerZ - z1, backZ)).pos;
        final p3 = project(Vec3(x0 - centerX, centerZ - z1, backZ)).pos;

        final path = Path()
          ..moveTo(p0.dx, p0.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
      }
    }
  }

  void _drawBadge(
    Canvas canvas,
    Offset center,
    String text,
    Color color, {
    bool isSelected = false,
  }) {
    final radius = text.length > 2 ? 15.0 : 11.5;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.2 : 1.5,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: text.length > 2 ? 8.5 : 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width * 0.5, tp.height * 0.5));
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    Color color,
    double fontSize,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant Cube3DPainter oldDelegate) {
    return oldDelegate.readings != readings ||
        oldDelegate.settings != settings ||
        oldDelegate.spacing != spacing ||
        oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch ||
        oldDelegate.zoom != zoom ||
        oldDelegate.pan != pan ||
        oldDelegate.selectedId != selectedId ||
        oldDelegate.showHeatmapPlane != showHeatmapPlane ||
        oldDelegate.showBadges != showBadges ||
        oldDelegate.showDepthGrid != showDepthGrid;
  }
}
