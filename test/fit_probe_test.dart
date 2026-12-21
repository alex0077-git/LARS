import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lars_frontend/app.dart';

import 'fake_lars_link.dart';

Future<void> _pumpAt(
  WidgetTester tester,
  Size size, {
  FakeViewPadding padding = FakeViewPadding.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sizes = <Size>[
    Size(1280, 720),
    Size(1024, 640),
    Size(960, 540),
    Size(914, 411),
    Size(800, 360),
    Size(740, 360),
    Size(1280, 800),
    Size(640, 360),
    Size(1024, 720),
    Size(900, 800),
  ];

  for (final size in sizes) {
    testWidgets('Connect and ground fit at ${size.width}x${size.height}',
        (tester) async {
      final reports = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        reports.add(details.toString());
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
      final compact = !(size.width >= 1200 && size.height >= 640) &&
          (size.height < 700 || size.width < 1000);
      final phoneFill = size.height < 520;
      await _pumpAt(
        tester,
        size,
        padding: phoneFill
            ? const FakeViewPadding(top: 24, bottom: 24)
            : FakeViewPadding.zero,
      );
      tester.takeException();
      expect(reports, isEmpty, reason: reports.join('\n'));

      await tester.tap(find.text('Mock connect'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.byKey(const Key('vehicle-page')), findsOneWidget);
      tester.takeException();
      expect(reports, isEmpty, reason: reports.join('\n'));

      final detailsLabel =
          phoneFill || compact ? 'Details' : 'More Battery Details';
      await tester.tap(find.text(detailsLabel));
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Details overflow at $size',
      );
    });
  }
}
