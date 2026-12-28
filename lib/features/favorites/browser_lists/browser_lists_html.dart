// Bildirişlər and Bəyəndiklərim as HTML for the phone's own scrolling (owner,
// 28.12.2026). Pure text building: every value from users / the server goes
// through esc().
import '../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// One notice of Bildirişlər (the classic ListTile).
String noticeHtml({
  required String id,
  required int icon,
  required String title,
  required List<String> lines,
  required bool isNew,
  required int dot,
  bool threeLines = false,

  /// The invited driver's yes / no; [busy] = his answer is on its way.
  ({String accept, String decline})? answer,
  bool busy = false,
}) {
  final off = busy ? ' disabled' : '';
  final buttons = answer == null
      ? ''
      : '<div class="nab"><button class="nfb"$off ${tapAttr('accept', id)}><span>${esc(answer.accept)}</span></button>'
          '<button class="nob"$off ${tapAttr('decline', id)}><span>${esc(answer.decline)}</span></button></div>';
  return '<div class="nt tap${isNew ? ' new' : ''}${threeLines ? ' l3' : ''}${answer == null ? '' : ' ans'}" role="button" ${tapAttr('open', id)}>'
      '<span class="nic">${iconHtml(icon, 24)}</span>'
      '<div class="ntx"><b>${esc(title)}</b><s></s><p>${lines.isEmpty ? '&nbsp;' : lines.map(esc).join('<br>')}</p>$buttons</div>'
      '${isNew ? '<span class="ndt">${iconHtml(dot, 10)}</span>' : ''}</div>';
}

/// A liked load (CargoCard, compact). [owner] null = his name has not come.
String favoriteLoadHtml({
  required String id,
  required String route,
  required String meta,
  required String price,
  required String currency,
  required bool liked,
  required String likeLabel,
  required ({int heart, int empty, int tick, int chevron}) icons,
  ({String name, bool verified})? owner,
}) =>
    '<div class="fl tap" role="button" ${tapAttr('open', id)}><div class="flx"><b>${esc(route)}</b><p>${esc(meta)}</p>'
    '${owner == null ? '' : '<div class="flo" ${tapAttr('owner', id)}><span>${esc(owner.name)}</span>${owner.verified ? iconHtml(icons.tick, 12, color: 'var(--bl)') : ''}</div>'}'
    '</div><button class="flh${liked ? ' on' : ''}" aria-label="${esc(likeLabel)}" aria-pressed="$liked" ${tapAttr('like', id)}>'
    '${iconHtml(liked ? icons.heart : icons.empty, 20)}</button>'
    '<div class="flp"><strong>${esc(price)}</strong><small>${esc(currency)}</small></div>${iconHtml(icons.chevron, 24, color: 'var(--soft)')}</div>';

/// A liked ad / chat / profile (the classic _Row). [leading] is HTML
/// (avatarHtml, [favoriteIconHtml], [favoritePhotoHtml]); [heart] null = ›.
String favoriteRowHtml({
  required String id,
  required String leading,
  required String title,
  required String line,
  required int chevron,
  ({bool on, int icon, String label})? heart,
}) =>
    '<div class="fr tap" role="button" ${tapAttr('open', id)}>$leading<div class="frx"><b>${esc(title)}</b>${line.isEmpty ? '' : '<p>${esc(line)}</p>'}</div>'
    '${heart == null ? iconHtml(chevron, 24, color: 'var(--soft)') : '<button class="frh${heart.on ? ' on' : ''}" aria-label="${esc(heart.label)}" aria-pressed="${heart.on}" ${tapAttr('like', id)}>${iconHtml(heart.icon, 22)}</button>'}</div>';

String favoriteIconHtml(int icon) => '<span class="fic">${iconHtml(icon, 24)}</span>';

/// The ad's picture; [icon] when it has none.
String favoritePhotoHtml({required String? url, required String? lightUrl, required int icon}) {
  final original = safeImageUrl(url), first = safeImageUrl(lightUrl) ?? original;
  return '<span class="fph">${url == null ? iconHtml(icon, 24) : first == null ? '' : '<img src="${esc(first)}"${original != null && original != first ? ' data-o="${esc(original)}"' : ''} loading="lazy" alt="">'}</span>';
}

/// While the list is on its way, in the middle of the page.
const listWaitHtml = '<div class="wait"><i></i></div>';

/// Nothing yet / an error: a sign (or none) over a line.
String listSayHtml(String text, {int? icon, double size = 44}) =>
    '<div class="say">${icon == null ? '' : iconHtml(icon, size)}<p>${esc(text)}</p></div>';

