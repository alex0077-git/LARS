import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/received_text_message.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

/// Screen preview only. Lets the ground page be viewed without an operator.
class PreviewLarsLink extends LarsLink {
  String? _selectedPort = 'Preview';
  int _baudRate = 115200;
  bool _isVehicleLinked = false;
  bool _shutdown = false;
  VehicleSnapshot _snapshot = VehicleSnapshot.empty;

  @override
  bool get isPreview => true;

  @override
  List<String> get ports => const ['Preview'];

  @override
  String? get selectedPort => _selectedPort;

  @override
  int get baudRate => _baudRate;

  @override
  bool get isPortOpen => _isVehicleLinked;

  @override
  bool get isVehicleLinked => _isVehicleLinked;

  @override
  bool get hasFreshHeartbeat => _isVehicleLinked;

  @override
  String? get error => null;

  @override
  String get linkStatusLabel => _isVehicleLinked ? 'Preview' : 'Disconnected';

  @override
  int get rxByteCount => 0;

  @override
  int get heartbeatCount => _isVehicleLinked ? 1 : 0;

  @override
  VehicleSnapshot get snapshot => _snapshot;

  @override
  void refreshPorts() {}

  @override
  void selectPort(String? port) {
    _selectedPort = port;
    notifyListeners();
  }

  @override
  void setBaudRate(int baud) {
    _baudRate = baud;
    notifyListeners();
  }

  @override
  Future<bool> connectAndWaitForHeartbeat() async {
    _isVehicleLinked = true;
    _snapshot = _previewSnapshot();
    notifyListeners();
    return true;
  }

  @override
  Future<void> disconnect() async {
    _isVehicleLinked = false;
    _shutdown = false;
    _snapshot = VehicleSnapshot.empty;
    notifyListeners();
  }

  @override
  bool get isEmergencyShutdown => _shutdown;

  @override
  Future<bool> setOperatingMode(LarsOperatingMode mode) async {
    if (!_isVehicleLinked || _shutdown) return false;
    final flag = mode == LarsOperatingMode.automatic ? 4 : 64;
    _snapshot = _snapshot.copyWith(baseMode: flag);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> emergencyShutdown() async {
    if (!_isVehicleLinked || _shutdown) return false;
    _shutdown = true;
    final stopped = <int, ThrusterReading>{
      for (final entry in _snapshot.thrusters.entries)
        entry.key: ThrusterReading(index: entry.value.index, rpm: 0),
    };
    _snapshot = _snapshot.copyWith(
      systemStatus: 6,
      thrusters: stopped,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<bool> restartSystem() async {
    if (!_shutdown) return false;
    _shutdown = false;
    _snapshot = _previewSnapshot();
    notifyListeners();
    return true;
  }
}

VehicleSnapshot _previewSnapshot() {
  final now = DateTime.now();
  return VehicleSnapshot(
    lastHeartbeatAt: now,
    systemId: 1,
    componentId: 1,
    systemStatus: 4,
    customMode: 0,
    baseMode: 64,
    batteries: {
      for (var id = 0; id < 6; id++)
        id: BatteryReading(
          id: id,
          voltageV: 52.4 - id * 0.3,
          // B2 is charging in the preview so the charging shadow can be seen.
          currentA: id == 1 ? -3.4 : 8.2 - id * 0.4,
          temperatureC: 31 + id.toDouble(),
          remainingPercent: 76 - id * 3,
          cellVolts: const [4.10, 4.11, 4.09, 4.12],
        ),
    },
    thrusters: {
      0: const ThrusterReading(index: 0, rpm: 1450),
      1: const ThrusterReading(index: 1, rpm: 1462),
      2: const ThrusterReading(index: 2, rpm: 0),
      3: const ThrusterReading(index: 3, rpm: 1471),
    },
    texts: [
      ReceivedTextMessage(
        text: 'Preview log: operator heartbeat accepted',
        severity: 6,
        systemId: 1,
        componentId: 1,
        receivedAt: now,
      ),
      ReceivedTextMessage(
        text: 'Preview log: battery 2 temperature high',
        severity: 3,
        systemId: 1,
        componentId: 1,
        receivedAt: now,
      ),
      ReceivedTextMessage(
        text: 'Preview log: thruster 3 fault',
        severity: 3,
        systemId: 1,
        componentId: 1,
        receivedAt: now,
      ),
    ],
    namedValues: const {'cpu_temp': 48.5, 'bus_volt': 52.1},
  );
}
