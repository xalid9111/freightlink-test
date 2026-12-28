// Profil and "Mənim fəaliyyətim" as HTML for the phone's own scrolling (owner,
// 28.12.2026). Pure text building; every value is escaped.
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// The page's name, gecə / gündüz, the bell, the heart and the gear.
/// [sliding] = the knob goes over from the other side (DayNightToggle).
String profileTopHtml({
  required String title,
  required bool day,
  required bool sliding,
  required ({int sun, int moon, int bell, int heart, int gear}) icons,
  required ({String day, String bell, String heart, String gear}) labels,
  required String? unread,
  required String scale,
}) {
  String button(String action, int icon, String label, {double size = 24, String more = ''}) =>
      '<button type="button" class="pfb tap" aria-label="${esc(label)}" ${tapAttr(action)}><span>${iconHtml(icon, size)}$more</span></button>';
  return '<div class="pft" data-ts="${esc(scale)}"><div class="pfh low" data-fit><h1>${esc(title)}</h1></div>'
      '<button type="button" class="dn${day ? ' sun' : ''}${sliding ? ' go' : ''}" role="switch" aria-checked="$day" aria-label="${esc(labels.day)}" '
      '${tapAttr('day-night')}><span>${iconHtml(day ? icons.sun : icons.moon, 17, color: '#fff')}<b></b></span></button>'
      '${button('bell', icons.bell, labels.bell, size: 22, more: unread == null ? '' : '<em>${esc(unread)}</em>')}'
      '${button('favorites', icons.heart, labels.heart)}${button('settings', icons.gear, labels.gear)}</div>';
}

/// The pills under the name ("Təsdiqlənmiş hesab", "İlk üzv").
String profilePillHtml(int icon, String label, String color, String ground) =>
    '<div class="pfp" style="color:$color;background:$ground">${iconHtml(icon, 16)}<span>${esc(label)}</span></div>';

/// The card on top (_ProfileCard._summary). [cover] / [avatar] / [badges] are
/// ready HTML.
String profileCardHtml({
  required String cover,
  required String avatar,
  required String name,
  required String role,
  required String? country,
  required String badges,
  required bool uploading,
  required ({int coverCamera, int camera, int place}) icons,
  required ({String cover, String photo}) labels,
}) =>
    '<div class="pfc sum"><div class="pcv">$cover'
    '<button type="button" class="pce tap" aria-label="${esc(labels.cover)}" ${tapAttr('cover')}><span>${iconHtml(icons.coverCamera, 24)}</span></button></div>'
    '<div class="ptx"><div class="pnm">${esc(name)}</div><div class="prl">'
    '${role.isEmpty ? '' : '<span>${esc(role)}</span>'}'
    '${country == null ? '' : '${role.isEmpty ? '' : '<span class="dot">•</span>'}${iconHtml(icons.place, 15)}<span>${esc(country)}</span>'}</div>$badges</div>'
    '<button type="button" class="pph" aria-label="${esc(labels.photo)}"${uploading ? ' disabled' : ' ${tapAttr('photo')}'}>$avatar'
    '<span class="pcm">${uploading ? '<i class="spin"></i>' : iconHtml(icons.camera, 16)}</span></button></div>';

/// The cover's picture; the plain ground under it only without one.
String profileCoverHtml({required String? url, required String? light, double ax = 0, double ay = 0, double z = 1}) {
  final original = safeImageUrl(url);
  final first = safeImageUrl(light) ?? original;
  if (first == null) return '<i class="pgr"></i>';
  final place = '${((ax + 1) * 50).toStringAsFixed(2)}% ${((ay + 1) * 50).toStringAsFixed(2)}%';
  return '<img src="${esc(first)}"${original != null && original != first ? ' data-o="${esc(original)}"' : ''} alt=""'
      ' style="object-position:$place${z == 1 ? '' : ';transform:scale($z);transform-origin:$place'}"><i class="pgr"></i>';
}

class ProfileRowHtml {
  final int icon, badge;
  final String color, ground, title;
  final String? subtitle, titleColor;
  const ProfileRowHtml({
    required this.icon,
    required this.color,
    required this.ground,
    required this.title,
    this.subtitle,
    this.titleColor,
    this.badge = 0,
  });
}

/// [group] names the card, so a tap finds its own row.
String profileRowsHtml(String group, List<ProfileRowHtml> rows, int chevron) => [
      for (final (i, r) in rows.indexed)
        '<div class="pfr tap" role="button" ${tapAttr('row', '$group/$i')}><span class="pfi" style="color:${r.color};background:${r.ground}">'
            '${iconHtml(r.icon, 24)}</span><div class="pfx"><b${r.titleColor == null ? '' : ' style="color:${r.titleColor}"'}>${esc(r.title)}</b>'
            '${(r.subtitle ?? '').isEmpty ? '' : '<small>${esc(r.subtitle)}</small>'}</div>'
            '${r.badge > 0 ? '<em class="pfn">${r.badge}</em>' : ''}${iconHtml(chevron, 24, color: 'var(--soft)')}</div>',
    ].join();

