import 'dart:async';

import 'package:flutter/services.dart';

class BluetoothDeviceInfo {
  const BluetoothDeviceInfo({required this.name, required this.address});

  final String name;
  final String address;

  String get label => '$name ($address)';
}

class BluetoothEvent {
  const BluetoothEvent({
    required this.connectionId,
    required this.disconnected,
    this.bytes,
  });

  final int connectionId;
  final bool disconnected;
  final Uint8List? bytes;
}

/// Android Bluetooth Classic connection through the serial port profile.
class AndroidBluetooth {
  static const _methods = MethodChannel('lars/bluetooth');
  static const _events = EventChannel('lars/bluetooth/events');

  Stream<BluetoothEvent>? _stream;

  Stream<BluetoothEvent> get events {
    return _stream ??= _events.receiveBroadcastStream().map((event) {
      final data = Map<Object?, Object?>.from(event as Map);
      return BluetoothEvent(
        connectionId: data['connectionId'] as int,
        disconnected: data['type'] == 'disconnected',
        bytes: data['bytes'] as Uint8List?,
      );
    });
  }

  Future<bool> requestPermission() async {
    return await _methods.invokeMethod<bool>('requestPermission') ?? false;
  }

  Future<List<BluetoothDeviceInfo>> pairedDevices() async {
    final devices = await _methods.invokeListMethod<Object?>('pairedDevices');
    return [
      for (final item in devices ?? const <Object?>[])
        BluetoothDeviceInfo(
          name: (item as Map)['name'] as String,
          address: item['address'] as String,
        ),
    ];
  }

  Future<void> connect(String address, int connectionId) {
    return _methods.invokeMethod<void>('connect', {
      'address': address,
      'connectionId': connectionId,
    });
  }

  Future<void> write(Uint8List bytes, int connectionId) {
    return _methods.invokeMethod<void>('write', {
      'bytes': bytes,
      'connectionId': connectionId,
    });
  }

  Future<void> disconnect(int connectionId) {
    return _methods.invokeMethod<void>('disconnect', {
      'connectionId': connectionId,
    });
  }
}
