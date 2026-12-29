import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/cube_3d_painter.dart';

class Visualizer3DScreen extends StatefulWidget {
  final SurveyController controller;

  const Visualizer3DScreen({super.key, required this.controller});

  @override
  State<Visualizer3DScreen> createState() => _Visualizer3DScreenState();
}

class _Visualizer3DScreenState extends State<Visualizer3DScreen> {
  double _yaw = -0.52;
  double _pitch = 0.42;
  double _zoom = 1.0;
  Offset _pan = Offset.zero;

  double _startZoom = 1.0;
  Offset _lastFocal = Offset.zero;

  bool _showHeatmap = true;
  bool _showBadges = true;
  bool _showGrid = true;
  bool _showLegend = true;

  List<VoxelHit> _hits = const [];

  void _setCameraPreset(String preset) {
    setState(() {
      _pan = Offset.zero;
      switch (preset) {
        case 'iso':
          _yaw = -0.52;
          _pitch = 0.42;
          _zoom = 1.0;
          break;
        case 'front':
          _yaw = 0.0;
          _pitch = 0.0;
          _zoom = 1.08;
          break;
        case 'top':
          _yaw = 0.0;
          _pitch = 1.32;
          _zoom = 0.95;
          break;
        case 'side':
          _yaw = 1.35;
          _pitch = 0.12;
          _zoom = 1.0;
          break;
      }
    });
  }

