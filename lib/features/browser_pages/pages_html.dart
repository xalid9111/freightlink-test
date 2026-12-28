// Elanlarım, a person's page, a service / shop page and a TIR park page as HTML
// for the phone's own scrolling (owner, 28.12.2026). Pure text building: every
// value from users / the server goes through esc().
import '../cargo/presentation/browser_loads/browser_loads_html.dart';

/// A picture that fills its box; the original once more when the light copy
/// did not come.
String fillPhotoHtml(String? url, String? light, {double ax = 0, double ay = 0, double z = 1, bool lazy = false}) {
  final original = safeImageUrl(url), first = safeImageUrl(light) ?? original;
  if (first == null) return '';
  final place = '${((ax + 1) * 50).toStringAsFixed(2)}% ${((ay + 1) * 50).toStringAsFixed(2)}%';
  return '<img src="${esc(first)}"${original != null && original != first ? ' data-o="${esc(original)}"' : ''}${lazy ? ' loading="lazy"' : ''} alt=""'
      ' style="object-position:$place${z == 1 ? '' : ';transform:scale($z);transform-origin:$place'}">';
}

// ---------------------------------------------------------------- Elanlarım

/// One own ad (MyMarketListingsScreen). [edit] null = a sold ad.
String myAdHtml({
  required String id,
  required String photo,
  required String title,
  required String price,
  required String status,
  required String statusColor,
  required String statusGround,
  required bool vip,
  required String views,
  required String? edit,
  required ({int truck, int crown, int eye, int pencil}) icons,
}) =>
    '<div class="ma tap" role="button" ${tapAttr('open', id)}><span class="mph">${iconHtml(icons.truck, 36)}$photo</span>'
    '<div class="mx"><b>${esc(title)}</b><strong>${esc(price)}</strong><div class="ms">'
    '<em style="color:$statusColor;background:$statusGround">${esc(status)}</em>'
    '${vip ? '<span class="mv">${iconHtml(icons.crown, 14)}VIP</span>' : ''}<s></s>${iconHtml(icons.eye, 15)}<small>${esc(views)}</small></div></div>'
    '${edit == null ? '' : '<button type="button" class="me1 tap" aria-label="${esc(edit)}" ${tapAttr('edit', id)}>${iconHtml(icons.pencil, 24)}</button>'}</div>';

/// "+ Yeni elan" over the list (the app's floating button).
String newAdButtonHtml(int icon, String label) =>
    '<button type="button" class="fab tap" ${tapAttr('new')}>${iconHtml(icon, 24)}<span>${esc(label)}</span></button>';

// ---------------------------------------------------------- a person's page

String userTopHtml({
  required String title,
  required ({int icon, String label}) back,
  ({bool on, int icon, String label})? heart,
  ({int icon, String label})? share,
}) {
  String square(String action, ({int icon, String label}) b) =>
      '<button type="button" class="usq tap" aria-label="${esc(b.label)}" ${tapAttr(action)}>${iconHtml(b.icon, 24)}</button>';
  return '<div class="uto">${square('back', back)}<h1>${esc(title)}</h1>'
      '${heart == null ? '' : '<button type="button" class="uht${heart.on ? ' on' : ''}" aria-label="${esc(heart.label)}" aria-pressed="${heart.on}" ${tapAttr('like-user')}>${iconHtml(heart.icon, 24)}</button>'}'
      '${share == null ? '' : square('share', share)}</div>';
}

/// The cover, the photo, the name and what stands under it. [cover], [avatar]
/// and [badges] are ready HTML; [lines] = role · age · country.
String userCardHtml({
  required String cover,
  required String avatar,
  required String name,
  String? tick,
  String? change,
  List<({String text, int? icon, bool dot})> lines = const [],
  String badges = '',
}) =>
    '<div class="pfc"><div class="ucv">$cover${change ?? ''}</div><div class="ucd${lines.isEmpty && badges.isEmpty ? ' mid1' : ''}"><span class="uav">$avatar${tick ?? ''}</span><div class="ucx">'
    '<div class="pnm">${esc(name)}</div>${badges.isEmpty ? '' : '<div class="prl">${[
        for (final l in lines) '${l.dot ? '<span class="dot">•</span>' : ''}${l.icon == null ? '' : iconHtml(l.icon!, 15)}<span>${esc(l.text)}</span>',
      ].join()}</div><div class="ubs">$badges</div>'}</div></div></div>';

