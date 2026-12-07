// Speed meter 2 (owner, 07.12.2026, option A: "səhifələr üçün sürətölçən …
// ilişmələri, takılmaları qeyd etsin"): what a slow scroll / tap report says
// besides "how bad" — WHY (code, drawing or other work), WHERE in the list,
// how many pictures were loading and what happened at the same time — and the
// admin's per-page summary built from the existing AutoFix rows (no SQL).

/// The two report titles (their first words keep the AutoFix grouping).
const kScrollReportTitle = 'Scroll not smooth (sürüşmə axıcı deyil)';
const kTapReportTitle = 'Tap response slow (toxunuşda ilişmə)';

/// A tap is "slow" when the screen answers after this long.
const kTapSlowMs = 300;

/// The likely cause of the worst moment:
///  * build  — the app's code (cards being built / laid out) took the time;
///  * raster — drawing the screen took the time;
///  * other  — neither: the phone was busy with something else (data coming
///    in, pictures being decoded, the browser itself).
String perfCause({required double worstGapMs, required double buildMs, required double rasterMs}) {
  final work = buildMs + rasterMs;
  if (work < worstGapMs * 0.5) return 'other';
  return buildMs >= rasterMs ? 'build' : 'raster';
}

/// Words for the admin (Azerbaijani, as the rest of the admin's AutoFix page).
String perfCauseLabel(String? cause) => switch (cause) {
      'build' => 'kod (kartların qurulması)',
      'raster' => 'çəkmə (ekranın rənglənməsi)',
      'other' => 'digər iş (məlumat, şəkil, brauzer)',
      _ => 'məlum deyil',
    };

/// "3.2/40": which screen of the list was shown (pixels ÷ screen height) of
/// how many screens the list has so far.
String perfPlace(double pixels, double maxExtent, double viewport) {
  if (viewport <= 0) return '-';
  final at = pixels / viewport;
  final all = (maxExtent + viewport) / viewport;
  return '${at.toStringAsFixed(1)}/${all.round()}';
}

/// The events written during the scroll, short, at most 4, without repeats.
String perfEvents(List<String> crumbs) {
  final seen = <String>[];
  for (final c in crumbs) {
    final s = c.trim().replaceAll(' ', '_');
    if (s.isEmpty || seen.contains(s)) continue;
    seen.add(s.length > 40 ? s.substring(0, 40) : s);
  }
  if (seen.isEmpty) return '-';
  return seen.take(4).join('|');
}

/// One row of the admin's "Sürətölçən" list (one AutoFix row).
class PerfRow {
  final bool tap;
  final String route;
  final int count;
  final int users;
  final double? fps;
  final int? worstMs;
  final String? cause;
  final String? place;
  final String? target;
  final String? device;
  final String? lastSeen;
  final String? net;
  final String? imgs;
  const PerfRow({
    required this.tap,
    required this.route,
    required this.count,
    required this.users,
    this.fps,
    this.worstMs,
    this.cause,
    this.place,
    this.target,
    this.device,
    this.lastSeen,
    this.net,
    this.imgs,
  });

  /// The speed meter's rows only (null for every other AutoFix row).
  static PerfRow? from(Map<String, dynamic> r) {
    final msg = '${r['message'] ?? ''}';
    final tap = msg.startsWith('Tap response slow');
    if (!tap && !msg.startsWith('Scroll not smooth')) return null;
    String? field(String k) => RegExp('(?:^|\\s)$k=(\\S+)').firstMatch(msg)?.group(1);
    final worst = field(tap ? 'delay' : 'worst');
    return PerfRow(
      tap: tap,
      route: '${r['route'] ?? '-'}',
      count: (r['count'] as num?)?.toInt() ?? 1,
      users: (r['users'] as num?)?.toInt() ?? 1,
      fps: double.tryParse(field('fps') ?? ''),
      worstMs: int.tryParse((worst ?? '').replaceAll('ms', '')),
      cause: field('cause'),
      place: field('pos'),
      target: field('target'),
      device: perfDevice('${r['user_agent'] ?? ''}'),
      lastSeen: r['last_seen_at'] as String?,
      net: field('net'),
      imgs: field('imgs'),
    );
  }
}

/// "iPhone · iOS 18.7", "Android 10", "Windows" … from a browser line.
String perfDevice(String ua) {
  final ios = RegExp(r'iPhone OS (\d+)_(\d+)').firstMatch(ua);
  if (ios != null) return 'iPhone · iOS ${ios.group(1)}.${ios.group(2)}';
  if (ua.contains('iPad')) return 'iPad';
  final android = RegExp(r'Android (\d+)').firstMatch(ua);
  if (android != null) return 'Android ${android.group(1)}';
  if (ua.contains('Windows')) return 'Windows';
  if (ua.contains('Mac OS X')) return 'Mac';
  return ua.isEmpty ? '-' : 'Digər';
}

/// One page of the summary: its scroll and tap rows together.
class PerfPage {
  final String route;
  final List<PerfRow> rows;
  const PerfPage(this.route, this.rows);
  int get count => rows.fold(0, (a, r) => a + r.count);
  int get users => rows.fold(0, (a, r) => a > r.users ? a : r.users);
}

/// Pages with the most slow moments first (then by the worst moment).
List<PerfPage> perfSummary(List<Map<String, dynamic>> rows) {
  final by = <String, List<PerfRow>>{};
  for (final r in rows) {
    final p = PerfRow.from(r);
    if (p != null) (by[p.route] ??= []).add(p);
  }
  final pages = [for (final e in by.entries) PerfPage(e.key, e.value)];
  int worst(PerfPage p) => p.rows.fold(0, (a, r) => (r.worstMs ?? 0) > a ? r.worstMs! : a);
  pages.sort((a, b) {
    final c = b.count.compareTo(a.count);
    return c != 0 ? c : worst(b).compareTo(worst(a));
  });
  return pages;
}

/// "user_profiles 380 KB (420 ms), rpc/x 12 KB (90 ms)" for the admin.
String? perfNetLabel(String? net) {
  if (net == null || net == '-') return null;
  return net.split('|').map((e) {
    final p = e.split(':');
    return p.length == 3 ? '${p[0]} ${p[1].replaceAll('KB', ' KB')} (${p[2].replaceAll('ms', ' ms')})' : e;
  }).join(', ');
}

/// "+3 şəkil açıldı (12.0 MB)" for the admin; null when none.
String? perfImgsLabel(String? imgs) {
  final m = RegExp(r'^\+?(-?\d+)/\+?(-?[\d.]+)MB$').firstMatch(imgs ?? '');
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  if (n <= 0) return null;
  return '+$n şəkil açıldı (${m.group(2)} MB)';
}
