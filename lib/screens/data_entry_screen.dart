import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../models/simulation.dart';
import '../services/processing.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';

class DataEntryScreen extends StatelessWidget {
  final SurveyController controller;

  const DataEntryScreen({super.key, required this.controller});

  Future<void> _importFile(BuildContext context) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'csv', 'dat', 'txt'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      final imported = controller.importFileContent(content, file.name);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم استيراد 28 قراءة بنجاح (${imported.formatLabel})')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed.withValues(alpha: 0.9),
            content: Text('تعذر الاستيراد: $e'),
          ),
        );
      }
    }
  }

  Future<void> _copyExport(BuildContext context, String format) async {
    final text = format == 'json'
        ? controller.exportActiveProjectJson()
        : controller.exportActiveReadingsCsv();
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            format == 'json'
                ? 'تم نسخ بيانات المشروع (JSON) إلى الحافظة.'
                : 'تم نسخ جدول القراءات (CSV) إلى الحافظة.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح جميع القراءات؟'),
        content: const Text('سيتم تصفير كافة القراءات (28 نقطة) في المشروع النشط.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('مسح الكل'),
          ),
        ],
      ),
    );
    if (ok == true) {
      controller.clearAllReadings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final processed = controller.processedReadings;
    final settings = controller.activeProject.settings;
    final spacing = controller.activeProject.spacing;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // Action Toolbar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: () => _importFile(context),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('استيراد JSON/CSV/DAT'),
            ),
            OutlinedButton.icon(
              onPressed: () => _copyExport(context, 'csv'),
              icon: const Icon(Icons.table_chart_outlined, size: 18),
              label: const Text('نسخ CSV'),
            ),
            OutlinedButton.icon(
              onPressed: () => _copyExport(context, 'json'),
              icon: const Icon(Icons.code, size: 18),
              label: const Text('نسخ JSON'),
            ),
            OutlinedButton.icon(
              onPressed: () => _confirmClear(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentRed,
                side: BorderSide(color: AppColors.accentRed.withValues(alpha: 0.45)),
              ),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('تصفير الكل'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Quick Scenario Presets
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_fix_high, size: 16, color: AppColors.primary),
                  SizedBox(width: 6),
                  Text(
                    'نماذج جاهزة للتجربة السريعة',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _PresetChip('مختلط', () => controller.applyPresetScenario(SimulationScenario.mixed)),
                  _PresetChip('هدف ذهب', () => controller.applyPresetScenario(SimulationScenario.goldTarget)),
                  _PresetChip('فراغ عميق', () => controller.applyPresetScenario(SimulationScenario.deepVoid)),
                  _PresetChip('مياه/رطوبة', () => controller.applyPresetScenario(SimulationScenario.waterTable)),
                  _PresetChip('حديد سطحي', () => controller.applyPresetScenario(SimulationScenario.ironDebris)),
                  _PresetChip('تربة نقية', () => controller.applyPresetScenario(SimulationScenario.cleanSoil)),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Helper banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primaryDark.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: AppColors.primary),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'اضغط على أي نقطة لتعديل مقاومتها (Ω). يتغير لون الإطار فوراً حسب التصنيف الجيوفيزيائي.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 7 Triangular Stages
        for (int stage = 1; stage <= 7; stage++) ...[
          Builder(
            builder: (context) {
              final stageReadings =
                  processed.where((r) => r.stage == stage).toList();
              final depthM = stage * spacing * 0.6;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.primary.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            '$stage',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'المرحلة $stage — ${stageReadings.length} نقاط',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.accentEmerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'عمق ${depthM.toStringAsFixed(2)} م',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.accentEmerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: stageReadings.map((r) {
                        final color =
                            GeophysicalProcessor.colorForValue(r.value, settings);
                        final isErr = r.isError;
                        return InkWell(
                          onTap: () => _editReadingDialog(context, r),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 82,
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                            decoration: BoxDecoration(
                              color: isErr
                                  ? AppColors.accentRed.withValues(alpha: 0.12)
                                  : color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isErr
                                    ? AppColors.accentRed
                                    : color.withValues(alpha: 0.7),
                                width: 1.3,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'ن${r.point + 1}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    if (r.metalType != MetalType.none) ...[
                                      const SizedBox(width: 4),
                                      Text(
                                        r.metalType.symbol,
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          color: AppColors.accentAmber,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                    if (isErr) ...[
                                      const SizedBox(width: 3),
                                      const Icon(
                                        Icons.error_outline,
                                        size: 11,
                                        color: AppColors.accentRed,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isErr ? 'خطأ' : r.rawValue.toStringAsFixed(0),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: isErr ? AppColors.accentRed : Colors.white,
                                  ),
                                ),
                                Text(
                                  isErr ? '${r.rawValue.toInt()}' : 'Ω',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Future<void> _editReadingDialog(BuildContext context, Reading r) async {
    final textCtrl = TextEditingController(text: r.rawValue.toStringAsFixed(1));
    final updated = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تعديل المرحلة ${r.stage} • نقطة ${r.point + 1}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'الموقع: X = ${r.x.toStringAsFixed(2)} م | العمق: ${r.z.toStringAsFixed(2)} م',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'قيمة المقاومة الكهربائية',
                suffixText: 'أوم (Ω)',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                ActionChip(
                  label: const Text('ذهب 28Ω'),
                  onPressed: () => textCtrl.text = '28',
                ),
                ActionChip(
                  label: const Text('تربة 210Ω'),
                  onPressed: () => textCtrl.text = '210',
                ),
                ActionChip(
                  label: const Text('رطوبة 1400Ω'),
                  onPressed: () => textCtrl.text = '1400',
                ),
                ActionChip(
                  label: const Text('فراغ 2600Ω'),
                  onPressed: () => textCtrl.text = '2600',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = double.tryParse(textCtrl.text.trim());
              if (v != null) Navigator.pop(ctx, v);
            },
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );
    if (updated != null) {
      controller.updateReading(r.id, updated);
    }
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetChip(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      backgroundColor: AppColors.bgSurface,
      side: const BorderSide(color: AppColors.borderBright),
      onPressed: onTap,
    );
  }
}
