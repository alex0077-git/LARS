import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lars_frontend/app.dart';
import 'package:lars_frontend/features/connect/connect_screen.dart';

import 'fake_lars_link.dart';

Future<void> _openConnect(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1280, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(app);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App starts on the Connect page', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    expect(find.byType(ConnectScreen), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
    expect(find.text('Connect to the vehicle'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Load Assisted Rotary Stabilising System'),
      findsOneWidget,
    );
    expect(find.text('LARS'), findsNothing);
    expect(find.textContaining('Raspberry'), findsNothing);
    expect(find.textContaining('Pi HEARTBEAT'), findsNothing);
    expect(find.textContaining('operator HEARTBEAT'), findsOneWidget);
    expect(find.bySemanticsLabel('Fuselage Innovations'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('fuselage-logo'))).dx,
      lessThan(32),
    );
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
  });

  testWidgets(
      'Connect stays on this page when the operator heartbeat never arrives',
      (tester) async {
    await _openConnect(
      tester,
      LarsApp(link: FakeLarsLink(connectSucceeds: false)),
    );
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectScreen), findsOneWidget);
    expect(find.text('No operator HEARTBEAT in 12s.'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('An operator heartbeat marks Connect done and stays on Connect',
      (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectScreen), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Heartbeat LIVE'), findsOneWidget);
    expect(find.text('sys 1 / comp 1'), findsOneWidget);
    expect(find.text('RUNNING'), findsOneWidget);
  });

  testWidgets('Disconnect returns Connect to the idle state', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect'), findsWidgets);
    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('Connect screen builds on its own', (tester) async {
    await _openConnect(
      tester,
      MaterialApp(home: ConnectScreen(link: FakeLarsLink())),
    );
    expect(find.text('Connect'), findsOneWidget);
  });
}
