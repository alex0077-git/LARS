class ReceivedTextMessage {
  const ReceivedTextMessage({
    required this.text,
    required this.severity,
    required this.systemId,
    required this.componentId,
    required this.receivedAt,
  });

  final String text;
  final int severity;
  final int systemId;
  final int componentId;
  final DateTime receivedAt;

  /// MAVLink severity 0–4 is emergency through warning.
  bool get isFault => severity <= 4;
}
