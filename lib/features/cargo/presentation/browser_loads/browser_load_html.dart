// A load's page as HTML for the phone's own scrolling. Pure text building,
// every value escaped.
import 'browser_loads_html.dart';

/// One end of the route (_RouteEnd).
String routeEndHtml({required String? flag, required String country, required String city, required bool end}) =>
    '<div class="re${end ? ' e' : ''}">${flag == null ? '' : '<div class="fl">${esc(flag)}</div>'}'
    '<div class="low" data-fit><b>${esc(country)}</b></div><div class="cty">${esc(city)}</div></div>';

/// The route card with the price line under it.
String routeCardHtml({
  required String from,
  required String to,
  required String? km,
  required int arrow,
  required String price,
  required String currency,
  required String priceLabel,
}) =>
    '<div class="cd rc"><div class="rt">$from<div class="md">${km == null ? '' : '<div class="mo">${esc(km)}</div>'}'
    '${iconHtml(arrow, 22, color: 'var(--route)')}</div>$to</div><hr>'
    '<div class="pl"><div class="pb1" data-fit><div><b>${esc(price)}</b><span>${esc(currency)}</span></div></div><p>${esc(priceLabel)}</p></div></div>';

/// One map picture ("tile") at its place.
class MapTileBox {
  final String url, again;
  final double left, top, size;
  const MapTileBox(this.url, this.again, this.left, this.top, this.size);
}

/// The still map: tiles, the road's line and the points A and B.
String stillMapHtml({
  required List<MapTileBox> tiles,
  required List<(double, double)> line,
  required (double, double) a,
  required (double, double) b,
  required String logo,
  required int info,
}) {
  String n(double v) => v.toStringAsFixed(1);
  String pin((double, double) at, String cls, String letter) =>
      '<b class="pin $cls" style="left:${n(at.$1 - 17)}px;top:${n(at.$2 - 17)}px">$letter</b>';
  return '<div class="mp tap" ${tapAttr('map')}>'
      '${[for (final t in tiles) '<img src="${esc(t.url)}" data-o="${esc(t.again)}" alt="" style="left:${n(t.left)}px;top:${n(t.top)}px;width:${n(t.size + .5)}px;height:${n(t.size + .5)}px">'].join()}'
      '<svg><polyline points="${[for (final (x, y) in line) '${n(x)},${n(y)}'].join(' ')}"/></svg>'
      '${pin(a, 'pna', 'A')}${pin(b, 'pz', 'B')}'
      '<div class="at"><img src="${esc(logo)}" alt="">${iconHtml(info, 24, color: '#000')}</div></div>';
}

/// The map's card around [map] (or what stands in its place).
String mapCardHtml({
  required String title,
  required String? km,
  required String map,
  required String? road,
  required String? note,
  required String button,
}) =>
    '<div class="cd mc1"><div class="mh"><span class="mo">${esc(title)}</span>${km == null ? '' : '<b>${esc(km)}</b>'}</div>$map'
    '<div class="mt1">${road == null ? '' : '<div>${esc(road)}</div>'}${note == null ? '' : '<small>${esc(note)}</small>'}</div>'
    '<div class="mb">$button</div></div>';

/// One received offer with its answers.
String offerRowHtml({
  required String id,
  required String carrierId,
  required String price,
  required String status,
  required String? message,
  required bool pending,
  required bool busy,
  required bool openingChat,
  required int chat,
  required int yes,
  required int no,
  required String chatLabel,
  required String yesLabel,
  required String noLabel,
}) {
  String b(String action, String value, int icon, String label, String color, bool on) =>
      '<button type="button" class="tap" aria-label="${esc(label)}"${on ? ' ${tapAttr(action, value)}' : ' disabled'}>${iconHtml(icon, 24, color: color)}</button>';
  return '<div class="of"><div><b>${esc(price)}</b><small>${esc(status)}</small>${message == null ? '' : '<small>${esc(message)}</small>'}</div>'
      '${b('offer-chat', carrierId, chat, chatLabel, 'var(--ac)', !openingChat)}'
      '${pending ? b('offer-yes', id, yes, yesLabel, '#009688', !busy) + b('offer-no', id, no, noLabel, 'var(--iv)', !busy) : ''}'
      '${busy ? '<i class="sp1"></i>' : ''}</div>';
}

