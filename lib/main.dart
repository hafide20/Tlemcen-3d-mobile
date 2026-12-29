import 'package:material_ui/material_ui.dart';
import 'screens/home_shell.dart';
import 'state/survey_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = SurveyController();
  controller.initialize();
  runApp(GeoPhysicProApp(controller: controller));
}

class GeoPhysicProApp extends StatelessWidget {
  final SurveyController controller;

  const GeoPhysicProApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'جيوفيزيك برو V4.0',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HomeShell(controller: controller),
      ),
    );
  }
}
