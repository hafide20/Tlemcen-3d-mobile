import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../models/reading.dart';
import '../models/simulation.dart';
import '../models/survey_project.dart';
import '../services/analyzer_service.dart';
import '../services/arduino_simulator.dart';
import '../services/file_io_service.dart';
import '../services/processing.dart';
import '../services/storage_service.dart';

class SurveyController extends ChangeNotifier {
  final StorageService _storage = StorageService();
  final ArduinoSimulatorService _simulator = ArduinoSimulatorService();

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  List<SurveyProject> _projects = [];
  List<SurveyProject> get projects => List.unmodifiable(_projects);

  String _activeProjectId = '';
  SurveyProject get activeProject {
    return _projects.firstWhere(
      (p) => p.id == _activeProjectId,
      orElse: () => _projects.first,
    );
  }

  List<Reading> _processedReadings = [];
  List<Reading> get processedReadings => _processedReadings;

  SurveyStats _stats = const SurveyStats(
    totalPoints: 28,
    validPoints: 28,
    errorPoints: 0,
    minValue: 0,
    maxValue: 0,
    avgValue: 0,
    maxDepthMeters: 4.2,
    surveyLengthMeters: 7.5,
    metalCount: 0,
    voidCount: 0,
    moistureCount: 0,
    normalCount: 28,
    clusters: [],
  );
  SurveyStats get stats => _stats;

  // Currently selected point ID (for interactive 3D / 2D inspection)
  int? _selectedReadingId;
  int? get selectedReadingId => _selectedReadingId;

  Reading? get selectedReading {
    if (_selectedReadingId == null) return null;
    try {
      return _processedReadings.firstWhere((r) => r.id == _selectedReadingId);
    } catch (_) {
      return null;
    }
  }

  // Arduino Simulator state
  bool _isSimConnected = false;
  bool get isSimConnected => _isSimConnected;
  bool _isStreaming = false;
  bool get isStreaming => _isStreaming;
  SimulationScenario _simScenario = SimulationScenario.mixed;
  SimulationScenario get simScenario => _simScenario;
  double _simNoise = 0.06;
  double get simNoise => _simNoise;
  int _simIntervalMs = 450;
  int get simIntervalMs => _simIntervalMs;
  int _baudRate = 9600;
  int get baudRate => _baudRate;
  int _streamCursor = 0;
  int get streamCursor => _streamCursor;
  List<double> _pendingFrame = [];
  Timer? _streamTimer;
  final List<SerialLogEntry> _serialLogs = [];
  List<SerialLogEntry> get serialLogs => List.unmodifiable(_serialLogs);

  // Analysis Report state
  AnalysisReport? _lastReport;
  AnalysisReport? get lastReport => _lastReport;
  bool _isAnalyzing = false;
  bool get isAnalyzing => _isAnalyzing;
  String _geminiApiKey = '';
  String get geminiApiKey => _geminiApiKey;

  Future<void> initialize() async {
    if (_isLoaded) return;
    _projects = await _storage.loadProjects();
    final savedActiveId = await _storage.loadActiveProjectId();
    _geminiApiKey = await _storage.loadGeminiApiKey();

    if (savedActiveId != null && _projects.any((p) => p.id == savedActiveId)) {
      _activeProjectId = savedActiveId;
    } else {
      _activeProjectId = _projects.first.id;
    }

    _reprocess();
    _isLoaded = true;
    _addLog('جاهز للاتصال بمحاكي الأردوينو (USB / Serial Simulation).',
        isIncoming: false);
    notifyListeners();
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    super.dispose();
  }

  void _reprocess() {
    final proj = activeProject;
    _processedReadings = GeophysicalProcessor.processAll(
      proj.rawReadings,
      proj.settings,
      proj.spacing,
    );
    _stats = GeophysicalProcessor.computeStats(_processedReadings, proj.spacing);
  }

  void _replaceActiveProject(SurveyProject updated, {bool persist = true}) {
    final idx = _projects.indexWhere((p) => p.id == _activeProjectId);
    if (idx == -1) return;
    _projects[idx] = updated.copyWith(updatedAt: DateTime.now());
    _reprocess();
    notifyListeners();
    if (persist) {
      unawaited(_storage.saveProjects(_projects));
    }
  }