String profileGroupTitleHtml(int icon, String title, {String color = 'var(--tx)', String? pill}) =>
    '<div class="pfg">${iconHtml(icon, 24, color: color)}<h2>${esc(title)}</h2>${pill == null ? '' : '<span>${esc(pill)}</span>'}</div>';

/// "Mətn ölçüsü" 1—5 (TextSizePicker): it keeps one size itself.
String profileTextSizeHtml({required int icon, required String title, required int level}) =>
    '<div class="pfs"><div class="pfst">${iconHtml(icon, 20, color: 'var(--ac)')}<b>${esc(title)}</b></div><div class="pfz"><small>A</small>${[
      for (var i = 1; i <= 5; i++)
        '${i > 1 ? '<u${i <= level ? ' class="on"' : ''}></u>' : ''}<button type="button" class="tap${i == level ? ' me' : i < level ? ' on' : ''}" '
            'aria-label="$i" aria-pressed="${i == level}" ${tapAttr('text-size', '$i')}><span>$i</span></button>',
    ].join()}<strong>A</strong></div></div>';

/// The four roles, two in a row (ActivityButtons, grid).
String activityGridHtml(List<({String id, int icon, String label, bool on})> roles) => '<div class="pfa">${[
      for (final a in roles)
        '<button type="button" class="tap${a.on ? ' on' : ''}" aria-pressed="${a.on}" ${tapAttr('activity', a.id)}>'
            '${iconHtml(a.icon, 28)}<span>${esc(a.label)}</span></button>',
    ].join()}</div>';