String presenceHtml(bool online, String label) => '<div class="pfp upr${online ? ' on' : ''}"><i></i><span>${esc(label)}</span></div>';

/// One row of a card (_MenuRow).
class UserRowHtml {
  final String action, value, title, color, ground;
  final int icon;
  final String? subtitle;
  final bool busy;
  const UserRowHtml({
    required this.action,
    this.value = '',
    required this.icon,
    required this.color,
    required this.ground,
    required this.title,
    this.subtitle,
    this.busy = false,
  });
}

String userRowsHtml(List<UserRowHtml> rows, int chevron) => '<div class="pfc">${[
      for (final r in rows)
        '<div class="pfr${r.busy ? '' : ' tap'}" role="button"${r.busy ? '' : ' ${tapAttr(r.action, r.value)}'}><span class="pfi" style="color:${r.color};background:${r.ground}">'
            '${r.busy ? '<i class="spin"></i>' : iconHtml(r.icon, 24)}</span><div class="pfx"><b>${esc(r.title)}</b>'
            '${(r.subtitle ?? '').isEmpty ? '' : '<small>${esc(r.subtitle)}</small>'}</div>${iconHtml(chevron, 24, color: 'var(--soft)')}</div>',
    ].join()}</div>';

/// A titled card (_Section); [body] is ready HTML.
String userSectionHtml(String title, String body, {String trailing = ''}) =>
    '<div class="pfc usc"><div class="ush"><h2>${esc(title)}</h2>$trailing</div>$body</div>';

/// Three in a row; [add] = the owner's own first tile.
String catalogHtml({required List<String> photos, ({int icon, String label})? add, required int broken}) => '<div class="ucg">'
    '${add == null ? '' : '<button type="button" class="uca tap" ${tapAttr('add-photo')}>${iconHtml(add.icon, 24, color: 'var(--ac)')}<span>${esc(add.label)}</span></button>'}'
    '${[for (final (i, p) in photos.indexed) '<div class="tap" role="button" ${tapAttr('photo', '$i')}>${iconHtml(broken, 24)}$p</div>'].join()}</div>';

String userInfoHtml(int icon, String text) => '<div class="uin">${iconHtml(icon, 20, color: 'var(--soft)')}<p>${esc(text)}</p></div>';

// --------------------------------------------- a service / shop / park page

/// The background, the round picture over its edge, the name (PlaceCoverHeader).
/// [subtitle], [cover], [logo] and [corner] are ready HTML.
String placeHeadHtml({
  required String cover,
  required String logo,
  required String name,
  required String subtitle,
  String corner = '',
  ({int icon, String label})? editLogo,
}) =>
    '<div class="phd"><div class="pcv1">$cover$corner</div><div class="ptx1"><h1>${esc(name)}</h1><div class="psb">$subtitle</div></div>'
    '<div class="plg"><span>$logo</span>${editLogo == null ? '' : '<button type="button" class="tap" aria-label="${esc(editLogo.label)}" ${tapAttr('logo')}>${iconHtml(editLogo.icon, 20)}</button>'}</div></div>';

/// "Fon şəklini dəyiş" on a background (CoverChangeButton).
String coverChangeHtml(int icon, String label) =>
    '<button type="button" class="cch tap" ${tapAttr('cover')}>${iconHtml(icon, 20)}<span>${esc(label)}</span></button>';

/// The pictures in one row moved by the finger; [size] = the class of its tiles.
String photoStripHtml(List<String> tiles, {String size = ''}) => '<div class="side pst $size">${tiles.join()}</div>';

String photoTileHtml(String action, int i, String photo, {int? broken}) =>
    '<div class="tap" role="button" ${tapAttr(action, '$i')}>${broken == null ? '' : iconHtml(broken, 24)}$photo</div>';

String starsHtml(double value, double size, ({int full, int half, int empty}) icons, {String color = '#FACC15'}) =>
    '<span class="stz" style="color:$color">${[
      for (var i = 1; i <= 5; i++) iconHtml(value >= i ? icons.full : (value >= i - 0.5 ? icons.half : icons.empty), size),
    ].join()}</span>';

/// Label over value (_InfoRow); [action] = a tap on it does something.
String placeInfoHtml(int icon, String label, String value, {String? action}) =>
    '<div class="pin${action == null ? '' : ' tap'}"${action == null ? '' : ' role="button" ${tapAttr(action)}'}>${iconHtml(icon, 18, color: 'var(--soft)')}'
    '<div><small>${esc(label)}</small><p>${esc(value)}</p></div></div>';