  void _handleTapUp(TapUpDetails details) {
    final tap = details.localPosition;
    // Check closest-to-camera hit first
    final sorted = List<VoxelHit>.from(_hits)
      ..sort((a, b) => b.depth.compareTo(a.depth));
    for (final h in sorted) {
      if ((tap - h.center).distance <= h.radius) {
        widget.controller.selectReading(
          widget.controller.selectedReadingId == h.readingId ? null : h.readingId,
        );
        return;
      }
    }
    widget.controller.selectReading(null);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final settings = ctrl.activeProject.settings;
    final selected = ctrl.selectedReading;
    final stats = ctrl.stats;

    return Column(
      children: [
        // Top compact KPI strip
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                StatBadge(
                  label: 'أهداف معدنية',
                  value: '${stats.metalCount} نقطة',
                  color: settings.colors.metal,
                  icon: Icons.radar,
                ),
                const SizedBox(width: 8),
                StatBadge(
                  label: 'فراغات / مغارات',
                  value: '${stats.voidCount} نقطة',
                  color: settings.colors.voidColor,
                  icon: Icons.blur_circular,
                ),
                const SizedBox(width: 8),
                StatBadge(
                  label: 'أقصى عمق',
                  value: '${stats.maxDepthMeters.toStringAsFixed(2)} م',
                  color: AppColors.accentEmerald,
                  icon: Icons.vertical_align_bottom,
                ),
                const SizedBox(width: 8),
                StatBadge(
                  label: 'نوع التربة',
                  value: settings.type.shortName,
                  color: AppColors.primary,
                  icon: Icons.layers,
                ),
              ],
            ),
          ),
        ),

        // Main interactive 3D Viewport
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderBright),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: _handleTapUp,
                        onScaleStart: (details) {
                          _startZoom = _zoom;
                          _lastFocal = details.localFocalPoint;
                        },
                        onScaleUpdate: (details) {
                          setState(() {
                            final delta = details.localFocalPoint - _lastFocal;
                            _lastFocal = details.localFocalPoint;
                            if (details.pointerCount >= 2) {
                              _zoom = (_startZoom * details.scale).clamp(0.55, 2.8);
                              _pan += delta;
                            } else {
                              _yaw = (_yaw + delta.dx * 0.011) % (math.pi * 2);
                              _pitch = (_pitch - delta.dy * 0.01).clamp(-0.6, 1.42);
                            }
                          });
                        },
                        child: CustomPaint(
                          painter: Cube3DPainter(
                            readings: ctrl.processedReadings,
                            settings: settings,
                            spacing: ctrl.activeProject.spacing,
                            yaw: _yaw,
                            pitch: _pitch,
                            zoom: _zoom,
                            pan: _pan,
                            selectedId: ctrl.selectedReadingId,
                            showHeatmapPlane: _showHeatmap,
                            showBadges: _showBadges,
                            showDepthGrid: _showGrid,
                            onHitsUpdated: (hits) => _hits = hits,
                          ),
                        ),
                      ),
                    ),

                    // Hint chip (top start)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.bgSurface.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderBright),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.touch_app, size: 14, color: AppColors.primary),
                            SizedBox(width: 6),
                            Text(
                              'اسحب للتدوير • اضغط على أي مكعب للتفاصيل',
                              style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Camera toolbar (top left)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.bgSurface.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderBright),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _IconAction(
                              icon: Icons.refresh,
                              tooltip: 'إعادة ضبط الكاميرا',
                              onTap: () => _setCameraPreset('iso'),
                            ),
                            _IconAction(
                              icon: Icons.zoom_in,
                              tooltip: 'تقريب',
                              onTap: () => setState(() => _zoom = (_zoom * 1.15).clamp(0.55, 2.8)),
                            ),
                            _IconAction(
                              icon: Icons.zoom_out,
                              tooltip: 'تبعيد',
                              onTap: () => setState(() => _zoom = (_zoom * 0.87).clamp(0.55, 2.8)),
                            ),
                            const SizedBox(height: 2),
                            _IconAction(
                              icon: Icons.gradient,
                              tooltip: 'خلفية حرارية',
                              active: _showHeatmap,
                              onTap: () => setState(() => _showHeatmap = !_showHeatmap),
                            ),
                            _IconAction(
                              icon: Icons.label_outline,
                              tooltip: 'رموز المعادن',
                              active: _showBadges,
                              onTap: () => setState(() => _showBadges = !_showBadges),
                            ),
                            _IconAction(
                              icon: Icons.grid_on,
                              tooltip: 'شبكة العمق',
                              active: _showGrid,
                              onTap: () => setState(() => _showGrid = !_showGrid),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Camera presets bar (bottom right if no selected card)
                    if (selected == null)
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: Wrap(
                          spacing: 6,
                          children: [
                            _PresetButton('منظور', () => _setCameraPreset('iso')),
                            _PresetButton('أمامي', () => _setCameraPreset('front')),
                            _PresetButton('علوي', () => _setCameraPreset('top')),
                            _PresetButton('جانبي', () => _setCameraPreset('side')),
                          ],
                        ),
                      ),

                    // Floating legend toggle (bottom left if no selected card)
                    if (selected == null)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: _showLegend
                            ? GestureDetector(
                                onTap: () => setState(() => _showLegend = false),
                                child: ColorLegendCard(settings: settings),
                              )
                            : FloatingActionButton.small(
                                heroTag: 'legend_toggle',
                                backgroundColor: AppColors.bgSurface,
                                foregroundColor: AppColors.primary,
                                onPressed: () => setState(() => _showLegend = true),
                                child: const Icon(Icons.palette_outlined),
                              ),
                      ),

                    // Selected point inspector overlay
                    if (selected != null)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: ReadingInspectorCard(
                          reading: selected,
                          settings: settings,
                          onClose: () => ctrl.selectReading(null),
                          onEditValue: (val) => ctrl.updateReading(selected.id, val),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Quick transparency bar at bottom
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          color: AppColors.bgSurface.withValues(alpha: 0.7),
          child: Row(
            children: [
              const Icon(Icons.opacity, size: 16, color: AppColors.accentEmerald),
              const SizedBox(width: 8),
              const Text(
                'شفافية التربة',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              Expanded(
                child: Slider(
                  value: settings.soilTransparency.clamp(0.05, 1.0),
                  min: 0.05,
                  max: 1.0,
                  activeColor: AppColors.accentEmerald,
                  onChanged: (val) {
                    ctrl.updateSettings(settings.copyWith(soilTransparency: val));
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '${(settings.soilTransparency * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.accentEmerald,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _IconAction({
    required this.icon,
    required this.tooltip,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: active ? AppColors.primary.withValues(alpha: 0.2) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 18,
            color: active ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetButton(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgSurface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderBright),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