  // --- Selection ---
  void selectReading(int? id) {
    _selectedReadingId = id;
    notifyListeners();
  }

  // --- Readings & Settings Updates ---
  void updateReading(int id, double value) {
    final safe = value.isFinite ? value.clamp(0.0, 9999.0) : 0.0;
    final updatedReadings = activeProject.rawReadings
        .map((r) => r.id == id ? r.copyWith(value: safe, rawValue: safe) : r)
        .toList();
    _replaceActiveProject(activeProject.copyWith(rawReadings: updatedReadings));
  }

  void applyValues(List<double> values, {String? logNote}) {
    final nextReadings = createGridFromValues(values);
    _replaceActiveProject(activeProject.copyWith(rawReadings: nextReadings));
    if (logNote != null) {
      _addLog(logNote, isIncoming: false);
    }
  }

  void applyPresetScenario(SimulationScenario scenario) {
    final vals =
        _simulator.generateScenarioValues(scenario, noisePercent: _simNoise);
    applyValues(vals, logNote: 'تم تطبيق نموذج: ${scenario.arabicName}');
    _lastReport = null;
  }

  void clearAllReadings() {
    final zeros = List<double>.filled(28, 0.0);
    _replaceActiveProject(
      activeProject.copyWith(rawReadings: createGridFromValues(zeros)),
    );
    _lastReport = null;
    notifyListeners();
  }

  void updateSpacing(double spacingMeters) {
    final safe = spacingMeters.clamp(0.25, 1.50);
    _replaceActiveProject(activeProject.copyWith(spacing: safe));
  }

  void updateSoilType(SoilType soilType) {
    final nextSettings = activeProject.settings.applySoilTypeDefaults(soilType);
    _replaceActiveProject(activeProject.copyWith(settings: nextSettings));
  }

  void updateSettings(SoilSettings nextSettings) {
    _replaceActiveProject(activeProject.copyWith(settings: nextSettings));
  }

  // --- Multi-Project CRUD ---
  void selectProject(String id) {
    if (!_projects.any((p) => p.id == id)) return;
    _activeProjectId = id;
    _selectedReadingId = null;
    _lastReport = null;
    _reprocess();
    notifyListeners();
    unawaited(_storage.saveActiveProjectId(id));
  }

  SurveyProject createProject({
    required String name,
    String location = '',
    String notes = '',
    SoilType soilType = SoilType.normal,
    double spacing = 1.0,
    SimulationScenario? initialScenario,
  }) {
    final now = DateTime.now();
    final values = initialScenario != null
        ? _simulator.generateScenarioValues(initialScenario, noisePercent: 0.04)
        : List<double>.filled(28, 200.0);
    final proj = SurveyProject(
      id: 'proj_${now.microsecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'مسح جديد' : name.trim(),
      location: location.trim(),
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      spacing: spacing.clamp(0.25, 1.50),
      settings: const SoilSettings().applySoilTypeDefaults(soilType),
      rawReadings: createGridFromValues(values),
    );
    _projects = [proj, ..._projects];
    _activeProjectId = proj.id;
    _selectedReadingId = null;
    _lastReport = null;
    _reprocess();
    notifyListeners();
    unawaited(_storage.saveProjects(_projects));
    unawaited(_storage.saveActiveProjectId(proj.id));
    return proj;
  }