/// Call · Message · Route (ServiceContactBar).
String contactBarHtml(List<({String action, int icon, String label, bool primary, bool on})> buttons, {({int icon, String text})? note}) =>
    '<div class="cbr">${[
      for (final b in buttons)
        '<button type="button" class="${b.primary ? 'fbt' : 'ob'} tap"${b.on ? ' ${tapAttr(b.action)}' : ' disabled'}>${iconHtml(b.icon, 18)}<span>${esc(b.label)}</span></button>',
    ].join()}</div>${note == null ? '' : '<div class="nhd">${iconHtml(note.icon, 20)}<span>${esc(note.text)}</span></div>'}';

/// One review of a service / shop.
String serviceReviewHtml({required String stars, required String date, required String? mine, required String? comment}) =>
    '<div class="rvw"><div class="rvh">$stars<small>${esc(date)}</small>${mine == null ? '' : '<em>${esc(mine)}</em>'}</div>'
    '${(comment ?? '').isEmpty ? '' : '<p>${esc(comment)}</p>'}</div>';

/// One review of a park, with its writer.
String parkReviewHtml({
  required String id,
  required String avatar,
  required String name,
  required String stars,
  required String? comment,
  required String? date,
  ({int icon, String label})? delete,
}) =>
    '<div class="rvp">$avatar<div class="rpx"><div class="rph"><b>${esc(name)}</b>$stars</div>${(comment ?? '').isEmpty ? '' : '<p>${esc(comment)}</p>'}'
    '${date == null ? '' : '<small>${esc(date)}</small>'}</div>'
    '${delete == null ? '' : '<button type="button" class="tap" aria-label="${esc(delete.label)}" ${tapAttr('review-delete', id)}>${iconHtml(delete.icon, 20)}</button>'}</div>';

/// A card with a coloured sign, a text and one button (the park's phone / way).
String signCardHtml({required int icon, required String color, required String ground, required String text, required String button, bool big = false}) =>
    '<div class="sgc${big ? ' big1' : ''}"><span class="sgi" style="color:$color;background:$ground">${iconHtml(icon, 24)}</span><p>${esc(text)}</p>$button</div>';

