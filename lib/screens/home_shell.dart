import 'package:material_ui/material_ui.dart';
import '../state/survey_controller.dart';
import '../theme/app_theme.dart';
import 'data_entry_screen.dart';
import 'grid_view_screen.dart';
import 'projects_screen.dart';
import 'report_screen.dart';
import 'settings_sheet.dart';
import 'simulator_screen.dart';
import 'visualizer_3d_screen.dart';

class HomeShell extends StatefulWidget {
  final SurveyController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      builder: (_) => SettingsSheet(controller: widget.controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        if (!ctrl.isLoaded) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 16),
                  Text(
                    'جاري تشغيل جيوفيزيك برو V4.0...',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        final isWide = MediaQuery.sizeOf(context).width >= 820;

        final screens = [
          Visualizer3DScreen(controller: ctrl),
          GridViewScreen(controller: ctrl),
          DataEntryScreen(controller: ctrl),
          SimulatorScreen(controller: ctrl),
          ProjectsScreen(
            controller: ctrl,
            onProjectOpened: () => setState(() => _selectedIndex = 0),
          ),
          ReportScreen(controller: ctrl, onOpenSettings: _openSettings),
        ];

        const destinations = [
          (icon: Icons.view_in_ar_outlined, activeIcon: Icons.view_in_ar, label: 'عرض 3D'),
          (icon: Icons.grid_on_outlined, activeIcon: Icons.grid_on, label: 'المقاطع'),
          (icon: Icons.edit_note_outlined, activeIcon: Icons.edit_note, label: 'الإدخال'),
          (icon: Icons.usb_outlined, activeIcon: Icons.usb, label: 'المحاكي'),
          (icon: Icons.folder_outlined, activeIcon: Icons.folder, label: 'المشاريع'),
          (icon: Icons.analytics_outlined, activeIcon: Icons.analytics, label: 'التقرير'),
        ];

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 12,
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.layers, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'جيوفيزيك برو V4.0',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        ctrl.activeProject.name,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              // Live Arduino status indicator
              InkWell(
                onTap: () => setState(() => _selectedIndex = 3),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: (ctrl.isStreaming
                            ? AppColors.accentEmerald
                            : ctrl.isSimConnected
                                ? AppColors.primary
                                : AppColors.bgCardElevated)
                        .withValues(alpha: ctrl.isSimConnected ? 0.2 : 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: ctrl.isStreaming
                          ? AppColors.accentEmerald
                          : ctrl.isSimConnected
                              ? AppColors.primary
                              : AppColors.borderBright,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ctrl.isStreaming
                              ? AppColors.accentEmerald
                              : ctrl.isSimConnected
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        ctrl.isStreaming
                            ? 'بث حي'
                            : ctrl.isSimConnected
                                ? 'متصل'
                                : 'محاكي',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _openSettings,
                tooltip: 'إعدادات المسح والمعايرة',
                icon: const Icon(Icons.tune),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: isWide
              ? Row(
                  children: [
                    NavigationRail(
                      backgroundColor: AppColors.bgSurface,
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: (i) => setState(() => _selectedIndex = i),
                      labelType: NavigationRailLabelType.all,
                      indicatorColor: AppColors.primary.withValues(alpha: 0.16),
                      destinations: destinations
                          .map(
                            (d) => NavigationRailDestination(
                              icon: Icon(d.icon),
                              selectedIcon: Icon(d.activeIcon, color: AppColors.primary),
                              label: Text(d.label, style: const TextStyle(fontSize: 11)),
                            ),
                          )
                          .toList(),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedIndex,
                        children: screens,
                      ),
                    ),
                  ],
                )
              : IndexedStack(
                  index: _selectedIndex,
                  children: screens,
                ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) => setState(() => _selectedIndex = i),
                  destinations: destinations
                      .map(
                        (d) => NavigationDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.activeIcon),
                          label: d.label,
                        ),
                      )
                      .toList(),
                ),
        );
      },
    );
  }
}
