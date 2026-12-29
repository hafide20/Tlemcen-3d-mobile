import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../models/reading.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ReportScreen extends StatelessWidget {
  final SurveyController controller;
  final VoidCallback onOpenSettings;

  const ReportScreen({
    super.key,
    required this.controller,
    required this.onOpenSettings,
  });

  Future<void> _shareText(BuildContext context, String text, String title) async {
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, title: title),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم نسخ التقرير إلى الحافظة.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    final stats = ctrl.stats;
    final settings = ctrl.activeProject.settings;
    final report = ctrl.lastReport;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // KPI Summary Grid
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatBadge(
              label: 'متوسط المقاومة',
              value: '${stats.avgValue.toStringAsFixed(1)} Ω',
              color: AppColors.primary,
              icon: Icons.analytics_outlined,
            ),
            StatBadge(
              label: 'أدنى / أعلى قيمة',
              value: '${stats.minValue.toStringAsFixed(0)} - ${stats.maxValue.toStringAsFixed(0)} Ω',
              color: AppColors.accentAmber,
              icon: Icons.show_chart,
            ),
            StatBadge(
              label: 'أهداف معدنية',
              value: '${stats.metalCount} نقطة',
              color: settings.colors.metal,
              icon: Icons.radar,
            ),
            StatBadge(
              label: 'فراغات / تجاويف',
              value: '${stats.voidCount} نقطة',
              color: settings.colors.voidColor,
              icon: Icons.blur_circular,
            ),
            StatBadge(
              label: 'رطوبة / مياه',
              value: '${stats.moistureCount} نقطة',
              color: settings.colors.moisture,
              icon: Icons.water_drop_outlined,
            ),
            StatBadge(
              label: 'التجمعات المكتشفة',
              value: '${stats.clusters.length}',
              color: AppColors.accentPurple,
              icon: Icons.hub_outlined,
            ),
          ],
        ),

        const SizedBox(height: 16),

        // AI Analysis Action Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.accentPurple.withValues(alpha: 0.22),
                AppColors.primaryDark.withValues(alpha: 0.18),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.accentPurple.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.accentPurple.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.psychology, color: AppColors.accentPurple),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التحليل الجيوفيزيائي الذكي',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'تقرير محلي فوري بدون إنترنت أو تحليل Gemini المتقدم',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: ctrl.isAnalyzing
                        ? null
                        : () => ctrl.runSmartAnalysis(preferGemini: false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPurple,
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('توليد تقرير خبير (محلي)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: ctrl.isAnalyzing
                        ? null
                        : () {
                            if (ctrl.geminiApiKey.isEmpty) {
                              onOpenSettings();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('أضف مفتاح Gemini API في الإعدادات لتفعيل التحليل السحابي.'),
                                ),
                              );
                            } else {
                              ctrl.runSmartAnalysis(preferGemini: true);
                            }
                          },
                    icon: const Icon(Icons.cloud_outlined, size: 18),
                    label: Text(
                      ctrl.geminiApiKey.isEmpty
                          ? 'إعداد Gemini API'
                          : 'تحليل عبر Gemini',
                    ),
                  ),
                ],
              ),
              if (ctrl.isAnalyzing) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(color: AppColors.accentPurple),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Detected Clusters
        const Text(
          'التجمعات والشواذ المكتشفة',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (stats.clusters.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_outline, color: AppColors.accentEmerald),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'التربة تبدو متجانسة بدون تجمعات شاذة حالياً.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else
          ...stats.clusters.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final c = entry.value;
            final color = c.category == TargetCategory.metal
                ? settings.colors.metal
                : c.category == TargetCategory.voidSpace
                    ? settings.colors.voidColor
                    : settings.colors.moisture;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '#$idx',
                      style: TextStyle(color: color, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.summaryTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${c.points.length} نقاط • X ≈ ${c.centerX.toStringAsFixed(2)} م • العمق ≈ ${c.centerZ.toStringAsFixed(2)} م',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${c.avgValue.toStringAsFixed(0)} Ω',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            );
          }),

        // Generated Report Card
        if (report != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderBright),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            report.sourceLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.accentPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: report.fullText));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم نسخ نص التقرير.')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 19),
                      tooltip: 'نسخ التقرير',
                    ),
                    IconButton(
                      onPressed: () =>
                          _shareText(context, report.fullText, report.title),
                      icon: const Icon(Icons.share, size: 19),
                      tooltip: 'مشاركة التقرير',
                    ),
                  ],
                ),
                const Divider(height: 18),
                SelectableText(
                  report.fullText,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.65,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Export Actions
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _shareText(
                context,
                ctrl.exportActiveReadingsCsv(),
                'بيانات CSV - ${ctrl.activeProject.name}',
              ),
              icon: const Icon(Icons.table_chart_outlined, size: 18),
              label: const Text('مشاركة CSV'),
            ),
            OutlinedButton.icon(
              onPressed: () => _shareText(
                context,
                ctrl.exportActiveProjectJson(),
                'مشروع JSON - ${ctrl.activeProject.name}',
              ),
              icon: const Icon(Icons.code, size: 18),
              label: const Text('مشاركة JSON'),
            ),
          ],
        ),
      ],
    );
  }
}
