import 'dart:convert';
import '../models/reading.dart';
import '../models/survey_project.dart';

class ImportResult {
  final List<double> values;
  final double? spacing;
  final SoilSettings? settings;
  final String? projectName;
  final String formatLabel;

  const ImportResult({
    required this.values,
    this.spacing,
    this.settings,
    this.projectName,
    required this.formatLabel,
  });
}

/// Handles JSON, CSV, and RES2DINV (.dat) parsing and export formatting.
class FileIoService {
  static String exportProjectJson(SurveyProject project) {
    return const JsonEncoder.withIndent('  ').convert(project.toJson());
  }

  static String exportReadingsCsv(List<Reading> processedReadings) {
    final buffer = StringBuffer();
    buffer.writeln('Stage,Point,Value,RawValue,X,Z,MetalType,Category');
    for (final r in processedReadings) {
      buffer.writeln(
        '${r.stage},${r.point + 1},${r.value.toStringAsFixed(2)},'
        '${r.rawValue.toStringAsFixed(2)},${r.x.toStringAsFixed(2)},'
        '${r.z.toStringAsFixed(2)},${r.metalType.name},'
        '${r.interpretation?.type.name ?? "normal"}',
      );
    }
    return buffer.toString();
  }

  /// Parses JSON (project export), CSV (exported or raw numbers), or RES2DINV .dat.
  static ImportResult parseImportContent(String content, String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.json')) {
      return _parseJson(content);
    } else if (lower.endsWith('.dat')) {
      return _parseDat(content);
    } else {
      return _parseCsv(content);
    }
  }

  static ImportResult _parseJson(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('ملف JSON غير صالح.');
    }
    final list = decoded['readings'];
    if (list is! List || list.length < 28) {
      throw const FormatException('يجب أن يحتوي ملف JSON على 28 قراءة على الأقل.');
    }
    final values = list.take(28).map((item) {
      if (item is Map<String, dynamic>) {
        return (item['value'] as num?)?.toDouble() ?? 0.0;
      }
      if (item is num) return item.toDouble();
      return double.tryParse(item.toString()) ?? 0.0;
    }).toList();

    final spacing = (decoded['spacing'] as num?)?.toDouble();
    final settings = decoded['settings'] is Map<String, dynamic>
        ? SoilSettings.fromJson(decoded['settings'] as Map<String, dynamic>)
        : null;

    return ImportResult(
      values: values,
      spacing: spacing?.clamp(0.25, 1.50),
      settings: settings,
      projectName: decoded['name'] as String?,
      formatLabel: 'JSON',
    );
  }

  static ImportResult _parseCsv(String content) {
    final lines = content
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      throw const FormatException('ملف CSV فارغ.');
    }

    final firstLower = lines.first.toLowerCase();
    final hasHeader =
        firstLower.contains('value') || firstLower.contains('stage');
    final values = <double>[];

    if (hasHeader) {
      for (final line in lines.skip(1)) {
        final cols = line.split(',');
        if (cols.length >= 3) {
          final v = double.tryParse(cols[2].trim());
          if (v != null) values.add(v);
        }
      }
    } else {
      for (final line in lines) {
        final parts = line.split(RegExp(r'[,;\s]+'));
        for (final p in parts) {
          final v = double.tryParse(p.trim());
          if (v != null) values.add(v);
        }
      }
    }

    if (values.length < 28) {
      throw FormatException(
        'ملف CSV غير كافٍ: تم العثور على ${values.length} قيمة والمطلوب 28.',
      );
    }

    return ImportResult(
      values: values.take(28).toList(),
      formatLabel: 'CSV',
    );
  }

  static ImportResult _parseDat(String content) {
    final lines = content
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final values = <double>[];
    for (final line in lines) {
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 3) continue;
      final nums = parts.map(double.tryParse).toList();
      if (nums.every((n) => n != null)) {
        values.add(nums.last!);
      }
    }

    if (values.length < 28) {
      throw FormatException(
        'لم يتم العثور على بيانات كافية في ملف .dat (الموجود ${values.length} والمطلوب 28).',
      );
    }

    return ImportResult(
      values: values.take(28).toList(),
      formatLabel: 'RES2DINV (.dat)',
    );
  }
}
