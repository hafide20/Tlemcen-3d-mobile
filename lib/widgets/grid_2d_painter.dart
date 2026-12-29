import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../services/processing.dart';

class GridHit {
  final int readingId;
  final Rect rect;
  const GridHit(this.readingId, this.rect);
}

/// Proportional 2D Pseudosection & Horizontal Slice renderer with optional IDW smooth heatmap.
/// Fixes the original hardcoded domain [0..15] / [0..10] bug by computing dynamic bounds.
class Grid2DPainter extends CustomPainter {
  final List<Reading> readings;
  final SoilSettings settings;
  final double spacing;
  final bool isHorizontal;
  final int? filterStage; // null = all depths in horizontal view
  final bool smoothHeatmap;
  final int? selectedId;
  final void Function(List<GridHit> hits)? onHitsUpdated;

  Grid2DPainter({
    required this.readings,
    required this.settings,
    required this.spacing,
    required this.isHorizontal,
    this.filterStage,
    this.smoothHeatmap = true,
    this.selectedId,
    this.onHitsUpdated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0A1222);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      bgPaint,
    );

    if (readings.isEmpty) return;

    const padLeft = 58.0;
    const padRight = 24.0;
    const padTop = 38.0;
    const padBottom = 42.0;
    final chart = Rect.fromLTWH(
      padLeft,
      padTop,
      math.max(40, size.width - padLeft - padRight),
      math.max(40, size.height - padTop - padBottom),
    );

    final hits = <GridHit>[];

    if (isHorizontal) {
      _paintHorizontal(canvas, chart, hits);
    } else {
      _paintSide(canvas, chart, hits);
    }

