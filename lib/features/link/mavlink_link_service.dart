import 'dart:async';
import 'dart:typed_data';

import 'package:dart_mavlink/dialects/common.dart';
import 'package:dart_mavlink/mavlink.dart';
import 'package:flutter_libserialport/flutter_libserialport.dart';
import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/mavlink_text.dart';
import 'package:lars_frontend/features/link/received_text_message.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

/// Bluetooth/COM MAVLink link. Connect finishes only after a vehicle HEARTBEAT.
class MavlinkLinkService extends LarsLink {
  MavlinkLinkService();

  static const int gcsSystemId = 255;
  static const int gcsComponentId = mavCompIdMissionplanner;

  StreamSubscription<MavlinkFrame>? _frameSub;
  StreamSubscription<Uint8List>? _serialSub;
  Timer? _staleTimer;
  Timer? _gcsHeartbeatTimer;
  Completer<void>? _heartbeatWait;
  Completer<bool>? _commandAck;
  int? _awaitedCommand;
  bool _shutdownAccepted = false;

  SerialPort? _port;
  SerialPortReader? _reader;
  int _txSequence = 0;

  List<String> _ports = const [];
  String? _selectedPort;
  int _baudRate = 115200;
  bool _isPortOpen = false;
  bool _isVehicleLinked = false;
  String? _error;
  int _rxByteCount = 0;
  int _heartbeatCount = 0;
  VehicleSnapshot _snapshot = VehicleSnapshot.empty;

  @override
  List<String> get ports => _ports;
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
  int get rxByteCount => _rxByteCount;
  @override
  int get heartbeatCount => _heartbeatCount;
  @override
  VehicleSnapshot get snapshot => _snapshot;

  @override
  bool get isEmergencyShutdown {
    return _shutdownAccepted || _snapshot.systemStatus == mavStateEmergency;
  }

  @override
  bool get hasFreshHeartbeat {
    final last = _snapshot.lastHeartbeatAt;
    if (last == null) return false;
    return DateTime.now().difference(last) <= LarsLink.heartbeatFreshFor;
  }

  @override
  String get linkStatusLabel {
    if (!_isPortOpen) return 'Disconnected';
    if (hasFreshHeartbeat) return 'Heartbeat LIVE';
    if (_snapshot.lastHeartbeatAt != null) return 'No heartbeat';
    return 'Waiting for heartbeat';
  }

  @override
  void refreshPorts() {
    try {
      _ports = SerialPort.availablePorts;
      if (_selectedPort != null && !_ports.contains(_selectedPort)) {
        _selectedPort = null;
      }
      _error = null;
    } on Object catch (error) {
      _error = _portListError(error);
      _ports = const [];
    }
    notifyListeners();
  }

  @override
  void selectPort(String? port) {
    if (_isPortOpen) return;
    _selectedPort = port;
    notifyListeners();
  }

  @override
  void setBaudRate(int baud) {
    if (_isPortOpen) return;
    _baudRate = baud;
    notifyListeners();
  }

  @override
  Future<bool> connectAndWaitForHeartbeat() async {
    if (_isVehicleLinked && hasFreshHeartbeat) return true;

    final opened = await _openPort();
    if (!opened) return false;

    _startGcsHeartbeat();
    final gotHeartbeat = await _waitForVehicleHeartbeat();
    if (gotHeartbeat) {
      _isVehicleLinked = true;
      _error = null;
      notifyListeners();
      return true;
    }

    await _tearDownLink();
    _error =
        'No operator HEARTBEAT in ${LarsLink.heartbeatWait.inSeconds}s. '
        'Check the Bluetooth COM port, baud, and that the operator is sending. '
        'rx=$_rxByteCount bytes.';
    notifyListeners();
    return false;
  }

  @override
  Future<void> disconnect() async {
    await _tearDownLink();
    notifyListeners();
  }

  @override
  Future<bool> setOperatingMode(LarsOperatingMode mode) async {
    final systemId = _snapshot.systemId;
    if (!_isVehicleLinked || systemId == null || isEmergencyShutdown) {
      return false;
    }

    final armed = (_snapshot.baseMode ?? 0) & mavModeFlagSafetyArmed;
    final modeFlag = mode == LarsOperatingMode.automatic
        ? mavModeFlagAutoEnabled
        : mavModeFlagManualInputEnabled;
    final sent = _send(
      SetMode(
        customMode: _snapshot.customMode ?? 0,
        targetSystem: systemId,
        baseMode: armed | modeFlag,
      ),
    );
    if (!sent) {
      _error = 'Could not send the mode change.';
      notifyListeners();
    }
    return sent;
  }

  @override
  Future<bool> emergencyShutdown() async {
    if (!_isVehicleLinked || isEmergencyShutdown) return false;
    final accepted = await _sendCommand(
      command: mavCmdComponentArmDisarm,
      param1: 0,
    );
    if (accepted) {
      _shutdownAccepted = true;
      notifyListeners();
    }
    return accepted;
  }

