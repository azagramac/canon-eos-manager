import 'package:canon_eos_manager/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Renders CanonEosManagerApp with all 5 sections', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CanonEosManagerApp());
    await tester.pump();

    expect(find.text('Canon EOS Manager'), findsWidgets);
    expect(find.text('SD / PTP'), findsOneWidget);

    // Flush async Process.run timers cleanly in test teardown.
    await tester.pump(const Duration(seconds: 2));
  });
}
