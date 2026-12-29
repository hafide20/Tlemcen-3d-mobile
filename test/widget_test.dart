import 'package:flutter_test/flutter_test.dart';
import 'package:geophysic_pro/main.dart';
import 'package:geophysic_pro/state/survey_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('GeoPhysic Pro boots in Arabic RTL with navigation destinations', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final controller = SurveyController();
    await controller.initialize();

    await tester.pumpWidget(GeoPhysicProApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('جيوفيزيك برو V4.0'), findsOneWidget);
    expect(find.text('عرض 3D'), findsOneWidget);
    expect(find.text('المقاطع'), findsOneWidget);
    expect(find.text('الإدخال'), findsOneWidget);
    expect(find.text('المحاكي'), findsOneWidget);
    expect(find.text('المشاريع'), findsOneWidget);
    expect(find.text('التقرير'), findsOneWidget);
  });
}
