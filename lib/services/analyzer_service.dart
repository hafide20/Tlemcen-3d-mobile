import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/reading.dart';
import '../models/simulation.dart';
import '../models/survey_project.dart';

class AnalysisReport {
  final String title;
  final String sourceLabel;
  final String fullText;
  final List<String> recommendations;
  final DateTime generatedAt;
  final bool isOnlineAi;

  const AnalysisReport({
    required this.title,
    required this.sourceLabel,
    required this.fullText,
    required this.recommendations,
    required this.generatedAt,
    this.isOnlineAi = false,
  });
}

/// Provides rich offline geophysical interpretation plus optional live Gemini API analysis.
class AnalyzerService {
  /// Instant, deterministic expert Arabic report that works 100% offline.
  static AnalysisReport generateLocalExpertReport({
    required SurveyProject project,
    required List<Reading> processedReadings,
    required SurveyStats stats,
  }) {
    final buf = StringBuffer();
    final recs = <String>[];

    buf.writeln('1) الملخص الجيوفيزيائي العام');
    buf.writeln(
      'تم تحليل مشروع «${project.name}» بنوع ${project.settings.type.arabicName} '
      'وبمسافة مجسات ${(project.spacing * 100).round()} سم (أقصى عمق تقديري: ${stats.maxDepthMeters.toStringAsFixed(2)} م).',
    );
    buf.writeln(
      'بلغ عدد القراءات الصالحة ${stats.validPoints} من أصل ${stats.totalPoints} نقطة '
      '(متوسط المقاومة: ${stats.avgValue.toStringAsFixed(1)} Ω، '
      'النطاق: ${stats.minValue.toStringAsFixed(1)} إلى ${stats.maxValue.toStringAsFixed(1)} Ω).',
    );
    if (stats.errorPoints > 0) {
      buf.writeln(
        'تنبيه جودة البيانات: تم رصد ${stats.errorPoints} قراءة غير صالحة (0 أو 9999) يُنصح بإعادة قياسها.',
      );
      recs.add('أعد فحص اتصال المجسات لتصحيح ${stats.errorPoints} نقطة خطأ.');
    }

    buf.writeln('');
    buf.writeln('2) توزيع التصنيفات');
    buf.writeln('• أهداف معدنية: ${stats.metalCount} نقطة');
    buf.writeln('• فراغات / تجاويف: ${stats.voidCount} نقطة');
    buf.writeln('• رطوبة / مياه: ${stats.moistureCount} نقطة');
    buf.writeln('• تربة طبيعية: ${stats.normalCount} نقطة');

    buf.writeln('');
    buf.writeln('3) تحليل التجمعات والشواذ المكتشفة');
    if (stats.clusters.isEmpty) {
      buf.writeln(
        'لم يتم رصد أي تجمعات شاذة واضحة؛ التربة تبدو متجانسة ومستقرة وفق حدود المعايرة الحالية.',
      );
      recs.add('لا توجد مؤشرات تستدعي الحفر الفوري. يمكنك تجربة خفض حساسية التربة أو توسيع شبكة المسح.');
    } else {
      for (int i = 0; i < stats.clusters.length; i++) {
        final c = stats.clusters[i];
        buf.writeln(
          '• التجمع #${i + 1}: ${c.summaryTitle} — '
          'عدد النقاط: ${c.points.length} | '
          'الإحداثي الأفقي X ≈ ${c.centerX.toStringAsFixed(2)} م | '
          'العمق Z ≈ ${c.centerZ.toStringAsFixed(2)} م | '
          'متوسط المقاومة: ${c.avgValue.toStringAsFixed(1)} Ω.',
        );

        if (c.category == TargetCategory.metal) {
          final isStrong = c.points.length >= 2;
          buf.writeln(
            isStrong
                ? '  تقييم: تجمع معدني متماسك يشير باحتمال مرتفع إلى جسم مدفون يستحق التحقق المتقاطع.'
                : '  تقييم: شذوذ معدني مفرد؛ يُفضّل أخذ مسح عمودي متقاطع قبل الحفر.',
          );
          recs.add(
            'تحقق من الهدف المعدني عند X=${c.centerX.toStringAsFixed(2)} م وبعمق ${c.centerZ.toStringAsFixed(2)} م (${c.dominantMetal.arabicName}).',
          );
        } else if (c.category == TargetCategory.voidSpace) {
          buf.writeln(
            c.points.length >= 2
                ? '  تقييم: تجويف ممتد قد يمثل مغارة أو نفقاً أو جيب هوائي جاف.'
                : '  تقييم: ارتفاع موضعي بالمقاومة (قد يكون صخرة صماء أو فراغاً صغيراً).',
          );
          recs.add(
            'افحص الفراغ المحتمل عند X=${c.centerX.toStringAsFixed(2)} م على عمق ${c.centerZ.toStringAsFixed(2)} م بحذر.',
          );
        } else if (c.category == TargetCategory.moisture) {
          recs.add(
            'لوحظ نطاق رطوبة/مياه قرب X=${c.centerX.toStringAsFixed(2)} م بعمق ${c.centerZ.toStringAsFixed(2)} م؛ فعّل فلتر الرطوبة إن أردت عزله.',
          );
        }
      }
    }

    if (stats.clusters.isNotEmpty) {
      recs.add('يُنصح دائماً بتنفيذ خط مسح متقاطع (Cross-Line) بزاوية 90° لتأكيد الموقع ثلاثي الأبعاد.');
    }

    buf.writeln('');
    buf.writeln('4) التوصيات الختامية');
    for (final rec in recs) {
      buf.writeln('✓ $rec');
    }

    return AnalysisReport(
      title: 'التقرير الجيوفيزيائي الخبير',
      sourceLabel: 'محرك التحليل المحلي (يعمل بدون إنترنت)',
      fullText: buf.toString().trim(),
      recommendations: recs,
      generatedAt: DateTime.now(),
      isOnlineAi: false,
    );
  }