  void updateProjectMeta({
    required String id,
    required String name,
    String? location,
    String? notes,
  }) {
    final idx = _projects.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    final current = _projects[idx];
    _projects[idx] = current.copyWith(
      name: name.trim().isEmpty ? current.name : name.trim(),
      location: location ?? current.location,
      notes: notes ?? current.notes,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    unawaited(_storage.saveProjects(_projects));
  }

  void duplicateProject(String id) {
    final src = _projects.firstWhere((p) => p.id == id);
    final now = DateTime.now();
    final copy = src.copyWith(
      id: 'proj_${now.microsecondsSinceEpoch}',
      name: '${src.name} (نسخة)',
      createdAt: now,
      updatedAt: now,
      rawReadings: src.rawReadings.map((r) => r.copyWith()).toList(),
    );
    _projects = [copy, ..._projects];
    _activeProjectId = copy.id;
    _reprocess();
    notifyListeners();
    unawaited(_storage.saveProjects(_projects));
    unawaited(_storage.saveActiveProjectId(copy.id));
  }

  bool deleteProject(String id) {
    if (_projects.length <= 1) return false;
    _projects.removeWhere((p) => p.id == id);
    if (_activeProjectId == id) {
      _activeProjectId = _projects.first.id;
      _selectedReadingId = null;
      _lastReport = null;
      _reprocess();
      unawaited(_storage.saveActiveProjectId(_activeProjectId));
    }
    notifyListeners();
    unawaited(_storage.saveProjects(_projects));
    return true;
  }

  // --- Import / Export ---
  String exportActiveProjectJson() =>
      FileIoService.exportProjectJson(activeProject);

  String exportActiveReadingsCsv() =>
      FileIoService.exportReadingsCsv(_processedReadings);

  ImportResult importFileContent(String content, String fileName) {
    final result = FileIoService.parseImportContent(content, fileName);
    var updated = activeProject.copyWith(
      rawReadings: createGridFromValues(result.values),
      spacing: result.spacing ?? activeProject.spacing,
      settings: result.settings ?? activeProject.settings,
    );
    _replaceActiveProject(updated);
    _lastReport = null;
    _addLog('تم استيراد ${result.values.length} قراءة من ملف ${result.formatLabel}.',
        isIncoming: false);
    return result;
  }

  // --- Arduino Simulator ---
  void setSimScenario(SimulationScenario scenario) {
    _simScenario = scenario;
    if (_isStreaming) {
      _pendingFrame =
          _simulator.generateScenarioValues(scenario, noisePercent: _simNoise);
    }
    notifyListeners();
  }

  void setSimNoise(double noise) {
    _simNoise = noise.clamp(0.0, 0.25);
    notifyListeners();
  }

  void setSimIntervalMs(int ms) {
    _simIntervalMs = ms.clamp(120, 1500);
    if (_isStreaming) {
      _restartTimer();
    }
    notifyListeners();
  }

  void setBaudRate(int baud) {
    _baudRate = baud;
    _addLog('تم ضبط معدل النقل إلى $baud baud.', isIncoming: false);
    notifyListeners();
  }

  void connectSimulator() {
    _isSimConnected = true;
    _addLog('✓ متصل بمنفذ المحاكاة COM-SIM @ $_baudRate baud', isIncoming: false);
    notifyListeners();
  }

  void disconnectSimulator() {
    stopStream();
    _isSimConnected = false;
    _addLog('تم قطع الاتصال بمنفذ المحاكاة.', isIncoming: false, isWarning: true);
    notifyListeners();
  }

  void startStream() {
    if (!_isSimConnected) {
      connectSimulator();
    }
    _pendingFrame = _simulator.generateScenarioValues(
      _simScenario,
      noisePercent: _simNoise,
    );
    _streamCursor = 0;
    _isStreaming = true;
    _addLog('>> START_SCAN [mode=${_simScenario.name}, 28pts]', isIncoming: false);
    _restartTimer();
    notifyListeners();
  }

  void stopStream() {
    _streamTimer?.cancel();
    _streamTimer = null;
    if (_isStreaming) {
      _isStreaming = false;
      _addLog('|| تم إيقاف البث الحي عند النقطة $_streamCursor/28',
          isIncoming: false, isWarning: true);
      notifyListeners();
    }
  }

  void _restartTimer() {
    _streamTimer?.cancel();
    _streamTimer = Timer.periodic(
      Duration(milliseconds: _simIntervalMs),
      (_) => _emitNextPoint(),
    );
  }

  void _emitNextPoint() {
    if (_pendingFrame.isEmpty || _streamCursor >= 28) {
      _addLog(
        '<< FRAME_COMPLETE: ${_simulator.formatCsvFrame(_pendingFrame)}',
        isIncoming: true,
      );
      _streamCursor = 0;
      _pendingFrame = _simulator.generateScenarioValues(
        _simScenario,
        noisePercent: _simNoise,
      );
      notifyListeners();
      return;
    }

    final idx = _streamCursor;
    final val = _pendingFrame[idx];
    final reading = activeProject.rawReadings[idx];
    updateReading(idx, val);
    _addLog(
      '<< S${reading.stage}:P${reading.point + 1} = ${val.toStringAsFixed(1)} Ω',
      isIncoming: true,
    );
    _streamCursor++;
    notifyListeners();
  }

  void sendSingleBurstFrame() {
    if (!_isSimConnected) {
      connectSimulator();
    }
    final frame = _simulator.generateScenarioValues(
      _simScenario,
      noisePercent: _simNoise,
    );
    applyValues(frame);
    _lastReport = null;
    _addLog('<< RX[28]: ${_simulator.formatCsvFrame(frame)}', isIncoming: true);
    notifyListeners();
  }

  void injectRandomAnomaly() {
    final rng = math.Random();
    final id = rng.nextInt(28);
    final isMetal = rng.nextBool();
    final val = isMetal
        ? (12 + rng.nextDouble() * 24)
        : (2300 + rng.nextDouble() * 1100);
    final rounded = double.parse(val.toStringAsFixed(1));
    updateReading(id, rounded);
    final r = activeProject.rawReadings[id];
    _addLog(
      '! حقن شذوذ ${isMetal ? "معدني" : "فراغ"} في S${r.stage}:P${r.point + 1} = $rounded Ω',
      isIncoming: false,
      isWarning: true,
    );
    notifyListeners();
  }

  bool ingestRawSerialText(String rawText) {
    final values = _simulator.parseSerialFrame(rawText);
    if (values.length < 28) {
      _addLog(
        '! إطار غير مكتمل (${values.length}/28 قيمة) - لم يتم التطبيق.',
        isIncoming: false,
        isWarning: true,
      );
      notifyListeners();
      return false;
    }
    final trimmed = values.take(28).toList();
    applyValues(trimmed);
    _lastReport = null;
    _addLog('<< RAW_PARSE OK (28 نقطة)', isIncoming: true);
    notifyListeners();
    return true;
  }

  void clearLogs() {
    _serialLogs.clear();
    notifyListeners();
  }

  void _addLog(String message, {bool isIncoming = true, bool isWarning = false}) {
    _serialLogs.insert(
      0,
      SerialLogEntry(
        timestamp: DateTime.now(),
        message: message,
        isIncoming: isIncoming,
        isWarning: isWarning,
      ),
    );
    if (_serialLogs.length > 80) {
      _serialLogs.removeRange(80, _serialLogs.length);
    }
  }

  // --- AI / Report ---
  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    await _storage.saveGeminiApiKey(_geminiApiKey);
    notifyListeners();
  }

