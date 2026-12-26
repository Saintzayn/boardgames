/// Turns "this device's address on the Wi-Fi" into a code friends can type.
/// 32 bits of IPv4 plus 3 bits of port offset fit in 7 base-32 characters.
const int kBasePort = 47470;
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

String encodeLan(String ip, int port) {
  var v = port - kBasePort;
  for (final part in ip.split('.')) {
    v = v * 256 + int.parse(part);
  }
  var out = '';
  for (var i = 0; i < 7; i++) {
    out = _alphabet[v % 32] + out;
    v ~/= 32;
  }
  return out;
}

/// Returns (ip, port), or null if [code] is not a valid code.
(String, int)? decodeLan(String code) {
  final c = cleanCode(code).replaceAll('O', '0').replaceAll('I', '1').replaceAll('L', '1');
  if (c.length != 7) return null;
  var v = 0;
  for (final ch in c.split('')) {
    final d = _alphabet.indexOf(ch);
    if (d < 0) return null;
    v = v * 32 + d;
  }
  final parts = <int>[];
  for (var i = 0; i < 4; i++) {
    parts.insert(0, v % 256);
    v ~/= 256;
  }
  return (parts.join('.'), kBasePort + v);
}

String cleanCode(String s) =>
    s.replaceAll('ı', 'I').replaceAll('İ', 'I').toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

String prettyCode(String c) => c.length == 7 ? '${c.substring(0, 3)}-${c.substring(3)}' : c;
