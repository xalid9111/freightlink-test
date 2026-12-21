// Coordinates pasted into a map search (owner, 21.12.2026: "Google
// xəritələrdən kopyalanan koordinatı yapışdırdıqda … xəritədəki koordinatla
// eyni işləsin"). Before, the text went to the address service (Nominatim),
// which answered with the nearest object — a road, a village — not the
// point itself. Pure Dart, tested in test/coordinates_test.dart.

/// The map's zoom for a pasted point: street level, so a park's pin can be
/// placed exactly.
const kCoordinateZoom = 17.0;

/// (lat, lng) written in [text], or null. Understands what Google Maps
/// gives: "40.4293, 49.7681" (also without the comma, or "40,4293 49,7681"),
/// degrees "40°25'45.5"N 49°46'05.2"E", and a full Google Maps link
/// (…!3d40.42!4d49.76, ?q=40.42,49.76, …@40.42,49.76,17z). A short
/// maps.app.goo.gl link holds no numbers and is not understood.
(double, double)? parseCoordinates(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  return _fromLink(t) ?? _fromDegrees(t) ?? _fromDecimal(t);
}

/// True when [text] is only numbers / degree marks — a coordinate, even a
/// wrong one: such text is never sent to the address service.
bool looksLikeCoordinates(String text) {
  final t = text.trim();
  if (!RegExp(r'\d').hasMatch(t)) return false;
  return RegExp('^[0-9\\s.,;:+\\-°º′’\'"″”()NSEWnsew]+\$').hasMatch(t);
}

const _num = r'[-+]?\d{1,3}(?:\.\d+)?';

(double, double)? _valid(double? lat, double? lng) {
  if (lat == null || lng == null) return null;
  if (lat.isNaN || lng.isNaN || lat.abs() > 90 || lng.abs() > 180) return null;
  if (lat == 0 && lng == 0) return null;
  return (lat, lng);
}

double? _d(String? s) => s == null ? null : double.tryParse(s.replaceAll(',', '.').replaceAll('+', ''));

(double, double)? _fromLink(String t) {
  if (!t.contains('/') && !t.contains('=') && !t.contains('@')) return null;
  var s = t.replaceAll('+', ' ');
  try {
    s = Uri.decodeFull(s);
  } catch (_) {
    s = s.replaceAll(RegExp('%2C', caseSensitive: false), ',');
  }
  // The place's own pin first, then a query point, then the camera.
  for (final re in [
    RegExp('!3d($_num)!4d($_num)'),
    RegExp('[?&](?:q|query|ll|center|destination|daddr|sll)=(?:loc:)?\\s*($_num)\\s*,\\s*($_num)'),
    RegExp('@($_num),($_num)'),
  ]) {
    final m = re.firstMatch(s);
    if (m != null) {
      final p = _valid(_d(m.group(1)), _d(m.group(2)));
      if (p != null) return p;
    }
  }
  return null;
}

(double, double)? _fromDegrees(String t) {
  if (!t.contains('°') && !t.contains('º')) return null;
  final part = RegExp(
    '(\\d{1,3}(?:[.,]\\d+)?)\\s*[°º]\\s*'
    '(?:(\\d{1,2}(?:[.,]\\d+)?)\\s*[\'′’]\\s*)?'
    '(?:(\\d{1,2}(?:[.,]\\d+)?)\\s*(?:"|″|”|\'\'|’’)\\s*)?'
    '([NSEWnsew])?',
  );
  final ms = part.allMatches(t).toList();
  if (ms.length != 2) return null;
  double? value(RegExpMatch m) {
    final deg = _d(m.group(1));
    if (deg == null) return null;
    final min = _d(m.group(2)) ?? 0;
    final sec = _d(m.group(3)) ?? 0;
    if (min >= 60 || sec >= 60) return null;
    var v = deg + min / 60 + sec / 3600;
    final h = (m.group(4) ?? '').toUpperCase();
    if (h == 'S' || h == 'W') v = -v;
    return v;
  }

  final a = value(ms[0]), b = value(ms[1]);
  final ha = (ms[0].group(4) ?? '').toUpperCase(), hb = (ms[1].group(4) ?? '').toUpperCase();
  // "49°46'E 40°25'N": the letters say which is which.
  if ((ha == 'E' || ha == 'W') && (hb == 'N' || hb == 'S')) return _valid(b, a);
  return _valid(a, b);
}

(double, double)? _fromDecimal(String t) {
  final s = t.replaceAll(RegExp(r'^[(\[]|[)\]]$'), '').trim();
  // Dots for decimals: "40.4293, 49.7681" / "40.4293 49.7681" / "40.4293;49.7681".
  var m = RegExp(r'^([-+]?\d{1,3}\.\d+)\s*[,;\s]\s*([-+]?\d{1,3}\.\d+)$').firstMatch(s);
  // Commas for decimals: "40,4293 49,7681" / "40,4293; 49,7681" / "40,4293, 49,7681".
  m ??= RegExp(r'^([-+]?\d{1,3},\d+)\s*(?:[;,]\s*|\s+)([-+]?\d{1,3},\d+)$').firstMatch(s);
  if (m == null) return null;
  return _valid(_d(m.group(1)), _d(m.group(2)));
}