  @override
  Future<bool> restartSystem() async {
    if (!_isVehicleLinked || !isEmergencyShutdown) return false;
    final accepted = await _sendCommand(
      command: mavCmdPreflightRebootShutdown,
      param1: 1,
    );
    if (accepted) {
      _shutdownAccepted = false;
      notifyListeners();
    }
    return accepted;
  }

  Future<bool> _sendCommand({
    required int command,
    required double param1,
  }) async {
    final systemId = _snapshot.systemId;
    final componentId = _snapshot.componentId ?? 1;
    if (systemId == null) return false;

    final sent = _send(
      CommandLong(
        param1: param1,
        param2: 0,
        param3: 0,
        param4: 0,
        param5: 0,
        param6: 0,
        param7: 0,
        command: command,
        targetSystem: systemId,
        targetComponent: componentId,
        confirmation: 0,
      ),
    );
    if (!sent) {
      _error = 'Could not send the operator command.';
      notifyListeners();
      return false;
    }

    final ack = Completer<bool>();
    _commandAck = ack;
    _awaitedCommand = command;
    try {
      final accepted = await ack.future.timeout(const Duration(seconds: 2));
      if (!accepted) {
        _error = 'The operator rejected the command.';
        notifyListeners();
      }
      return accepted;
    } on TimeoutException {
      _error = 'The operator did not confirm the command.';
      notifyListeners();
      return false;
    } finally {
      if (identical(_commandAck, ack)) {
        _commandAck = null;
        _awaitedCommand = null;
      }
    }
  }

  bool _send(MavlinkMessage message) {
    final port = _port;
    if (port == null || !port.isOpen) return false;
    final frame = MavlinkFrame.v2(
      _txSequence & 0xff,
      gcsSystemId,
      gcsComponentId,
      message,
    );
    _txSequence = (_txSequence + 1) & 0xff;
    port.write(frame.serialize());
    return true;
  }

