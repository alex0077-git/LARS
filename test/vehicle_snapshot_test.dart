import 'package:dart_mavlink/dialects/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lars_frontend/features/link/mavlink_text.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

void main() {
  test('MAVLink text stops at the first zero byte', () {
    expect(decodeMavlinkText([72, 101, 108, 108, 111, 0, 9]), 'Hello');
  });

  test('Heartbeat state and mode labels follow MAVLink flags', () {
    expect(mavStateLabel(mavStateActive), 'RUNNING');
    expect(mavStateLabel(mavStateStandby), 'IDLE');
    expect(mavStateLabel(mavStateCalibrating), 'CALIBRATION');
    expect(
      mavModeLabel(mavModeFlagManualInputEnabled, 0),
      'MANUAL · Transmitter',
    );
    expect(mavModeLabel(mavModeFlagAutoEnabled, 0), 'AUTO · IMU');
    expect(
      operatingModeFromBaseMode(mavModeFlagManualInputEnabled),
      LarsOperatingMode.manual,
    );
    expect(
      operatingModeFromBaseMode(mavModeFlagAutoEnabled),
      LarsOperatingMode.automatic,
    );
  });

  test('Battery helpers use only values the pack actually sent', () {
    expect(batteryVoltageVolts([52400, 65535, 65535]), 52.4);
    expect(batteryCurrentAmps(1620), 16.2);
    expect(batteryCurrentAmps(-1), isNull);
    expect(batteryTemperatureC(32767), isNull);
  });
}
