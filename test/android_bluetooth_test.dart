import 'package:dart_mavlink/dialects/common.dart';
import 'package:dart_mavlink/mavlink.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lars_frontend/features/link/mavlink_link_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methods = MethodChannel('lars/bluetooth');
  const events = MethodChannel('lars/bluetooth/events');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<String> calls;
  late bool permission;
  late List<Map<String, String>> devices;
  int? connectionId;

  setUp(() {
    calls = [];
    permission = true;
    devices = [
      {'name': 'T12', 'address': '00:11:22:33:44:55'},
    ];
    connectionId = null;

    messenger.setMockMethodCallHandler(events, (call) async => null);
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'requestPermission':
          return permission;
        case 'pairedDevices':
          return devices;
        case 'connect':
          connectionId = (call.arguments as Map)['connectionId'] as int;
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockMethodCallHandler(events, null);
  });

  Future<void> sendEvent(Map<String, Object> event) async {
    await messenger.handlePlatformMessage(
      events.name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'connectionId': connectionId,
        ...event,
      }),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
  }

  test('Android startup does not list serial ports', () {
    final link = MavlinkLinkService(useBluetooth: true);
    addTearDown(link.dispose);
    link.refreshPorts();
    expect(link.error, isNull);
    expect(calls, isEmpty);
  });

  test('Denied Bluetooth permission gives a Bluetooth error', () async {
    permission = false;
    final link = MavlinkLinkService(useBluetooth: true);
    addTearDown(link.dispose);

    expect(await link.connectAndWaitForHeartbeat(), isFalse);
    expect(link.error, contains('Allow Bluetooth access'));
    expect(calls, isNot(contains('pairedDevices')));
    expect(link.isVehicleLinked, isFalse);
  });

  test('No paired devices asks the user to pair the T12', () async {
    devices = [];
    final link = MavlinkLinkService(useBluetooth: true);
    addTearDown(link.dispose);

    expect(await link.connectAndWaitForHeartbeat(), isFalse);
    expect(link.error, contains('Pair the T12'));
    expect(calls, isNot(contains('connect')));
  });

  test('Bluetooth connects only after the operator heartbeat arrives', () async {
    final link = MavlinkLinkService(useBluetooth: true);
    addTearDown(link.dispose);

    final connection = link.connectAndWaitForHeartbeat();
    for (var i = 0; i < 20 && connectionId == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(connectionId, isNotNull);
    expect(link.isVehicleLinked, isFalse);

    final heartbeat = MavlinkFrame.v2(
      0,
      1,
      1,
      Heartbeat(
        customMode: 0,
        type: mavTypeGeneric,
        autopilot: mavAutopilotInvalid,
        baseMode: mavModeFlagManualInputEnabled,
        systemStatus: mavStateActive,
        mavlinkVersion: 3,
      ),
    );
    await sendEvent({'type': 'data', 'bytes': heartbeat.serialize()});

    expect(await connection, isTrue);
    expect(link.isVehicleLinked, isTrue);
    expect(link.snapshot.systemId, 1);
    expect(link.heartbeatCount, 1);
    expect(link.selectedPort, contains('T12'));
    expect(calls, contains('write'));

    await sendEvent({'type': 'disconnected'});
    expect(link.isVehicleLinked, isFalse);
    expect(link.error, contains('Bluetooth disconnected'));
  });
}