  /// Optional live call to Gemini API using the user's own key saved in settings.
  static Future<AnalysisReport> generateGeminiReport({
    required String apiKey,
    required SurveyProject project,
    required List<Reading> processedReadings,
    required SurveyStats stats,
  }) async {
    final compactData = processedReadings
        .map((r) => {
              'stage': r.stage,
              'point': r.point + 1,
              'x_m': double.parse(r.x.toStringAsFixed(2)),
              'depth_m': double.parse(r.z.toStringAsFixed(2)),
              'ohm': double.parse(r.value.toStringAsFixed(1)),
              'type': r.interpretation?.type.name ?? 'normal',
            })
        .toList();

    final prompt = '''
أنت خبير في الجيوفيزياء وتحليل المقاومة الكهربائية للأرض (نظام Pseudosection بـ 7 مراحل و28 نقطة).
اكتب تقريراً تقنياً عربياً واضحاً ومختصراً يتضمن:
1) ملخص حالة التربة ومتوسط القيم.
2) الأهداف والتجمعات الشاذة المكتشفة مع الإحداثيات (X) والعمق (Z).
3) هل المؤشرات تمثل معادن مدفونة أم فراغات أم ظواهر طبيعية/رطوبة؟
4) توصيات عملية للمسح المتقاطع والحفر.

بيانات المشروع:
- الاسم: ${project.name}
- التربة: ${project.settings.type.arabicName}
- المسافة بين المجسات: ${project.spacing.toStringAsFixed(2)} متر
- أقصى عمق: ${stats.maxDepthMeters.toStringAsFixed(2)} متر
- القراءات: ${jsonEncode(compactData)}
''';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey',
    );
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ]
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Gemini API Error (${res.statusCode})');
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final candidates = body['candidates'] as List<dynamic>? ?? [];
    final text = candidates.isNotEmpty
        ? (((candidates.first as Map<String, dynamic>)['content']
                        as Map<String, dynamic>?)?['parts'] as List<dynamic>?)
                ?.map((p) => (p as Map<String, dynamic>)['text']?.toString() ?? '')
                .join('\n') ??
            ''
        : '';

    if (text.trim().isEmpty) {
      throw Exception('لم يُرجع Gemini نصاً للتحليل.');
    }

    return AnalysisReport(
      title: 'تحليل الذكاء الاصطناعي (Gemini)',
      sourceLabel: 'Gemini API متصل عبر مفتاحك الشخصي',
      fullText: text.trim(),
      recommendations: stats.clusters
          .map((c) =>
              'راجع ${c.summaryTitle} عند X=${c.centerX.toStringAsFixed(2)} م وعمق ${c.centerZ.toStringAsFixed(2)} م.')
          .toList(),
      generatedAt: DateTime.now(),
      isOnlineAi: true,
    );
  }
}
