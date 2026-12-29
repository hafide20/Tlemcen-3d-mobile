import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/reading.dart';
import '../models/simulation.dart';
import '../models/survey_project.dart';
import 'arduino_simulator.dart';

/// Persists multiple geophysical survey projects and app preferences locally.
class StorageService {
  static const String _projectsKey = 'geophysic_pro_projects_v4';
  static const String _activeProjectIdKey = 'geophysic_pro_active_project_v4';
  static const String _geminiApiKey = 'geophysic_pro_gemini_key_v4';

  Future<List<SurveyProject>> loadProjects() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_projectsKey);
    if (raw == null || raw.isEmpty) {
      final seeds = _createSeedProjects();
      await saveProjects(seeds);
      return seeds;
    }

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final projects = list
          .map((e) => SurveyProject.fromJson(e as Map<String, dynamic>))
          .toList();
      if (projects.isEmpty) {
        final seeds = _createSeedProjects();
        await saveProjects(seeds);
        return seeds;
      }
      return projects;
    } catch (_) {
      final seeds = _createSeedProjects();
      await saveProjects(seeds);
      return seeds;
    }
  }

  Future<void> saveProjects(List<SurveyProject> projects) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(projects.map((p) => p.toJson()).toList());
    await prefs.setString(_projectsKey, encoded);
  }

  Future<String?> loadActiveProjectId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeProjectIdKey);
  }

  Future<void> saveActiveProjectId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeProjectIdKey, id);
  }

  Future<String> loadGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_geminiApiKey) ?? '';
  }

  Future<void> saveGeminiApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiApiKey, key.trim());
  }

  List<SurveyProject> _createSeedProjects() {
    final sim = ArduinoSimulatorService(seed: 2026);
    final now = DateTime.now();

    return [
      SurveyProject(
        id: 'proj_tlemcen_01',
        name: 'مسح هضبة لالة ستي',
        location: 'تلمسان - القطاع الشمالي',
        notes: 'مسح تجريبي مختلط يظهر هدفاً معدنياً متوسط العمق مع تجويف جانبي ورطوبة.',
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(hours: 3)),
        spacing: 1.0,
        settings: const SoilSettings(type: SoilType.normal),
        rawReadings: createGridFromValues(
          sim.generateScenarioValues(SimulationScenario.mixed, noisePercent: 0.04),
        ),
      ),
      SurveyProject(
        id: 'proj_ainfezza_02',
        name: 'استكشاف مغارة عين فزة',
        location: 'تلمسان - شرق المدينة',
        notes: 'تربة صخرية جيرية مع مؤشرات قوية لتجويف عميق في المراحل 4-7.',
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 1)),
        spacing: 1.2,
        settings: const SoilSettings().applySoilTypeDefaults(SoilType.rock),
        rawReadings: createGridFromValues(
          sim.generateScenarioValues(SimulationScenario.deepVoid, noisePercent: 0.04),
        ),
      ),
      SurveyProject(
        id: 'proj_water_03',
        name: 'مسح طبقة مائية',
        location: 'السهل الفلاحي - تلمسان',
        notes: 'دراسة منسوب المياه الجوفية في تربة طينية رملية.',
        createdAt: now.subtract(const Duration(days: 9)),
        updatedAt: now.subtract(const Duration(days: 4)),
        spacing: 0.85,
        settings: const SoilSettings(type: SoilType.normal),
        rawReadings: createGridFromValues(
          sim.generateScenarioValues(SimulationScenario.waterTable, noisePercent: 0.03),
        ),
      ),
    ];
  }
}