/// Profil's own look, on top of [browserPageCss]. --big = 1 with a text size
/// over 2 (Flutter's roomier buttons, themeForUiScale). --lh = a line of text as
/// high as Flutter makes it (whole pixels).
const profilePageCss = '''
.prf .dayroad,.prf .road,.prf .sky{display:none!important}
.prf .in{padding:var(--pt0) 16px var(--pb)}
.prf{--bg1:max(1,var(--ts));--lh:round(1.43em,1px);--bs:max(48px,calc(24px*var(--ts) + 16px))}
.prf .pft{display:flex;align-items:center}
.prf .pfh{flex:1;min-width:0;height:calc(43px*var(--ts));overflow:hidden}.prf .pfh h1{margin:0;width:max-content;transform-origin:0 0;font-size:calc(30px*var(--ts));font-weight:700;line-height:var(--lh);white-space:nowrap}
.prf .dn{flex:none;height:48px;margin-left:8px!important;display:grid;place-items:center}
.prf .dn>span{position:relative;display:block;width:62px;height:34px;border-radius:17px;background:var(--card);border:1px solid var(--ln)}
.prf .dn.sun>span{background:var(--af);border-color:var(--af)}
.prf .dn .ic{position:absolute;top:50%;left:81%;transform:translate(-81%,-50%)}.prf .dn.sun .ic{left:19%;transform:translate(-19%,-50%)}
.prf .dn b{position:absolute;top:3px;left:4px;width:26px;height:26px;border-radius:50%;background:#fff}.prf .dn.sun b{left:30px}
.prf .dn.go b{animation:dnl .2s ease-out}.prf .dn.sun.go b{animation:dnr .2s ease-out}
@keyframes dnl{from{left:30px}}@keyframes dnr{from{left:4px}}
.prf .pfb{flex:none;width:var(--bs);height:var(--bs);margin-left:10px!important;border-radius:14px;background:var(--card);border:1px solid var(--ln)!important;display:grid;place-items:center}
.prf .pfb>span{position:relative;display:block;line-height:0}
.prf .pfb em{position:absolute;left:calc(100% - 12px);top:calc(-4px*var(--bg1));min-width:calc(16px*var(--bg1));height:calc(16px*var(--bg1));padding:0 4px;border-radius:10px;background:var(--dg);color:var(--oe);font-style:normal;font-size:calc(11px*var(--ts));line-height:calc(16px*var(--bg1));letter-spacing:.5px;text-align:center}
.prf .pfc{background:var(--card);border:1px solid var(--ln);border-radius:20px;overflow:hidden}
.prf .m14{margin-top:14px}.prf .m12{margin-top:12px}.prf .m26{margin-top:26px}
.prf .sum{position:relative}
.prf .pcv{position:relative;height:121px;border-bottom:1px solid var(--ln);overflow:hidden}
.prf .pcv img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.prf .pcv img.bad{display:none}
.prf .pgr{position:absolute;inset:0;background:var(--cv)}.prf .pcv img:not(.bad)~.pgr{display:none}
.prf .pce{--cs:max(calc(40px + 8px*var(--big)),calc(24px*var(--ts) + 16px));position:absolute;right:8px;top:8px;width:max(48px,var(--cs));height:max(48px,var(--cs));display:grid;place-items:center}
.prf .pce span{width:var(--cs);height:var(--cs);border-radius:50%;background:var(--sc);color:var(--os);display:grid;place-items:center}
.prf .ptx{min-height:72px;padding:10px 14px 14px 116px}
.prf .pnm{font-size:calc(20px*var(--ts));font-weight:700;line-height:var(--lh);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden;overflow-wrap:anywhere}
.prf .prl{display:flex;flex-wrap:wrap;align-items:center;gap:0 6px;margin:2px 0 8px;color:var(--soft);font-size:calc(13.5px*var(--ts));line-height:var(--lh)}
.prf .prl .dot{line-height:calc(var(--lh) + 1px)}
.prf .pfp{display:flex;align-items:center;gap:5px;width:fit-content;max-width:100%;padding:5px 10px;border-radius:20px;font-size:calc(12.5px*var(--ts));line-height:var(--lh)}
.prf .psl{margin-top:4px;color:var(--soft);font-size:calc(12px*var(--ts));font-style:italic;line-height:var(--lh);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
.prf .pva{display:flex;align-items:center;gap:6px;max-width:100%;margin-top:6px!important;padding:5px 12px!important;border-radius:40px;background:var(--ac10);box-shadow:inset 0 0 0 1px var(--ac60);color:var(--ac)!important;font-size:calc(12.5px*var(--ts))!important;line-height:var(--lh)!important}
.prf .pva span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.prf .pva .spin{flex:none;width:14px;height:14px}
.prf .early{margin-top:6px}
.prf .pph{position:absolute;left:14px;top:76px;width:94px;height:94px;border-radius:50%;cursor:pointer}
.prf .pph .av{border:3px solid var(--card);box-sizing:content-box!important;font-weight:700}.prf .av b{font-weight:inherit}
.prf .pcm{position:absolute;right:-2px;bottom:-2px;width:32px;height:32px;border-radius:50%;background:var(--alt);border:2px solid var(--card);display:grid;place-items:center}
.prf .spin{display:block;width:14px;height:14px;border-radius:50%;border:2px solid transparent;border-top-color:currentColor;border-right-color:currentColor;animation:blpspin 1s linear infinite}
.prf .pfr{display:flex;align-items:center;padding:12px 10px 12px 14px}
.prf .pfi{flex:none;width:44px;height:44px;margin-right:14px;border-radius:12px;display:grid;place-items:center}
.prf .pfx{flex:1;min-width:0;overflow-wrap:anywhere}
.prf .pfx b{display:block;font-weight:400;font-size:calc(16px*var(--ts));line-height:var(--lh)}
.prf .pfx small{display:block;margin-top:2px;color:var(--soft);font-size:calc(13px*var(--ts));line-height:var(--lh)}
.prf .pfn{flex:none;margin-left:6px;padding:2px 7px;border-radius:10px;background:var(--dg);color:#fff;font-style:normal;font-size:calc(12px*var(--ts));line-height:var(--lh)}
.prf .pfg{display:flex;align-items:center;gap:12px;padding:14px 16px 8px}
.prf .pfg h2{flex:1;min-width:0;margin:0;font-size:calc(18px*var(--ts));font-weight:700;line-height:var(--lh)}
.prf .pfg span{flex:none;margin-left:-12px;padding:4px 10px;border-radius:20px;background:var(--af);color:#fff;font-size:calc(12px*var(--ts));line-height:var(--lh)}
.prf .pfo{box-shadow:inset 0 0 0 1.5px var(--ac);border-radius:20px;background:var(--card);padding:1.5px 1.5px 11.5px}.prf .pfo .pfc{margin:0 10px}
.prf .pfu{display:flex;align-items:center;padding:12px 14px 4px}.prf .pfu img{height:28px;margin:3.36px 17px 3.36px 7px;flex:none}
.prf .pfu b{flex:1;min-width:0;font-size:calc(16px*var(--ts));line-height:var(--lh);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.prf .pfs{padding:4px 16px 10px}.prf .pfst{display:flex;align-items:center;gap:10px;margin-bottom:8px;font-size:calc(15px*var(--ts));line-height:var(--lh)}
.prf .pfz{display:flex;align-items:center;height:44px;color:var(--soft)}
.prf .pfz small{font-size:13px;margin-right:10px}.prf .pfz strong{font-size:22px;line-height:1;margin-left:10px}
.prf .pfz u{flex:1;height:2px;background:var(--ln)}.prf .pfz u.on{background:var(--ac)}
.prf .pfz button{flex:none;width:40px;height:44px;display:grid;place-items:center}
.prf .pfz button span{width:28px;height:28px;border-radius:50%;box-shadow:inset 0 0 0 1.5px var(--bc,var(--ln));background:var(--card);color:var(--tx);display:grid;place-items:center;font-size:14px;line-height:1}
.prf .pfz .on span{--bc:var(--ac);background:var(--ac18)}
.prf .pfz .me span{width:36px;height:36px;--bc:var(--ac);background:var(--af);color:#fff;font-size:16px}
.prf .pfa{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:0 14px 14px}
.prf .pfa button{min-height:82px;padding:8px 4px!important;border:1px solid var(--ln)!important;border-radius:14px;background:var(--card);color:var(--soft);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:calc(15px*var(--ts));line-height:1.1;transition:background .16s,border-color .16s}
.prf .pfa .on{background:var(--af);border-color:var(--ac)!important;color:#fff}
.prf .pfa span{font-size:calc(15px*var(--ts));line-height:1.1;text-align:center;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
''';