  Future<bool> _openPort() async {
    final portName = _selectedPort;
    if (portName == null || portName.isEmpty) {
      _error = 'Select a COM port first.';
      notifyListeners();
      return false;
    }

    await _tearDownLink();

    try {
      final port = SerialPort(portName);
      final config = SerialPortConfig()
        ..baudRate = _baudRate
        ..bits = 8
        ..parity = SerialPortParity.none
        ..stopBits = 1
        ..setFlowControl(SerialPortFlowControl.none);

      if (!port.openReadWrite()) {
        final lastError = SerialPort.lastError;
        port.dispose();
        _error =
            'Failed to open $portName. ${lastError?.message ?? 'Close other apps using this port.'}';
        notifyListeners();
        return false;
      }

      port.config = config;
      _port = port;
      _reader = SerialPortReader(port);

      final parser = MavlinkParser(MavlinkDialectCommon());
      _frameSub = parser.stream.listen(_onFrame);
      _serialSub = _reader!.stream.listen(
        (bytes) {
          _rxByteCount += bytes.length;
          parser.parse(bytes);
        },
        onError: (Object e) {
          _error = 'Serial read error: $e';
          notifyListeners();
        },
      );

      _isPortOpen = true;
      _error = null;
      _startStaleTimer();
      notifyListeners();
      return true;
    } on Object catch (e) {
      await _tearDownLink();
      _error = 'Connect failed: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> _waitForVehicleHeartbeat() async {
    if (_snapshot.lastHeartbeatAt != null) return true;

    final completer = Completer<void>();
    _heartbeatWait = completer;
    try {
      await completer.future.timeout(LarsLink.heartbeatWait);
      return true;
    } on TimeoutException {
      return false;
    } on Object {
      return false;
    } finally {
      if (identical(_heartbeatWait, completer)) {
        _heartbeatWait = null;
      }
    }
  }

  void _startGcsHeartbeat() {
    _gcsHeartbeatTimer?.cancel();
    _sendGcsHeartbeat();
    _gcsHeartbeatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _sendGcsHeartbeat();
    });
  }

  void _sendGcsHeartbeat() {
    final port = _port;
    if (port == null || !port.isOpen) return;

    final heartbeat = Heartbeat(
      customMode: 0,
      type: mavTypeGcs,
      autopilot: mavAutopilotInvalid,
      baseMode: 0,
      systemStatus: mavStateActive,
      mavlinkVersion: 3,
    );
    final frame = MavlinkFrame.v2(
      _txSequence & 0xff,
      gcsSystemId,
      gcsComponentId,
      heartbeat,
    );
    _txSequence = (_txSequence + 1) & 0xff;
    port.write(frame.serialize());
  }

  void _startStaleTimer() {
    _staleTimer?.cancel();
    _staleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isPortOpen) notifyListeners();
    });
  }

  void _onFrame(MavlinkFrame frame) {
    final message = frame.message;

    if (message is Heartbeat) {
      _onHeartbeat(frame, message);
      return;
    }
    if (message is Statustext) {
      _onStatustext(frame, message);
      return;
    }
    if (message is BatteryStatus) {
      _onBatteryStatus(message);
      return;
    }
    if (message is EscStatus) {
      _onEscStatus(message);
      return;
    }
    if (message is SysStatus) {
      _onSysStatus(message);
      return;
    }
    if (message is NamedValueFloat) {
      _onNamedValueFloat(message);
      return;
    }
    if (message is CommandAck) {
      _onCommandAck(message);
    }
  }

  void _onCommandAck(CommandAck ack) {
    final wait = _commandAck;
    if (wait == null || wait.isCompleted) return;
    if (_awaitedCommand != ack.command) return;
    wait.complete(ack.result == mavResultAccepted);
  }

  void _onHeartbeat(MavlinkFrame frame, Heartbeat heartbeat) {
    if (_isOwnGcsHeartbeat(frame, heartbeat)) return;

    _heartbeatCount += 1;
    _snapshot = _snapshot.copyWith(
      lastHeartbeatAt: DateTime.now(),
      systemId: frame.systemId,
      componentId: frame.componentId,
      systemStatus: heartbeat.systemStatus,
      customMode: heartbeat.customMode,
      baseMode: heartbeat.baseMode,
    );

    final wait = _heartbeatWait;
    if (wait != null && !wait.isCompleted) {
      wait.complete();
    }
    notifyListeners();
  }

  bool _isOwnGcsHeartbeat(MavlinkFrame frame, Heartbeat heartbeat) {
    return frame.systemId == gcsSystemId || heartbeat.type == mavTypeGcs;
  }

  void _onStatustext(MavlinkFrame frame, Statustext message) {
    final text = decodeMavlinkText(message.text);
    if (text.isEmpty) return;

    final next = [
      ReceivedTextMessage(
        text: text,
        severity: message.severity,
        systemId: frame.systemId,
        componentId: frame.componentId,
        receivedAt: DateTime.now(),
      ),
      ..._snapshot.texts,
    ];
    if (next.length > 200) {
      next.removeRange(200, next.length);
    }
    _snapshot = _snapshot.copyWith(texts: next);
    notifyListeners();
  }

  void _onBatteryStatus(BatteryStatus message) {
    final remaining = message.batteryRemaining;
    final reading = BatteryReading(
      id: message.id,
      voltageV: batteryVoltageVolts(message.voltages),
      currentA: batteryCurrentAmps(message.currentBattery),
      temperatureC: batteryTemperatureC(message.temperature),
      remainingPercent: remaining < 0 ? null : remaining,
      cellVolts: batteryCellVolts(message.voltages, message.voltagesExt),
    );
    final batteries = Map<int, BatteryReading>.from(_snapshot.batteries)
      ..[message.id] = reading;
    _snapshot = _snapshot.copyWith(batteries: batteries);
    notifyListeners();
  }

  void _onEscStatus(EscStatus message) {
    final thrusters = Map<int, ThrusterReading>.from(_snapshot.thrusters);
    for (var i = 0; i < message.rpm.length; i++) {
      final index = message.index + i;
      thrusters[index] = ThrusterReading(index: index, rpm: message.rpm[i]);
    }
    _snapshot = _snapshot.copyWith(thrusters: thrusters);
    notifyListeners();
  }

  void _onSysStatus(SysStatus message) {
    final voltage = message.voltageBattery;
    final current = message.currentBattery;
    _snapshot = _snapshot.copyWith(
      sensorsPresent: message.onboardControlSensorsPresent,
      sensorsHealth: message.onboardControlSensorsHealth,
      sysStatusVoltageV: voltage == 65535 ? null : voltage / 1000.0,
      sysStatusCurrentA: current < 0 ? null : current / 100.0,
    );
    notifyListeners();
  }

  void _onNamedValueFloat(NamedValueFloat message) {
    final name = decodeMavlinkText(message.name);
    if (name.isEmpty) return;
    final named = Map<String, double>.from(_snapshot.namedValues)
      ..[name] = message.value;
    _snapshot = _snapshot.copyWith(namedValues: named);
    notifyListeners();
  }

  Future<void> _tearDownLink() async {
    _staleTimer?.cancel();
    _staleTimer = null;
    _gcsHeartbeatTimer?.cancel();
    _gcsHeartbeatTimer = null;

    final wait = _heartbeatWait;
    _heartbeatWait = null;
    if (wait != null && !wait.isCompleted) {
      wait.completeError(StateError('Link closed'));
    }

    await _serialSub?.cancel();
    _serialSub = null;
    await _frameSub?.cancel();
    _frameSub = null;

    _reader = null;
    final port = _port;
    _port = null;
    if (port != null) {
      if (port.isOpen) port.close();
      port.dispose();
    }

    final ack = _commandAck;
    _commandAck = null;
    _awaitedCommand = null;
    if (ack != null && !ack.isCompleted) {
      ack.complete(false);
    }

    _isPortOpen = false;
    _isVehicleLinked = false;
    _shutdownAccepted = false;
    _rxByteCount = 0;
    _heartbeatCount = 0;
    _snapshot = VehicleSnapshot.empty;
  }

  @override
  void dispose() {
    unawaited(_tearDownLink());
    super.dispose();
  }
}

String _portListError(Object error) {
  final text = error.toString();
  if (text.contains('Permission denied')) {
    return 'This phone blocked the serial port list.';
  }
  return 'Could not list COM ports.';
}
