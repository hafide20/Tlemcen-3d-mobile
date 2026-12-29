import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/reading.dart';
import '../models/simulation.dart';
import '../models/survey_project.dart';
import '../services/processing.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';

class ProjectsScreen extends StatefulWidget {
  final SurveyController controller;
  final VoidCallback onProjectOpened;

  const ProjectsScreen({
    super.key,
    required this.controller,
    required this.onProjectOpened,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String _query = '';

  Future<void> _showCreateDialog() async {
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    SoilType soilType = SoilType.normal;
    SimulationScenario scenario = SimulationScenario.mixed;
    double spacingCm = 100;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('إنشاء مشروع مسح جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المشروع',
                    hintText: 'مثال: مسح الموقع الغربي',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الموقع / المنطقة',
                    hintText: 'تلمسان - إحداثيات اختيارية',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<SoilType>(
                  initialValue: soilType,
                  dropdownColor: AppColors.bgCardElevated,
                  decoration: const InputDecoration(labelText: 'نوع التربة'),
                  items: SoilType.values
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.arabicName)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => soilType = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<SimulationScenario>(
                  initialValue: scenario,
                  dropdownColor: AppColors.bgCardElevated,
                  decoration: const InputDecoration(labelText: 'بيانات البداية'),
                  items: SimulationScenario.values
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.arabicName)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => scenario = v);
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  'المسافة بين المجسات: ${spacingCm.round()} سم',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                Slider(
                  value: spacingCm,
                  min: 25,
                  max: 150,
                  divisions: 25,
                  onChanged: (v) => setDialogState(() => spacingCm = v),
                ),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'ملاحظات ميدانية'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إنشاء وفتح'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      widget.controller.createProject(
        name: nameCtrl.text,
        location: locCtrl.text,
        notes: notesCtrl.text,
        soilType: soilType,
        spacing: spacingCm / 100.0,
        initialScenario: scenario,
      );
      widget.onProjectOpened();
    }
  }

  Future<void> _showRenameDialog(SurveyProject project) async {
    final nameCtrl = TextEditingController(text: project.name);
    final locCtrl = TextEditingController(text: project.location);
    final notesCtrl = TextEditingController(text: project.notes);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل بيانات المشروع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'اسم المشروع'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: locCtrl,
              decoration: const InputDecoration(labelText: 'الموقع'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'ملاحظات'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true) {
      widget.controller.updateProjectMeta(
        id: project.id,
        name: nameCtrl.text,
        location: locCtrl.text,
        notes: notesCtrl.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final filtered = ctrl.projects.where((p) {
      if (_query.trim().isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.location.toLowerCase().contains(q) ||
          p.settings.type.arabicName.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'ابحث عن مشروع أو منطقة...',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _showCreateDialog,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('مشروع جديد'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: filtered.length,
            itemBuilder: (context, idx) {
              final p = filtered[idx];
              final isActive = p.id == ctrl.activeProject.id;
              final processed = GeophysicalProcessor.processAll(
                p.rawReadings,
                p.settings,
                p.spacing,
              );
              final stats = GeophysicalProcessor.computeStats(processed, p.spacing);
              final dateStr =
                  '${p.updatedAt.year}/${p.updatedAt.month.toString().padLeft(2, '0')}/${p.updatedAt.day.toString().padLeft(2, '0')}';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : AppColors.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive ? AppColors.primary : AppColors.border,
                    width: isActive ? 1.5 : 1.0,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    ctrl.selectProject(p.id);
                    widget.onProjectOpened();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  if (isActive) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentEmerald
                                            .withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'نشط',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.accentEmerald,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Text(
                                      p.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: Colors.white,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              color: AppColors.bgCardElevated,
                              onSelected: (action) async {
                                if (action == 'rename') {
                                  await _showRenameDialog(p);
                                } else if (action == 'duplicate') {
                                  ctrl.duplicateProject(p.id);
                                } else if (action == 'copy_json') {
                                  ctrl.selectProject(p.id);
                                  await Clipboard.setData(
                                    ClipboardData(text: ctrl.exportActiveProjectJson()),
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نسخ ملف JSON للمشروع.'),
                                      ),
                                    );
                                  }
                                } else if (action == 'delete') {
                                  final ok = ctrl.deleteProject(p.id);
                                  if (!ok && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('لا يمكن حذف المشروع الوحيد.'),
                                      ),
                                    );
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'rename', child: Text('تعديل البيانات')),
                                PopupMenuItem(value: 'duplicate', child: Text('نسخ المشروع')),
                                PopupMenuItem(value: 'copy_json', child: Text('تصدير JSON (نسخ)')),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف', style: TextStyle(color: AppColors.accentRed)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (p.location.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.place_outlined,
                                  size: 14, color: AppColors.textMuted),
                              const SizedBox(width: 4),
                              Text(
                                p.location,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (p.notes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            p.notes,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _Tag(p.settings.type.shortName, AppColors.primary),
                            _Tag('مسافة ${(p.spacing * 100).round()} سم', AppColors.textSecondary),
                            _Tag('عمق ${stats.maxDepthMeters.toStringAsFixed(1)} م', AppColors.accentEmerald),
                            if (stats.metalCount > 0)
                              _Tag('${stats.metalCount} معدن', AppColors.accentRed),
                            if (stats.voidCount > 0)
                              _Tag('${stats.voidCount} فراغ', AppColors.accentBlue),
                            _Tag(dateStr, AppColors.textMuted),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;

  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