/// Elanlarım (.mya) and a person's page (.usr); laid over the look of
/// Bəyəndiklərim (.lst) and Profil (.prf).
const listPagesCss = '''
.mya .g+.g{margin-top:10px}.mya .g{margin:0 12px}
.mya .emp .say{padding:32px}.mya .ert{padding:24px;line-height:var(--lh);color:var(--tx)}
.mya .ma{display:flex;align-items:center;padding:10px;border-radius:14px;background:var(--card)}
.mya .mph{flex:none;position:relative;width:92px;height:68px;border-radius:10px;overflow:hidden;background:var(--alt);color:var(--soft);display:grid;place-items:center}
.mya .mph img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.mya .mph img.bad{display:none}
.mya .mx{flex:1;min-width:0;margin-left:12px}.mya .mx>b,.mya .mx>strong{display:block;line-height:var(--lh)}
.mya .mx>b{font-weight:400;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mya .mx>strong{color:var(--ac)}
.mya .ms{display:flex;align-items:center;margin-top:4px;color:var(--soft)}.mya .ms s{flex:1}
.mya .ms{white-space:nowrap}.mya .ms em{padding:2px 8px;border-radius:10px;font-style:normal;font-size:calc(11.5px*var(--ts));line-height:var(--lh)}
.mya .mv{display:inline-flex;align-items:center;gap:4px;margin-left:6px;padding:3px 8px;border-radius:20px;background:#FFC83D;color:#000;font-size:calc(12px*var(--ts));font-weight:700;line-height:var(--lh)}
.mya .ms small{margin-left:3px;font-size:calc(12px*var(--ts));line-height:var(--lh)}
.mya .me1{flex:none;width:max(48px,calc(24px*var(--ts) + 16px));height:max(48px,calc(24px*var(--ts) + 16px));color:var(--ac)!important;display:grid;place-items:center}
.mya .float{position:absolute;z-index:2;right:16px;bottom:var(--fb)}
.mya .fab{display:flex;align-items:center;height:56px;padding:0 20px 0 16px!important;border-radius:16px;background:var(--af);color:#fff!important;font-size:calc(14px*var(--ts))!important;letter-spacing:.1px!important;line-height:var(--lh)!important;box-shadow:0 3px 5px -1px rgba(0,0,0,.2),0 6px 10px rgba(0,0,0,.14),0 1px 18px rgba(0,0,0,.12)}.mya .fab span{margin-left:8px}
.usr .in>.g{margin:0 0 0}.usr .in>div+div{margin-top:12px}.usr .in>.m0{margin-top:0}.usr .in>.m14{margin-top:14px}.usr .in>.m26{margin-top:26px}
.usr .uto{display:flex;align-items:center;padding:12px 0 16px}.usr .uto h1{flex:1;min-width:0;margin:0 0 0 12px;font-size:calc(30px*var(--ts));font-weight:700;line-height:var(--lh);overflow-wrap:break-word}
.usr .usq{flex:none;width:var(--bs);height:var(--bs);border-radius:14px;background:var(--card);border:1px solid var(--ln)!important;display:grid;place-items:center}
.usr .uht{flex:none;width:var(--bs);height:var(--bs);display:grid;place-items:center;color:var(--iv)!important}.usr .uht.on{color:var(--ac)!important}
.usr .ucv{position:relative;height:120px;overflow:hidden}.usr .ucv img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.usr .ucv img.bad{display:none}.usr .ucv img:not(.bad)~.pgr{display:none}
.usr .ucd{display:flex;align-items:flex-start;padding:14px}.usr .ucd.mid1{align-items:center}.usr .ucx{flex:1;min-width:0;margin-left:14px}
.usr .uav{position:relative;flex:none;font-weight:700}.usr .uav>.ic{position:absolute;right:-1px;bottom:-1px;padding:0;border:2px solid var(--card);border-radius:50%;background:var(--card);color:var(--bl)}
.usr .prl{margin:4px 0 8px}.usr .ubs{display:flex;flex-wrap:wrap;gap:6px}
.usr .upr{gap:6px;color:var(--soft);background:var(--so14)}.usr .upr i{width:10px;height:10px;border-radius:50%;background:currentColor}.usr .upr.on{color:var(--on);background:var(--on14)}
.usr .pfx b{font-weight:700}.usr .pfi .spin{width:20px;height:20px;color:var(--af)}
.usr .usc{padding:12px 16px 14px}.usr .ush{display:flex;align-items:center;margin-bottom:10px}.usr .ush h2{flex:1;min-width:0;margin:0;font-size:calc(17px*var(--ts));font-weight:700;line-height:var(--lh)}
.usr .ush button{min-height:48px;padding:0 12px!important;color:var(--ac)!important;font-size:calc(14px*var(--ts))!important;letter-spacing:.1px!important;line-height:var(--lh)!important}
.usr .usc>p{margin:0;line-height:var(--lh)}.usr .hnt{color:var(--soft);font-size:calc(13px*var(--ts))}.usr .hnt.b10{margin-bottom:10px}.usr .sft{color:var(--soft)}
.usr .abt{margin-bottom:8px!important;font-size:calc(15px*var(--ts));line-height:1.35!important;white-space:pre-wrap;overflow-wrap:break-word}
.usr .uin{display:flex;align-items:flex-start;padding:5px 0}.usr .uin p{line-height:var(--lh);flex:1;min-width:0;margin:0 0 0 10px;font-size:calc(15px*var(--ts));white-space:pre-wrap;overflow-wrap:break-word}
.usr .ucg{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px}.usr .ucg>*{position:relative;aspect-ratio:1;border-radius:14px;overflow:hidden;background:var(--alt);display:grid;place-items:center}
.usr .ucg img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.usr .ucg img.bad{display:none}
.usr .uca{border:1px solid var(--ln)!important;align-content:center;gap:6px}.usr .uca span{font-size:calc(12px*var(--ts));line-height:var(--lh);color:var(--soft);text-align:center}
.usr .ulo>.fl{margin-bottom:8px}.usr .wait{padding:20px}
.usr .cch{position:absolute;right:10px;bottom:10px;display:flex;align-items:center;gap:8px;padding:8px 14px!important;border-radius:40px;background:rgba(0,0,0,.45);box-shadow:inset 0 0 0 1.5px #fff;color:#fff!important;line-height:var(--lh)!important}
''';