    onHitsUpdated?.call(hits);
  }

  void _paintSide(Canvas canvas, Rect chart, List<GridHit> hits) {
    final minX = readings.map((r) => r.x).reduce(math.min) - spacing * 0.5;
    final maxX = readings.map((r) => r.x).reduce(math.max) + spacing * 0.5;
    final minZ = 0.0;
    final maxZ = readings.map((r) => r.z).reduce(math.max) + spacing * 0.35;

    double sx(double x) => chart.left + ((x - minX) / math.max(0.1, maxX - minX)) * chart.width;
    double sz(double z) => chart.top + ((z - minZ) / math.max(0.1, maxZ - minZ)) * chart.height;

    // Optional smooth IDW heatmap background
    if (smoothHeatmap) {
      const cols = 38;
      const rows = 20;
      final cw = chart.width / cols;
      final ch = chart.height / rows;
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(chart, const Radius.circular(10)));
      for (int r = 0; r < rows; r++) {
        for (int c = 0; c < cols; c++) {
          final cx = chart.left + (c + 0.5) * cw;
          final cz = chart.top + (r + 0.5) * ch;
          final wx = minX + ((cx - chart.left) / chart.width) * (maxX - minX);
          final wz = minZ + ((cz - chart.top) / chart.height) * (maxZ - minZ);
          final val = GeophysicalProcessor.interpolateIDW(readings, wx, wz);
          final color = GeophysicalProcessor.heatmapColorForValue(val, settings)
              .withValues(alpha: 0.42);
          canvas.drawRect(
            Rect.fromLTWH(chart.left + c * cw, chart.top + r * ch, cw + 0.8, ch + 0.8),
            Paint()..color = color,
          );
        }
      }
      canvas.restore();
    }

    // Chart border
    canvas.drawRRect(
      RRect.fromRectAndRadius(chart, const Radius.circular(10)),
      Paint()
        ..color = const Color(0xFF334155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Horizontal stage depth lines & labels
    final depths = readings.map((r) => r.z).toSet().toList()..sort();
    for (int i = 0; i < depths.length; i++) {
      final d = depths[i];
      final y = sz(d);
      canvas.drawLine(
        Offset(chart.left, y),
        Offset(chart.right, y),
        Paint()
          ..color = const Color(0xFF475569).withValues(alpha: 0.35)
          ..strokeWidth = 0.8,
      );
      _drawText(
        canvas,
        '${d.toStringAsFixed(1)} م',
        Offset(chart.left - 8, y),
        const Color(0xFF94A3B8),
        10,
        alignRight: true,
      );
    }

    // X axis labels
    final xTicks = 5;
    for (int i = 0; i <= xTicks; i++) {
      final frac = i / xTicks;
      final valX = minX + (maxX - minX) * frac;
      final px = chart.left + chart.width * frac;
      _drawText(
        canvas,
        '${valX.toStringAsFixed(1)}م',
        Offset(px, chart.bottom + 14),
        const Color(0xFF94A3B8),
        10,
        centerX: true,
      );
    }

    // Title
    _drawText(
      canvas,
      'المقطع الجانبي (ملف رأسي Pseudosection)',
      Offset(chart.center.dx, 18),
      const Color(0xFFE2E8F0),
      12.5,
      centerX: true,
      bold: true,
    );

    // Reading cells
    final cellW = math.min(54.0, (chart.width / 8.2).clamp(28.0, 54.0));
    final cellH = math.min(34.0, (chart.height / 8.5).clamp(22.0, 34.0));

    for (final r in readings) {
      final cx = sx(r.x);
      final cy = sz(r.z);
      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: cellW,
        height: cellH,
      );
      hits.add(GridHit(r.id, rect));

      final isSelected = r.id == selectedId;
      final color = GeophysicalProcessor.colorForValue(r.value, settings);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));

      canvas.drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: isSelected ? 1.0 : 0.88),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = isSelected ? Colors.white : const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 2.4 : 1.1,
      );

      final textColor = _contrastTextColor(color);
      _drawText(
        canvas,
        r.isError ? 'ERR' : r.value.toStringAsFixed(0),
        Offset(cx, cy - (r.metalType != MetalType.none ? 4 : 0)),
        textColor,
        cellW < 34 ? 9.0 : 10.5,
        centerX: true,
        bold: true,
      );
      if (r.metalType != MetalType.none) {
        _drawText(
          canvas,
          r.metalType.symbol,
          Offset(cx, cy + 8),
          textColor.withValues(alpha: 0.9),
          8.0,
          centerX: true,
          bold: true,
        );
      }
    }
  }

  void _paintHorizontal(Canvas canvas, Rect chart, List<GridHit> hits) {
    final visible = filterStage == null
        ? readings
        : readings.where((r) => r.stage == filterStage).toList();
    if (visible.isEmpty) return;

    final minX = readings.map((r) => r.x).reduce(math.min) - spacing * 0.5;
    final maxX = readings.map((r) => r.x).reduce(math.max) + spacing * 0.5;
    double sx(double x) => chart.left + ((x - minX) / math.max(0.1, maxX - minX)) * chart.width;

    // Background heatmap bar across X
    if (smoothHeatmap) {
      const cols = 42;
      final cw = chart.width / cols;
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(chart, const Radius.circular(10)));
      for (int c = 0; c < cols; c++) {
        final wx = minX + ((c + 0.5) / cols) * (maxX - minX);
        final avgZ = visible.fold<double>(0, (s, r) => s + r.z) / visible.length;
        final val = GeophysicalProcessor.interpolateIDW(visible, wx, avgZ);
        final col = GeophysicalProcessor.heatmapColorForValue(val, settings)
            .withValues(alpha: 0.35);
        canvas.drawRect(
          Rect.fromLTWH(chart.left + c * cw, chart.top, cw + 0.8, chart.height),
          Paint()..color = col,
        );
      }
      canvas.restore();
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(chart, const Radius.circular(10)),
      Paint()
        ..color = const Color(0xFF334155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final title = filterStage == null
        ? 'المقطع الأفقي المجمع (كل الأعماق)'
        : 'المقطع الأفقي — المرحلة $filterStage (${visible.first.z.toStringAsFixed(2)} م)';
    _drawText(
      canvas,
      title,
      Offset(chart.center.dx, 18),
      const Color(0xFFE2E8F0),
      12.5,
      centerX: true,
      bold: true,
    );

    // Organize vertically by stage when viewing all stages, or centered single strip
    final stages = visible.map((r) => r.stage).toSet().toList()..sort();
    for (int i = 0; i < stages.length; i++) {
      final st = stages[i];
      final rowPoints = visible.where((r) => r.stage == st).toList();
      final rowFrac = stages.length == 1 ? 0.5 : (i + 0.5) / stages.length;
      final cy = chart.top + chart.height * rowFrac;

      _drawText(
        canvas,
        'م$st (${rowPoints.first.z.toStringAsFixed(1)}م)',
        Offset(chart.left - 8, cy),
        const Color(0xFF94A3B8),
        9.5,
        alignRight: true,
      );

      final cellW = math.min(54.0, (chart.width / 8.0).clamp(28.0, 54.0));
      final cellH = stages.length == 1
          ? math.min(84.0, chart.height * 0.52)
          : math.min(34.0, (chart.height / (stages.length + 1.2)).clamp(20.0, 34.0));

      for (final r in rowPoints) {
        final cx = sx(r.x);
        final rect = Rect.fromCenter(center: Offset(cx, cy), width: cellW, height: cellH);
        hits.add(GridHit(r.id, rect));
        final isSelected = r.id == selectedId;
        final color = GeophysicalProcessor.colorForValue(r.value, settings);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));

        canvas.drawRRect(rrect, Paint()..color = color.withValues(alpha: 0.9));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = isSelected ? Colors.white : const Color(0xFF0F172A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 2.4 : 1.0,
        );
        final tc = _contrastTextColor(color);
        _drawText(
          canvas,
          r.isError ? 'ERR' : r.value.toStringAsFixed(0),
          Offset(cx, cy),
          tc,
          stages.length == 1 ? 13 : 10,
          centerX: true,
          bold: true,
        );
      }
    }

    // X axis labels
    for (int i = 0; i <= 5; i++) {
      final frac = i / 5;
      final valX = minX + (maxX - minX) * frac;
      _drawText(
        canvas,
        '${valX.toStringAsFixed(1)}م',
        Offset(chart.left + chart.width * frac, chart.bottom + 14),
        const Color(0xFF94A3B8),
        10,
        centerX: true,
      );
    }
  }

  Color _contrastTextColor(Color bg) {
    final luminance = bg.computeLuminance();
    return luminance > 0.55 ? const Color(0xFF0F172A) : Colors.white;
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    Color color,
    double size, {
    bool centerX = false,
    bool alignRight = false,
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    double dx = pos.dx;
    if (centerX) dx -= tp.width * 0.5;
    if (alignRight) dx -= tp.width;
    tp.paint(canvas, Offset(dx, pos.dy - tp.height * 0.5));
  }

  @override
  bool shouldRepaint(covariant Grid2DPainter oldDelegate) {
    return oldDelegate.readings != readings ||
        oldDelegate.settings != settings ||
        oldDelegate.spacing != spacing ||
        oldDelegate.isHorizontal != isHorizontal ||
        oldDelegate.filterStage != filterStage ||
        oldDelegate.smoothHeatmap != smoothHeatmap ||
        oldDelegate.selectedId != selectedId;
  }
}
