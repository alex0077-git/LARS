/// Decode a MAVLink char array, stopping at the first zero byte.
String decodeMavlinkText(List<int> chars) {
  final codes = <int>[];
  for (final value in chars) {
    final byte = value & 0xff;
    if (byte == 0) break;
    codes.add(byte);
  }
  return String.fromCharCodes(codes).trim();
}