/// A service / shop / park page (.plp), over browserDetailCss + adPageCss.
const placePagesCss = '''
.plp{--lh:round(1.43em,1px)}.plp .in>*{margin-top:0}
.plp .in>.t6{margin-top:6px}.plp .in>.t10{margin-top:10px}.plp .in>.t12{margin-top:12px}.plp .in>.t14{margin-top:14px}.plp .in>.t16{margin-top:16px}.plp .in>.t18{margin-top:18px}.plp .in>.t20{margin-top:20px}.plp .in>.t26{margin-top:26px}.plp .in>.t32{margin-top:32px}
.plp img:not(.bad)+.dfl,.plp img:not(.bad)+.pk{display:none}.plp .lh{line-height:var(--lh)}.plp .sft{color:var(--soft)}.plp .nob{min-height:0!important}.plp .gst{margin-top:8px}.plp .rls{padding-top:8px}
.plp .phd{position:relative}.plp .pcv1{position:relative;aspect-ratio:2.6;border-radius:22px;overflow:hidden}
.plp .pcv1 img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.plp .pcv1 img.bad{display:none}
.plp .ptx1{min-height:64.48px;padding:8px 0 0 130px}.plp .ptx1 h1{font-size:calc(23px*var(--ts));font-weight:700;line-height:var(--lh);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden;overflow-wrap:break-word}
.plp .psb{display:flex;flex-wrap:wrap;align-items:center;gap:4px 8px;margin-top:4px;color:var(--soft);font-size:calc(13px*var(--ts));line-height:var(--lh)}.plp .acc{color:var(--ac)}.prk .psb{gap:0 6px;font-size:calc(15px*var(--ts))}.prk .txx{color:var(--tx)}
.plp .plg{position:absolute;left:14px;top:calc((100vw - 32px)/2.6 - 64.48px);width:104px;height:104px}
.plp .plg>span{position:relative;display:block;width:104px;height:104px;border-radius:50%;overflow:hidden;background:var(--card);border:4px solid var(--bg);box-shadow:0 2px 8px rgba(0,0,0,.25)}
.plp .plg>span:before{content:none}.plp .plg img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border-radius:50%}.plp .plg img.bad{display:none}
.plp .plg .pk{position:absolute;inset:0;display:grid;place-items:center;background:var(--af);color:#fff}
.plp .plg button{position:absolute;right:-2px;bottom:2px;width:max-content;padding:7px!important;border-radius:50%;background:var(--card);box-shadow:inset 0 0 0 1px var(--ln);line-height:0}
.plp .cch,.plp .cnt{position:absolute;right:12px;bottom:12px;display:flex;align-items:center;gap:8px;padding:8px 14px!important;border-radius:40px;background:rgba(0,0,0,.45);box-shadow:inset 0 0 0 1.5px #fff;color:#fff!important;line-height:var(--lh)!important}
.plp .cnt{gap:6px;padding:6px 12px!important;background:rgba(0,0,0,.5);box-shadow:none}
.plp .unv{padding:1px 6px;border:1px solid var(--ln);border-radius:6px;background:var(--alt);font-size:calc(11px*var(--ts));line-height:var(--lh)}
.plp .pro1{display:inline-flex;align-items:center;gap:3px;padding:2px 8px;border-radius:6px;background:linear-gradient(90deg,#FFE08A,#FFC83D,#E59A1A);box-shadow:0 0 6px rgba(255,200,61,.4);color:#3A2500;font-size:calc(11.5px*var(--ts));font-weight:700;letter-spacing:.8px;line-height:var(--lh)}
.plp .prb{display:flex;align-items:center;gap:8px;padding:9px 12px;border:1.2px solid rgba(255,200,61,.8);border-radius:12px;background:linear-gradient(90deg,rgba(255,200,61,.25),rgba(255,200,61,.08));position:relative;isolation:isolate;color:#FFC83D;font-size:calc(13.5px*var(--ts));letter-spacing:.3px;line-height:var(--lh)}.plp .prb:before{content:"";position:absolute;z-index:-1;inset:0;border-radius:12px;background:rgba(255,200,61,.2);filter:blur(7.4px)}.plp .prb span{flex:1;min-width:0}
.plp .side.pst{height:auto;gap:8px;padding:0}.plp .pst>div{position:relative;flex:none;width:260px;height:190px;border-radius:12px;overflow:hidden;background:var(--card);display:grid;place-items:center}
.plp .pst.one>div{width:100%}.plp .pst.p104>div{width:104px;height:84px;background:var(--alt)}.plp .pst.p64>div{width:64px;height:64px;border-radius:10px;background:var(--alt)}
.plp .side.p104,.plp .side.p64{padding-right:8px}.plp .pst .add1{background:var(--card)!important;box-shadow:inset 0 0 0 1px var(--ln)}
.plp .pst img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.plp .pst img.bad{display:none}.plp .pst .bsy{opacity:1;pointer-events:none}
.plp .spin{display:block;width:20px;height:20px;border-radius:50%;border:2px solid transparent;border-top-color:var(--af);border-right-color:var(--af);animation:blpspin 1s linear infinite}
.plp .bpr{padding:4px 0}.plp .stn{display:flex;align-items:flex-start;gap:8px;padding:12px;border-radius:12px;background:var(--alt);color:var(--soft);font-size:calc(13px*var(--ts));line-height:1.35;white-space:pre-wrap}.plp .stn.bad1{background:var(--ubg);color:var(--ufg)}
.plp .rtr{display:flex;align-items:center;font-size:calc(13px*var(--ts));line-height:var(--lh);color:var(--soft)}.plp .rtr>span{white-space:nowrap}.plp .rtr>span:nth-of-type(2){margin-left:6px}.plp .rtr s{flex:1}.plp .rtr .ic+span:last-child{margin-left:4px}
.plp .stz{display:inline-flex;flex:none}
.plp .cbr{display:flex;gap:6px;padding:3px 0}.plp .cbr button{flex:1 1 0;min-width:0;min-height:0;padding:calc(12px + 4px*var(--dn)) calc(10px + 4px*max(0,var(--dn)));gap:5px;font-size:calc(13.5px*var(--ts))}.plp .cbr .ob{padding:calc(11px + 4px*var(--dn)) calc(9px + 4px*max(0,var(--dn)))}.plp .cbr span{min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.plp .cbr button:disabled{opacity:1;color:var(--tx38)}.plp .cbr .fbt:disabled{background:var(--tx12)}.plp .cbr .ob:disabled{border-color:var(--ln)}
.plp .nhd{display:flex;align-items:center;gap:10px;margin:6px 0;padding:10px 12px;border:1px solid var(--ln);border-radius:12px;background:var(--alt);color:var(--soft);font-size:calc(14px*var(--ts));line-height:var(--lh)}.plp .nhd span{flex:1;min-width:0}
.plp .own1{display:flex;align-items:center;padding:4px 8px 4px 12px;border:1px solid var(--ln);border-radius:12px;background:var(--card)}
.plp .own1 .sw1{flex:1;min-width:0;display:flex;align-items:center;gap:16px;min-height:48px;padding:8px 0!important;margin-right:9.5px;letter-spacing:.5px;font-size:calc(13.5px*var(--ts));line-height:var(--lh);text-align:left}.plp .own1 .sw1 span{flex:1;min-width:0}
.plp .sw1 i{flex:none;position:relative;width:52px;height:32px;border-radius:16px;background:var(--alt);box-shadow:inset 0 0 0 2px var(--ln)}.plp .sw1 i:after{content:"";position:absolute;left:8px;top:8px;width:16px;height:16px;border-radius:50%;background:var(--ln)}
.plp .sw1.on i{background:var(--af);box-shadow:none}.plp .sw1.on i:after{left:24px;top:4px;width:24px;height:24px;background:#fff}
.plp .pps{padding:12px;border:1px solid var(--ln);border-radius:14px;background:var(--card)}.plp .pps h4{line-height:var(--lh)}.plp .pps .tcl{margin-bottom:6px}.plp .ppl{margin-top:8px;line-height:var(--lh)}.plp .pps .cls{color:var(--soft);line-height:1.35}
.plp .ppr{display:flex;align-items:center;gap:4px;margin-top:8px;line-height:var(--lh)}.plp .ppr img{width:18px;height:18px}.plp .ppr span{flex:1;min-width:0;margin-left:2px}
.plp .ppi{display:flex;align-items:flex-start;gap:6px;margin-top:8px;color:var(--soft);font-size:calc(12.5px*var(--ts));line-height:1.35}.plp .ppi span{flex:1;min-width:0}
.plp .chs{display:flex;flex-wrap:wrap;gap:6px}.plp .chx{display:inline-flex;align-items:center;min-height:40px}.plp .chx span{display:flex;align-items:center;min-height:30px;border:1px solid var(--ln);border-radius:8px;background:var(--alt);padding:0 15.5px 0 8px;font-size:calc(12.5px*var(--ts));letter-spacing:.1px;line-height:var(--lh)}.plp .chx .ic{margin-right:calc(8px - 12px*clamp(0,var(--ts) - 1,1))}
.plp .pin{display:flex;align-items:flex-start;padding:7px 0}.plp .pin>div{flex:1;min-width:0;margin-left:10px}.plp .pin small{display:block;font-size:calc(11.5px*var(--ts));line-height:var(--lh);color:var(--soft)}.plp .pin p{margin-top:2px;line-height:1.35;white-space:pre-wrap;overflow-wrap:break-word}
.plp .rvt{display:flex;align-items:center;min-height:48px}.plp .rvt b{flex:1;min-width:0;font-weight:400;font-size:calc(12px*var(--ts));letter-spacing:1.1px;line-height:var(--lh);color:var(--soft)}
.plp .rvw{margin-bottom:8px;padding:12px;border-radius:12px;background:var(--card)}.plp .rvh{display:flex;align-items:center}.plp .rvh small{margin-left:8px;font-size:calc(11.5px*var(--ts));line-height:var(--lh);color:var(--soft)}.plp .rvh em{margin-left:auto;font-style:normal;font-size:calc(11.5px*var(--ts));line-height:var(--lh);color:var(--ac)}
.plp .rvw p{margin-top:6px;line-height:1.35;white-space:pre-wrap;overflow-wrap:break-word}.plp .non{padding:8px 0;color:var(--soft);line-height:var(--lh)}.plp .wait{padding:12px}
.plp .fwd{width:100%;min-height:46px;margin:1px 0}
.plp .pht{font-size:calc(17px*var(--ts));font-weight:700;line-height:var(--lh);margin-bottom:8px;white-space:pre}.plp .pht span{font-weight:400;font-size:calc(14px*var(--ts));color:var(--soft)}
.plp .phh{margin-top:4px;font-size:calc(12.5px*var(--ts));line-height:var(--lh);color:var(--soft)}
.plp .amp{display:inline-flex;align-items:center;gap:5px;padding:6px 10px;border-radius:20px;font-size:calc(12.5px*var(--ts));line-height:var(--lh)}.plp .amp span{color:var(--tx)}
.plp .nte{line-height:1.35;white-space:pre-wrap;overflow-wrap:break-word}
.plp .sgc{display:flex;align-items:center;padding:12px;border:1px solid var(--ln);border-radius:18px;background:var(--card)}.plp .sgi{flex:none;width:46px;height:46px;border-radius:12px;display:grid;place-items:center}
.plp .sgc p{flex:1;min-width:0;margin:0 8px 0 12px;line-height:1.3;overflow-wrap:break-word}.plp .big1 p{margin-right:0;letter-spacing:.43px;font-size:calc(17px*var(--ts));line-height:var(--lh)}.plp .sgc button{flex:none}
.plp .acb{border-color:var(--ac)!important}.plp .clm .ob{width:100%}
.plp .in button:is(.ob,.fbt):not(.cbr *,.fwd){--k:clamp(0,var(--ts) - 1,1);--x:calc(4px*max(0,var(--dn)));min-height:calc(48px + 4px*var(--dn));padding:0 calc(24px - 12px*var(--k) + var(--x)) 0 calc(16px - 8px*var(--k) + var(--x))}
.plp .in button.ob:not(.cbr *,.fwd){--x:calc(4px*max(0,var(--dn)) - 1px)}
.plp .prt{display:flex;align-items:center;min-height:48px}.plp .prt h3{overflow-wrap:anywhere;flex:1;min-width:0;margin:0;line-height:var(--lh)}
.plp .rvp{display:flex;align-items:flex-start;margin-bottom:10px;padding:12px;border:1px solid var(--ln);border-radius:14px;background:var(--card)}.plp .rvp .av{flex:none}
.plp .rpx{flex:1;min-width:0;margin-left:10px}.plp .rph{display:flex;align-items:center;line-height:var(--lh)}.plp .rph b{flex:1;min-width:0;font-weight:400;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.plp .rpx p{margin-top:4px;line-height:1.3;white-space:pre-wrap;overflow-wrap:break-word}.plp .rpx small{display:block;margin-top:4px;font-size:calc(12px*var(--ts));line-height:var(--lh);color:var(--soft)}
.plp .rvp>button{flex:none;width:40px;height:40px;display:grid;place-items:center;color:var(--soft)}
''';