/// --lh = a line of text as Flutter rounds it; --dn = the text size's
/// density (themeForUiScale: small −1, normal 0, large 1).
const browserListsCss = '''
.lst{--lh:round(1.43em,1px)}
.lst .in{padding-top:var(--pt0)}
.lst p{margin:0}.lst .ntx b,.lst .flx b,.lst .frx b{font-weight:400}
.lst .mid{position:absolute;inset:0;display:grid;place-items:center}.lst .mid .wait{padding:0}
.lst .say{text-align:center;color:var(--soft)}.lst .mid .say:has(.ic){padding:24px}
.lst .say p{line-height:var(--lh)}.lst .say .ic{display:block}.lst .say .ic+p{margin-top:10px}
.lst .top .say{padding:20px 32px 32px}.lst .top .say .ic+p{margin-top:12px}
.lst .nt{position:relative;display:flex;align-items:center;gap:calc(16px + 2px*var(--dn));min-height:calc(72px + 4px*var(--dn));padding:8px 24px 8px 16px}
.lst .nt.new{background:var(--ac06)}.lst .sep{box-shadow:inset 0 1px 0 var(--ln);padding-top:1px}
.lst .nt.l3{min-height:calc(88px + 4px*var(--dn));align-items:flex-start}.lst.big .nt{min-height:56px}
.lst .nic{flex:none;width:40px;height:40px;border-radius:50%;background:var(--ac14);color:var(--ac);display:grid;place-items:center}
.lst .ntx{flex:1;min-width:0}
.lst .l3:not(.ans) .ntx{display:flex;flex-direction:column;min-height:calc(72px + 4px*var(--dn))}.lst.big .l3:not(.ans) .ntx{min-height:40px}
.lst .l3:not(.ans) .ntx::before{content:'';flex:2 0 0}.lst .ntx s{display:block;flex:1 0 0}.lst .l3:not(.ans) .ntx::after{content:'';flex:9 0 0}
.lst .ntx b{display:block;font-size:calc(16px*var(--ts));line-height:round(1.5em,1px);letter-spacing:.5px;overflow-wrap:break-word}.lst .new .ntx b{font-weight:700}
.lst .ntx p{font-size:calc(12.5px*var(--ts));line-height:var(--lh);color:var(--soft);overflow-wrap:break-word}
.lst .ndt{flex:none;min-width:calc(16px - 2px*var(--dn));text-align:right;color:var(--ac);line-height:0}
.lst .nab{display:flex;gap:10px;margin-top:8px}
.lst .nab button{flex:1 1 0;min-width:0;display:flex;align-items:center;justify-content:center;text-align:left;min-height:calc(48px + 4px*var(--dn));padding:0 calc(24px - 12px*(max(1,var(--ts)) - 1));border-radius:12px;font-size:calc(15px*var(--ts));line-height:var(--lh);letter-spacing:0;overflow-wrap:break-word}
.lst .nab span{min-width:0}.lst .nic .ic,.lst .fic .ic{font-size:24px!important}
.lst .nfb{background:var(--af);color:#fff}.lst .nob{box-shadow:inset 0 0 0 1px var(--ln);color:var(--tx)}
.lst .nab button:disabled{color:var(--tx38)}.lst .nfb:disabled{background:var(--tx12)}
.lst .g{margin:0 16px}.lst .g+.g{margin-top:8px}
.lst .fl b,.lst .flx p{white-space:pre!important}
.lst .fl{display:flex;align-items:center;padding:12px 10px 12px 14px;border-radius:18px;background:var(--card);box-shadow:inset 0 0 0 1px var(--ln)}
.lst .flx{flex:1;min-width:0}.lst .flx b,.lst .flx p,.lst .frx b,.lst .frx p{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;line-height:var(--lh)}
.lst .flx b{font-size:calc(15.5px*var(--ts))}.lst .flx p{margin-top:3px;font-size:calc(12.5px*var(--ts));color:var(--soft)}
.lst .flo{display:flex;align-items:center;gap:3px;margin-top:3px;font-size:calc(12px*var(--ts));line-height:var(--lh);color:var(--soft)}
.lst .flo span{min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.lst .flh{flex:none;padding:6px;line-height:0;color:var(--soft);margin-right:4px}.lst .flh.on,.lst .frh.on{color:var(--ac)}
.lst .flp{flex:none;text-align:right}.lst .flp strong{display:block;font-size:calc(22px*var(--ts));line-height:1;letter-spacing:.2px}
.lst .flp small{display:block;font-size:calc(11px*var(--ts));line-height:var(--lh);color:var(--soft)}
.lst .fr{display:flex;align-items:center;padding:8px 4px 8px 10px;border-radius:14px;background:var(--card)}
.lst .frx{flex:1;min-width:0;margin-left:12px}.lst .frx b{font-size:calc(15px*var(--ts))}.lst .frx p{margin-top:2px;font-size:calc(12.5px*var(--ts));color:var(--soft)}
.lst .frh{flex:none;width:48px;height:48px;display:grid;place-items:center;color:var(--iv)}
.lst .fic{flex:none;width:48px;height:48px;border-radius:50%;background:var(--alt);color:var(--ac);display:grid;place-items:center}
.lst .fph{flex:none;position:relative;width:64px;height:48px;border-radius:10px;overflow:hidden;background:var(--alt);color:var(--soft);display:grid;place-items:center}
.lst .fph img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.lst .fph img.bad{display:none}
''';
