import 'package:material_ui/material_ui.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/grid_2d_painter.dart';

class GridViewScreen extends StatefulWidget {
  final SurveyController controller;

  const GridViewScreen({super.key, required this.controller});

  @override
  State<GridViewScreen> createState() => _GridViewScreenState();
}

class _GridViewScreenState extends State<GridViewScreen> {
  bool _isHorizontal = false;
  int? _stageFilter; // null = all depths
  List<GridHit> _hits = const [];

  void _handleTap(TapUpDetails details) {
    final pos = details.localPosition;
    for (final h in _hits.reversed) {
      if (h.rect.contains(pos)) {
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

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // Controls row
          Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.view_stream_outlined, size: 18),
                      label: Text('مقطع جانبي'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.grid_view_outlined, size: 18),
                      label: Text('مقطع أفقي'),
                    ),
                  ],
                  selected: {_isHorizontal},
                  onSelectionChanged: (set) {
                    setState(() => _isHorizontal = set.first);
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: const Text('خريطة حرارية', style: TextStyle(fontSize: 11.5)),
                selected: settings.smoothHeatmap,
                selectedColor: AppColors.primary.withValues(alpha: 0.2),
                checkmarkColor: AppColors.primary,
                onSelected: (val) {
                  ctrl.updateSettings(settings.copyWith(smoothHeatmap: val));
                },
              ),
            ],
          ),

          if (_isHorizontal) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('كل الأعماق'),
                    selected: _stageFilter == null,
                    onSelected: (_) => setState(() => _stageFilter = null),
                  ),
                  const SizedBox(width: 6),
                  for (int st = 1; st <= 7; st++) ...[
                    ChoiceChip(
                      label: Text(
                        'م$st (${(st * ctrl.activeProject.spacing * 0.6).toStringAsFixed(1)}م)',
                      ),
                      selected: _stageFilter == st,
                      onSelected: (_) => setState(() => _stageFilter = st),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Main 2D Canvas
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderBright),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: _handleTap,
                  child: CustomPaint(
                    painter: Grid2DPainter(
                      readings: ctrl.processedReadings,
                      settings: settings,
                      spacing: ctrl.activeProject.spacing,
                      isHorizontal: _isHorizontal,
                      filterStage: _stageFilter,
                      smoothHeatmap: settings.smoothHeatmap,
                      selectedId: ctrl.selectedReadingId,
                      onHitsUpdated: (hits) => _hits = hits,
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          if (selected != null)
            ReadingInspectorCard(
              reading: selected,
              settings: settings,
              onClose: () => ctrl.selectReading(null),
              onEditValue: (val) => ctrl.updateReading(selected.id, val),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: ColorLegendCard(settings: settings, compact: true),
            ),
        ],
      ),
    );
  }
}
