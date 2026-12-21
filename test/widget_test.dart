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

Future<void> _finishFold(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1000));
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
    expect(find.byKey(const Key('hover-drone')), findsNothing);
    expect(find.byKey(const Key('vehicle-page')), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const Key('fuselage-logo'))).dx,
      lessThan(32),
    );
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Mock connect'), findsOneWidget);
    expect(find.byKey(const Key('preview-banner')), findsNothing);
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
    expect(find.text('Connect to the vehicle'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-page')), findsNothing);
  });

  testWidgets(
      'An operator heartbeat folds Connect onto the vehicle page',
      (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await _finishFold(tester);
    expect(find.byKey(const Key('vehicle-page')), findsOneWidget);
    expect(find.text('Connect to the vehicle'), findsNothing);
    expect(find.text('Disconnect'), findsOneWidget);
    expect(find.text('Heartbeat LIVE'), findsOneWidget);
    expect(find.text('B1'), findsOneWidget);
    expect(find.text('B6'), findsOneWidget);
    expect(find.text('52.4 V'), findsOneWidget);
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('T4'), findsOneWidget);
    expect(find.text('1450 rpm'), findsOneWidget);
    expect(find.text('SYSTEM ERROR LOG'), findsOneWidget);
    expect(find.text('Hello 0'), findsOneWidget);
    expect(find.text('cpu_temp  48.5'), findsOneWidget);
    expect(find.text('B2'), findsOneWidget);
    expect(find.text('MODE SELECTION'), findsOneWidget);
    expect(find.text('AUTOMATIC MODE'), findsOneWidget);
    expect(find.text('MANUAL MODE'), findsOneWidget);
    expect(find.text('BATTERY STATUS'), findsOneWidget);
    expect(find.text('THRUSTER CONTROL'), findsOneWidget);
    expect(find.text('EMERGENCY SHUTDOWN'), findsWidgets);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('More Battery Details shows all 6 packs', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await _finishFold(tester);
    await tester.tap(find.text('More Battery Details'));
    await tester.pump();
    expect(find.text('Battery Diagnostics'), findsOneWidget);
    expect(find.text('Battery 1'), findsOneWidget);
    expect(find.text('Battery 6'), findsOneWidget);
    expect(find.text('4.10 4.11'), findsWidgets);
    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(find.text('MODE SELECTION'), findsOneWidget);
  });

  testWidgets('Automatic mode can be selected on the ground page', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await _finishFold(tester);
    await tester.tap(find.text('AUTOMATIC MODE'));
    await tester.pump();
    expect(find.text('Confirm mode change'), findsOneWidget);
    expect(find.text('MANUAL · Transmitter'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.text('MANUAL · Transmitter'), findsOneWidget);
    expect(find.text('AUTO · IMU'), findsNothing);

    await tester.tap(find.text('AUTOMATIC MODE'));
    await tester.pump();
    await tester.tap(find.text('Change mode'));
    await tester.pump();
    expect(find.text('AUTO · IMU'), findsOneWidget);
  });

  testWidgets('Mock connect folds onto the preview vehicle page', (tester) async {
    await _openConnect(
      tester,
      LarsApp(link: FakeLarsLink(ports: const [], connectSucceeds: false)),
    );
    await tester.tap(find.text('Mock connect'));
    await _finishFold(tester);
    expect(find.byKey(const Key('vehicle-page')), findsOneWidget);
    expect(find.byKey(const Key('preview-banner')), findsOneWidget);
    expect(find.text('Preview'), findsWidgets);
    expect(find.text('B1'), findsOneWidget);
    expect(find.text('B6'), findsOneWidget);
    expect(find.text('50.9 V'), findsOneWidget);
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('T4'), findsOneWidget);
    expect(find.text('1471 rpm'), findsOneWidget);
    expect(find.text('0 rpm'), findsOneWidget);
    expect(find.text('OFF'), findsOneWidget);
    expect(find.text('CHARGING'), findsOneWidget);
    expect(find.text('SYSTEM ERROR LOG'), findsOneWidget);
    expect(find.text('B6'), findsOneWidget);
    expect(find.text('MODE SELECTION'), findsOneWidget);
    expect(
      find.text('Preview log: battery 2 temperature high'),
      findsOneWidget,
    );
    expect(find.text('Preview log: thruster 3 fault'), findsOneWidget);
    expect(find.text('Heartbeat LIVE'), findsNothing);
  });

  testWidgets('Disconnect from preview folds back to Connect', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Mock connect'));
    await _finishFold(tester);
    await tester.tap(find.text('Disconnect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Connect to the vehicle'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-page')), findsNothing);
    expect(find.byKey(const Key('preview-banner')), findsNothing);
  });

  testWidgets('Disconnect folds back to Connect', (tester) async {
    await _openConnect(tester, LarsApp(link: FakeLarsLink()));
    await tester.tap(find.text('Connect'));
    await _finishFold(tester);
    await tester.tap(find.text('Disconnect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Connect to the vehicle'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.byKey(const Key('vehicle-page')), findsNothing);
  });

  testWidgets('Connect screen builds on its own', (tester) async {
    await _openConnect(
      tester,
      MaterialApp(home: ConnectScreen(link: FakeLarsLink())),
    );
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('Phone landscape keeps Connect and the ground page on one screen',
      (tester) async {
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 2400 / 914;
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpWidget(
      LarsApp(
        link: FakeLarsLink(
          ports: const [],
          initialError: 'This phone blocked the serial port list.',
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Connect to the vehicle'), findsOneWidget);
    expect(find.text('Mock connect'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Status')).dy,
      greaterThan(tester.getBottomLeft(find.text('Mock connect')).dy),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Mock connect'));
    await _finishFold(tester);
    expect(find.byKey(const Key('vehicle-page')), findsOneWidget);
    expect(find.text('B1'), findsOneWidget);
    expect(find.text('B6'), findsOneWidget);
    expect(find.text('T1'), findsOneWidget);
    expect(find.text('T4'), findsOneWidget);
    expect(find.text('MODE SELECTION'), findsOneWidget);
    expect(find.text('SYSTEM ERROR LOG'), findsOneWidget);
    expect(find.text('EMERGENCY SHUTDOWN'), findsWidgets);
    expect(find.text('CHARGING'), findsOneWidget);
    expect(find.text('RUNNING'), findsOneWidget);
    expect(find.text('MANUAL · Transmitter'), findsOneWidget);
    expect(find.textContaining('cpu_temp'), findsOneWidget);
    expect(find.text('Preview log: thruster 3 fault'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