  void generateLocalReport() {
    _lastReport = AnalyzerService.generateLocalExpertReport(
      project: activeProject,
      processedReadings: _processedReadings,
      stats: _stats,
    );
    notifyListeners();
  }

  Future<AnalysisReport> runSmartAnalysis({bool preferGemini = false}) async {
    _isAnalyzing = true;
    notifyListeners();
    try {
      if (preferGemini && _geminiApiKey.isNotEmpty) {
        final report = await AnalyzerService.generateGeminiReport(
          apiKey: _geminiApiKey,
          project: activeProject,
          processedReadings: _processedReadings,
          stats: _stats,
        );
        _lastReport = report;
        return report;
      }
      final local = AnalyzerService.generateLocalExpertReport(
        project: activeProject,
        processedReadings: _processedReadings,
        stats: _stats,
      );
      _lastReport = local;
      return local;
    } catch (_) {
      final fallback = AnalyzerService.generateLocalExpertReport(
        project: activeProject,
        processedReadings: _processedReadings,
        stats: _stats,
      );
      _lastReport = AnalysisReport(
        title: fallback.title,
        sourceLabel: 'محرك التحليل المحلي (تعذر الاتصال بـ Gemini حالياً)',
        fullText: fallback.fullText,
        recommendations: fallback.recommendations,
        generatedAt: fallback.generatedAt,
        isOnlineAi: false,
      );
      return _lastReport!;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }
}
