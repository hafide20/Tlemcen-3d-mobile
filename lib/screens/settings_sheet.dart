import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';

class SettingsSheet extends StatefulWidget {
  final SurveyController controller;

  const SettingsSheet({super.key, required this.controller});

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _geminiCtrl;

  static const List<Color> _presetSwatches = [
    Color(0xFFEF4444),
    Color(0xFFF97316),
    Color(0xFFFBBF24),
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
  ];

  @override
  void initState() {
    super.initState();
    _geminiCtrl = TextEditingController(text: widget.controller.geminiApiKey);
  }

  @override
  void dispose() {
    _geminiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final proj = ctrl.activeProject;
        final s = proj.settings;

        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (context, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderBright,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.tune, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'إعدادات المسح والمعايرة',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),

                // Probe Spacing
                _SectionLabel('المسافة بين المجسات'),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: (proj.spacing * 100).clamp(25, 150),
                        min: 25,
                        max: 150,
                        divisions: 25,
                        onChanged: (cm) => ctrl.updateSpacing(cm / 100.0),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderBright),
                      ),
                      child: Text(
                        '${(proj.spacing * 100).round()} سم',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'أقصى عمق تقديري للقياس: ${(7 * proj.spacing * 0.6).toStringAsFixed(2)} متر',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.accentEmerald),
                ),

                const SizedBox(height: 16),

                // Soil Type
                _SectionLabel('ذكاء نوع التربة'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SoilType.values.map((t) {
                    final active = s.type == t;
                    return ChoiceChip(
                      label: Text(t.arabicName),
                      selected: active,
                      selectedColor: AppColors.primary.withValues(alpha: 0.22),
                      onSelected: (_) => ctrl.updateSoilType(t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 6),
                Text(
                  s.type.description,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),

                const SizedBox(height: 16),

                // Thresholds
                _SectionLabel('حدود الكشف (أوم Ω)'),
                _ThresholdSlider(
                  label: 'حد المعدن (<)',
                  value: s.metalThreshold,
                  min: 5,
                  max: 120,
                  color: s.colors.metal,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(metalThreshold: v)),
                ),
                _ThresholdSlider(
                  label: 'حد الرطوبة (>)',
                  value: s.moistureThreshold,
                  min: 400,
                  max: 2400,
                  color: s.colors.moisture,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(moistureThreshold: v)),
                ),
                _ThresholdSlider(
                  label: 'حد الفراغ (>)',
                  value: s.voidThreshold,
                  min: 800,
                  max: 4000,
                  color: s.colors.voidColor,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(voidThreshold: v)),
                ),

                const SizedBox(height: 12),

                // Signal Processing Filters
                _SectionLabel('الفلاتر والمعالجة المتقدمة'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('فلتر عزل الرطوبة'),
                  subtitle: const Text('إخفاء نطاقات المياه لعزل الأهداف المعدنية والفراغات', style: TextStyle(fontSize: 11)),
                  value: s.moistureFilter,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(moistureFilter: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('المتوسط المتحرك (تنعيم)'),
                  subtitle: const Text('يقلل الضوضاء العشوائية بين النقاط المتجاورة', style: TextStyle(fontSize: 11)),
                  value: s.movingAverage,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(movingAverage: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('دمج التجمعات المعدنية (Plateau)'),
                  subtitle: const Text('توحيد الأهداف المتقاربة لإبراز حجم الجسم الحقيقي', style: TextStyle(fontSize: 11)),
                  value: s.plateauRendering,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(plateauRendering: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('قص الظل الرأسي (Vertical Clipping)'),
                  subtitle: const Text('منع تسرب اللون المعدني إلى الطبقات الأعمق', style: TextStyle(fontSize: 11)),
                  value: s.verticalClipping,
                  onChanged: (v) => ctrl.updateSettings(s.copyWith(verticalClipping: v)),
                ),

                const SizedBox(height: 12),

                // Custom Colors
                _SectionLabel('لوحة الألوان المخصصة'),
                _ColorRow(
                  label: 'معدن',
                  selected: s.colors.metal,
                  swatches: _presetSwatches,
                  onPick: (c) => ctrl.updateSettings(s.copyWith(colors: s.colors.copyWith(metal: c))),
                ),
                _ColorRow(
                  label: 'فراغ',
                  selected: s.colors.voidColor,
                  swatches: _presetSwatches,
                  onPick: (c) => ctrl.updateSettings(s.copyWith(colors: s.colors.copyWith(voidColor: c))),
                ),
                _ColorRow(
                  label: 'رطوبة',
                  selected: s.colors.moisture,
                  swatches: _presetSwatches,
                  onPick: (c) => ctrl.updateSettings(s.copyWith(colors: s.colors.copyWith(moisture: c))),
                ),
                _ColorRow(
                  label: 'تربة',
                  selected: s.colors.normal,
                  swatches: _presetSwatches,
                  onPick: (c) => ctrl.updateSettings(s.copyWith(colors: s.colors.copyWith(normal: c))),
                ),

                const SizedBox(height: 18),

                // Optional Gemini API Key
                _SectionLabel('مفتاح Gemini API (اختياري)'),
                TextField(
                  controller: _geminiCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    hintText: 'AIza...',
                    helperText: 'يُحفظ محلياً على جهازك فقط. التحليل المحلي يعمل بدون مفتاح.',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.save_outlined),
                      onPressed: () async {
                        await ctrl.setGeminiApiKey(_geminiCtrl.text);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم حفظ مفتاح Gemini API محلياً.')),
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _ThresholdSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final Color color;
  final ValueChanged<double> onChanged;

  const _ThresholdSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: color,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 62,
          child: Text(
            '${value.round()} Ω',
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ],
    );
  }
}

class _ColorRow extends StatelessWidget {
  final String label;
  final Color selected;
  final List<Color> swatches;
  final ValueChanged<Color> onPick;

  const _ColorRow({
    required this.label,
    required this.selected,
    required this.swatches,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: swatches.map((c) {
                  final isSel = c.toARGB32() == selected.toARGB32();
                  return GestureDetector(
                    onTap: () => onPick(c),
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: isSel
                            ? Border.all(color: Colors.white, width: 2.5)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
