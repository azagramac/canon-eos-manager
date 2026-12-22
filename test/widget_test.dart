import 'package:canon_eos_450d_manager/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Renderiza CanonEos450dApp con las 5 secciones', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CanonEos450dApp());
    await tester.pump();

    expect(find.text('Canon EOS 450D'), findsWidgets);
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('SD / PTP'), findsOneWidget);
    expect(find.text('Control'), findsOneWidget);
    expect(find.text('Imagen'), findsOneWidget);
    expect(find.text('Diagnóstico'), findsWidgets);

    // Flush async Process.run timers cleanly in test teardown.
    await tester.pump(const Duration(seconds: 2));
  });
}
