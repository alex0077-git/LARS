import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/received_text_message.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

class FakeLarsLink extends LarsLink {
  FakeLarsLink({
    this.ports = const ['COM6'],
    this.connectSucceeds = true,
  });

  @override
  List<String> ports;

  final bool connectSucceeds;

  String? _selectedPort = 'COM6';
  int _baudRate = 115200;
  bool _isPortOpen = false;
  bool _isVehicleLinked = false;
  String? _error;
  VehicleSnapshot _snapshot = VehicleSnapshot.empty;

  @override
  String? get selectedPort => _selectedPort;
  @override
  int get baudRate => _baudRate;
  @override
  bool get isPortOpen => _isPortOpen;
  @override
  bool get isVehicleLinked => _isVehicleLinked;
  @override
  String? get error => _error;
  @override
  int get rxByteCount => _isPortOpen ? 24 : 0;
  @override
  int get heartbeatCount => _snapshot.lastHeartbeatAt == null ? 0 : 1;
  @override
  VehicleSnapshot get snapshot => _snapshot;

  @override
  bool get hasFreshHeartbeat => _snapshot.lastHeartbeatAt != null;

  @override
  String get linkStatusLabel {
    if (!_isPortOpen) return 'Disconnected';
    if (hasFreshHeartbeat) return 'Heartbeat LIVE';
    return 'Waiting for heartbeat';
  }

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
    if (!connectSucceeds) {
      _error = 'No operator HEARTBEAT in 12s.';
      notifyListeners();
      return false;
    }

    _isPortOpen = true;
    _isVehicleLinked = true;
    _error = null;
    _snapshot = VehicleSnapshot(
      lastHeartbeatAt: DateTime.now(),
      systemId: 1,
      componentId: 1,
      systemStatus: 4,
      customMode: 0,
      baseMode: 64,
      texts: [
        ReceivedTextMessage(
          text: 'Hello 0',
          severity: 6,
          systemId: 1,
          componentId: 1,
          receivedAt: DateTime.now(),
        ),
      ],
      namedValues: const {'cpu_temp': 48.5},
    );
    notifyListeners();
    return true;
  }

  @override
  Future<void> disconnect() async {
    _isPortOpen = false;
    _isVehicleLinked = false;
    _snapshot = VehicleSnapshot.empty;
    notifyListeners();
  }
}
