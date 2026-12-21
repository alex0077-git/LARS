import 'package:flutter/foundation.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

export 'package:lars_frontend/features/link/vehicle_snapshot.dart'
    show LarsOperatingMode;

/// Ground-station link. Screens read this; they never open a COM port themselves.
abstract class LarsLink extends ChangeNotifier {
  static const Duration heartbeatFreshFor = Duration(seconds: 2);
  static const Duration heartbeatWait = Duration(seconds: 12);
  static const List<int> commonBaudRates = [
    9600,
    19200,
    38400,
    57600,
    115200,
    230400,
    460800,
    921600,
  ];

  List<String> get ports;
  String? get selectedPort;
  int get baudRate;
  bool get isPortOpen;
  bool get isVehicleLinked;
  bool get hasFreshHeartbeat;
  String? get error;
  String get linkStatusLabel;
  int get rxByteCount;
  int get heartbeatCount;
  VehicleSnapshot get snapshot;

  /// True only for the on-screen preview link, never for the operator COM link.
  bool get isPreview => false;

  void refreshPorts();
  void selectPort(String? port);
  void setBaudRate(int baud);

  /// Opens the port and succeeds only after a vehicle HEARTBEAT arrives.
  Future<bool> connectAndWaitForHeartbeat();

  Future<void> disconnect();

  /// Asks the operator to switch Automatic or Manual. The shown mode still
  /// follows the next heartbeat.
  Future<bool> setOperatingMode(LarsOperatingMode mode);

  /// Asks the operator to disarm. True only after the operator accepts.
  Future<bool> emergencyShutdown();

  /// Asks the operator to restart after a shutdown. True only after accept.
  Future<bool> restartSystem();

  bool get isEmergencyShutdown;
}
