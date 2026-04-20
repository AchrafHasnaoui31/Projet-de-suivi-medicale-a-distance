/// Helpers for hex payloads (writes / display). No device-specific logic.
class BleHexUtil {
  BleHexUtil._();

  /// Parses `aa bb`, `aabb`, `0xaa 0xbb` into bytes. Returns null if invalid.
  static List<int>? parseHex(String input) {
    var s = input.trim().toLowerCase();
    s = s.replaceAll(RegExp(r'[\s,;]'), '');
    s = s.replaceAll('0x', '');
    if (s.isEmpty) return <int>[];
    if (s.length % 2 != 0) return null;
    try {
      return List.generate(
        s.length ~/ 2,
        (i) => int.parse(s.substring(i * 2, i * 2 + 2), radix: 16),
      );
    } catch (_) {
      return null;
    }
  }

  static String toHex(List<int> bytes) => bytes
      .map((b) => (b & 0xff).toRadixString(16).padLeft(2, '0'))
      .join(' ');
}