/// Laid over browserPageCss + browserDetailCss: only the load page's own.
const loadPageCss = '''
.ldp .tb:disabled{color:var(--tx)}
.ldp .gal{background:var(--tile)}.ldp .sl .ic{visibility:hidden}.ldp .sl img.bad~.ic{visibility:visible}
.ldp .cnt{position:absolute;right:10px;bottom:10px;padding:4px 9px;border-radius:12px;background:rgba(0,0,0,.55);color:#fff;font-size:calc(12px*var(--ts))}
.ldp .gal .fs{right:10px;top:10px;width:max(48px,calc(24px*var(--ts) + 16px));height:max(48px,calc(24px*var(--ts) + 16px));background:rgba(0,0,0,.45)}
.ldp .clr{display:flex;justify-content:flex-end}
.ldp .add1{display:flex;width:100%}.ldp .add1w{margin-bottom:12px}.ldp .first .cd{margin-top:0}
.ldp .rc{padding:16px}.ldp .rt{display:flex;align-items:center}.ldp .re{flex:1 1 0;min-width:0}.ldp .re.e{text-align:right}
.ldp .fl{font-size:calc(26px*var(--ts));line-height:1}.ldp .re .low{margin-top:4px;overflow:visible}
.ldp .re b{display:block;width:max-content;font-size:calc(24px*var(--ts));line-height:1.05;letter-spacing:.2px;white-space:nowrap;transform-origin:0 0}
.ldp .re.e .low{display:flex;justify-content:flex-end}.ldp .re.e b{flex:none;transform-origin:100% 0}
.ldp .cty{overflow-wrap:anywhere;font-size:calc(16px*var(--ts));color:var(--soft);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.ldp .md{flex:none;padding:0 6px;text-align:center}.ldp .md .ic{margin-top:4px}
.ldp .mo{font-size:calc(11px*var(--ts));letter-spacing:.6px;color:var(--route)}
.ldp .rc hr{height:1px;border:0;margin:14px 0 12px;background:var(--ln)}
.ldp .pl{display:flex;align-items:flex-end;gap:10px}
.ldp .pb1{flex:none;max-width:calc((100% - 10px)*.6)}.ldp .pb1>div{display:flex;align-items:baseline;width:max-content;transform-origin:0 100%;white-space:nowrap}
.ldp .pb1 b{font-size:calc(36px*var(--ts));line-height:1;letter-spacing:.2px}.ldp .pb1 span{margin-left:6px;font-size:calc(16px*var(--ts));color:var(--soft)}
.ldp .pl p{max-width:calc((100% - 10px)*.4);text-align:right;font-size:calc(14px*var(--ts));color:var(--soft);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.ldp .nt{font-size:calc(17px*var(--ts));line-height:1.35;white-space:pre-wrap;overflow-wrap:anywhere}
.ldp .mc1{padding:0;margin-top:12px;overflow:hidden}
.ldp .mh{display:flex;align-items:center;justify-content:space-between;padding:14px 14px 10px}.ldp .mh .mo{letter-spacing:1px;color:var(--soft)}.ldp .mh b{font-size:calc(20px*var(--ts));letter-spacing:.2px;color:var(--ac)}
.ldp .mp{position:relative;height:210px;overflow:hidden;background:var(--hero)}.ldp .mp.off{background:none;display:grid;place-items:center;color:var(--soft)}.ldp .mp:active{filter:none!important}
.ldp .mp>img{position:absolute;max-width:none}.ldp .mp>img.bad{display:none}
.ldp .mp svg{position:absolute;inset:0;width:100%;height:100%}.ldp .mp polyline{fill:none;stroke:var(--ac);stroke-width:4;stroke-linecap:round;stroke-linejoin:round}
.ldp .pin{position:absolute;width:34px;height:34px;border-radius:50%;border:2.5px solid #fff;color:#fff;font-weight:400;display:grid;place-items:center;box-shadow:0 0 6px rgba(0,0,0,.54)}.ldp .pna{background:var(--route)}.ldp .pz{background:var(--af)}
.ldp .at{position:absolute;right:15px;bottom:16px;height:24px;opacity:.5;display:flex;align-items:center;gap:14px}.ldp .at img{height:24px}
.ldp .mt1{padding:10px 14px 4px}.ldp .mt1 small{display:block;margin-top:3px;font-size:calc(12px*var(--ts));color:var(--soft)}
.ldp .mb{padding:0 8px 8px}
.ldp .nav{display:flex;flex-wrap:wrap;gap:0 10px;margin-top:16px}.ldp .nav .ob{max-width:100%;text-align:left}.ldp .pl p{min-width:0;overflow-wrap:anywhere}
.ldp .rep{margin-top:40px}.ldp .nav+.rep{margin-top:24px}.ldp .in>*:not(.nav)+.ow>.ofs{margin-top:32px}
.ldp .ofs h4{margin:0 0 10px;font-size:calc(14px*var(--ts));font-weight:400;letter-spacing:.1px}
.ldp .of{display:flex;align-items:center;padding:6px 0}.ldp .of>div{flex:1;min-width:0;overflow-wrap:anywhere}.ldp .of small{display:block;font-size:calc(12px*var(--ts));line-height:1.33;letter-spacing:.4px}
.ldp .of button{flex:none;width:max(48px,calc(24px*var(--ts) + 16px));height:max(48px,calc(24px*var(--ts) + 16px));display:grid;place-items:center}
.ldp .sp1{width:16px;height:16px;border-radius:50%;border:2px solid var(--ac);border-right-color:transparent;animation:blpspin 1s linear infinite}
.ldp .err{margin-bottom:8px;color:var(--error)}
''';
