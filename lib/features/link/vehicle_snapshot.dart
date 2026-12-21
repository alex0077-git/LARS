import 'package:dart_mavlink/dialects/common.dart';
import 'package:lars_frontend/features/link/received_text_message.dart';

/// One battery pack as last reported by the vehicle.
class BatteryReading {
  const BatteryReading({
    required this.id,
    this.voltageV,
    this.currentA,
    this.temperatureC,
    this.remainingPercent,
    this.cellVolts = const [],
  });

  /// MAVLink battery id, usually 0-based.
  final int id;
  final double? voltageV;
  final double? currentA;
  final double? temperatureC;
  final int? remainingPercent;
  final List<double> cellVolts;

  String get label => 'B${id + 1}';
}

/// One thruster RPM as last reported by the vehicle.
class ThrusterReading {
  const ThrusterReading({required this.index, required this.rpm});

  /// 0-based ESC / thruster index.
  final int index;
  final int rpm;

  String get label => 'T${index + 1}';
  bool get isStopped => rpm == 0;
}

/// Latest vehicle picture built only from MAVLink messages that arrived.
class VehicleSnapshot {
  const VehicleSnapshot({
    this.lastHeartbeatAt,
    this.systemId,
    this.componentId,
    this.systemStatus,
    this.customMode,
    this.baseMode,
    this.batteries = const {},
    this.thrusters = const {},
    this.texts = const [],
    this.namedValues = const {},
    this.sensorsPresent,
    this.sensorsHealth,
    this.sysStatusVoltageV,
    this.sysStatusCurrentA,
  });

  final DateTime? lastHeartbeatAt;
  final int? systemId;
  final int? componentId;
  final int? systemStatus;
  final int? customMode;
  final int? baseMode;
  final Map<int, BatteryReading> batteries;
  final Map<int, ThrusterReading> thrusters;
  final List<ReceivedTextMessage> texts;
  final Map<String, double> namedValues;
  final int? sensorsPresent;
  final int? sensorsHealth;
  final double? sysStatusVoltageV;
  final double? sysStatusCurrentA;

  static const empty = VehicleSnapshot();

  List<ReceivedTextMessage> get faults =>
      texts.where((message) => message.isFault).toList(growable: false);

  String get systemStateLabel => mavStateLabel(systemStatus);

  String get modeLabel => mavModeLabel(baseMode, customMode);

  List<String> get healthFaults => sensorHealthFaults(
        present: sensorsPresent,
        health: sensorsHealth,
      );

  VehicleSnapshot copyWith({
    DateTime? lastHeartbeatAt,
    int? systemId,
    int? componentId,
    int? systemStatus,
    int? customMode,
    int? baseMode,
    Map<int, BatteryReading>? batteries,
    Map<int, ThrusterReading>? thrusters,
    List<ReceivedTextMessage>? texts,
    Map<String, double>? namedValues,
    int? sensorsPresent,
    int? sensorsHealth,
    double? sysStatusVoltageV,
    double? sysStatusCurrentA,
  }) {
    return VehicleSnapshot(
      lastHeartbeatAt: lastHeartbeatAt ?? this.lastHeartbeatAt,
      systemId: systemId ?? this.systemId,
      componentId: componentId ?? this.componentId,
      systemStatus: systemStatus ?? this.systemStatus,
      customMode: customMode ?? this.customMode,
      baseMode: baseMode ?? this.baseMode,
      batteries: batteries ?? this.batteries,
      thrusters: thrusters ?? this.thrusters,
      texts: texts ?? this.texts,
      namedValues: namedValues ?? this.namedValues,
      sensorsPresent: sensorsPresent ?? this.sensorsPresent,
      sensorsHealth: sensorsHealth ?? this.sensorsHealth,
      sysStatusVoltageV: sysStatusVoltageV ?? this.sysStatusVoltageV,
      sysStatusCurrentA: sysStatusCurrentA ?? this.sysStatusCurrentA,
    );
  }
}

String mavStateLabel(int? status) {
  switch (status) {
    case mavStateUninit:
      return 'UNINIT';
    case mavStateBoot:
      return 'BOOT';
    case mavStateCalibrating:
      return 'CALIBRATION';
    case mavStateStandby:
      return 'IDLE';
    case mavStateActive:
      return 'RUNNING';
    case mavStateCritical:
      return 'CRITICAL';
    case mavStateEmergency:
      return 'EMERGENCY';
    case mavStatePoweroff:
      return 'POWER OFF';
    case mavStateFlightTermination:
      return 'TERMINATED';
    default:
      return status == null ? '—' : 'STATE $status';
  }
}

/// Automatic or manual, only when the heartbeat flags say one of those.
LarsOperatingMode? operatingModeFromBaseMode(int? baseMode) {
  if (baseMode == null) return null;
  final manual = (baseMode & mavModeFlagManualInputEnabled) != 0;
  final auto = (baseMode & mavModeFlagAutoEnabled) != 0;
  if (auto && !manual) return LarsOperatingMode.automatic;
  if (manual && !auto) return LarsOperatingMode.manual;
  return null;
}

enum LarsOperatingMode { automatic, manual }

String mavModeLabel(int? baseMode, int? customMode) {
  if (baseMode == null) return '—';
  final manual = (baseMode & mavModeFlagManualInputEnabled) != 0;
  final auto = (baseMode & mavModeFlagAutoEnabled) != 0;
  if (manual && !auto) return 'MANUAL · Transmitter';
  if (auto && !manual) return 'AUTO · IMU';
  if (customMode != null) return 'MODE $customMode';
  return 'MODE $baseMode';
}

List<String> sensorHealthFaults({int? present, int? health}) {
  if (present == null || health == null) return const [];

  final faults = <String>[];
  void check(int bit, String label) {
    final isPresent = (present & bit) != 0;
    final isHealthy = (health & bit) != 0;
    if (isPresent && !isHealthy) faults.add(label);
  }

  check(mavSysStatusSensor3dGyro, 'IMU gyro fault');
  check(mavSysStatusSensor3dAccel, 'IMU accel fault');
  check(mavSysStatusSensor3dMag, 'IMU mag fault');
  check(mavSysStatusSensorMotorOutputs, 'Thruster output fault');
  check(mavSysStatusSensorRcReceiver, 'Transmitter receiver fault');
  check(mavSysStatusSensorBattery, 'Battery fault');
  check(mavSysStatusSensorPropulsion, 'Propulsion fault');
  return faults;
}

/// Pack voltage from BATTERY_STATUS cell fields, in volts.
double? batteryVoltageVolts(List<int> voltagesMv) {
  const unknown = 65535;
  final known = voltagesMv.where((mv) => mv > 0 && mv < unknown).toList();
  if (known.isEmpty) return null;
  if (known.length == 1) return known.first / 1000.0;
  final sumMv = known.fold<int>(0, (sum, mv) => sum + mv);
  return sumMv / 1000.0;
}

double? batteryCurrentAmps(int currentCa) {
  if (currentCa < 0) return null;
  return currentCa / 100.0;
}

double? batteryTemperatureC(int temperatureCdeg) {
  if (temperatureCdeg == 32767) return null;
  return temperatureCdeg / 100.0;
}

List<double> batteryCellVolts(List<int> voltagesMv, List<int> voltagesExtMv) {
  const unknown = 65535;
  final cells = <double>[];
  for (final mv in [...voltagesMv, ...voltagesExtMv]) {
    if (mv <= 0 || mv >= unknown) continue;
    cells.add(mv / 1000.0);
  }
  return cells;
}
