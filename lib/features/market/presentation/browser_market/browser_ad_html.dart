// A TIR Bazarı ad's page as HTML for the phone's own scrolling. Pure text
// building, every value escaped.
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// Title, price, number, views, time and place (_head).
String adHeadHtml({
  required String? banner,
  required String title,
  required bool vip,
  required int vipIcon,
  required String price,
  required String number,
  required int copy,
  required List<(int icon, String text)> meta,
}) =>
    '${banner == null ? '' : '<div class="sbn">${esc(banner)}</div>'}'
    '<div class="ti"><h1>${esc(title)}</h1>${vip ? vipBadgeHtml(vipIcon) : ''}</div>'
    '<div class="apr"><b>${esc(price)}</b><button type="button" class="tap" ${tapAttr('copy-no')}>${esc(number)}${iconHtml(copy, 16)}</button></div>'
    '<div class="meta">${[for (final (icon, text) in meta) '<span>${iconHtml(icon, 18)}${esc(text)}</span>'].join()}</div>';

String vipBadgeHtml(int icon, {bool big = false}) =>
    '<span class="vb${big ? ' big' : ''}">${iconHtml(icon, big ? 18 : 14)}VIP</span>';

String adSpecsHtml(List<(int icon, String label, String value)> rows) =>
    '<div class="bx sc">${[
      for (final (icon, label, value) in rows)
        '<div class="sr"><em>${iconHtml(icon, 26)}</em><span>${esc(label)}</span><p>${esc(value)}</p></div>'
    ].join()}</div>';

String adSellerHtml({
  required String avatar,
  required bool online,
  required String name,
  required String? onlineLabel,
  required String? verifiedLabel,
  required int dot,
  required int verified,
  required int chevron,
}) =>
    '<div class="bx sel tap" role="button" ${tapAttr('seller')}><span class="aw">$avatar<i class="od${online ? ' on' : ''}"></i></span>'
    '<div><p>${esc(name)}</p><div class="sw">'
    '${onlineLabel == null ? '' : '<span class="gr">${iconHtml(dot, 9)}${esc(onlineLabel)}</span>'}'
    '${verifiedLabel == null ? '' : '<span>${iconHtml(verified, 15, color: 'var(--on)')}${esc(verifiedLabel)}</span>'}</div></div>'
    '${iconHtml(chevron, 24, color: 'var(--ic0)')}</div>';

/// "Önə çıxar": the three cards (MarketPromoOptions).
String adPromoHtml({required String? hint, required String title, required List<(String kind, String name, String icon, String? from, String soon)> cards}) =>
    '${hint == null ? '' : '<p class="ph1">${esc(hint)}</p>'}<h4>${esc(title)}</h4><div class="pcs">${[
      for (final (kind, name, icon, from, soon) in cards)
        '<div class="apc tap" role="button" ${tapAttr('promo', kind)}><div class="apt"><div data-fit><b>${esc(name)}</b></div><img src="${esc(icon)}" alt=""></div>'
            '${from == null ? '<p>${esc(soon)}</p>' : '<div class="low" data-fit><span>${esc(from)}</span></div>'}</div>'
    ].join()}</div>';

String adTextHtml({required String title, required String text, required bool open, required int icon}) =>
    '<div class="dh"><h2>${esc(title)}</h2><button type="button" class="tap" ${tapAttr('desc')}>${iconHtml(icon, 24)}</button></div>'
    '<p class="dt1${open ? ' op' : ''}">${esc(text)}</p>';

/// "Yerləşmə" (MarketLocationCard); [stacked] = the button under the text.
String adPlaceHtml({
  required String title,
  required String place,
  required String note,
  required int pin,
  required String? button,
  required bool stacked,
}) =>
    '<h2>${esc(title)}</h2><div class="bx lc${stacked ? ' st1' : ''}"><div class="lp">${iconHtml(pin, 30, color: 'var(--err)')}'
    '<div><div>${esc(place)}</div><small>${esc(note)}</small></div></div>${button ?? ''}</div>';

/// One similar ad (MarketCard, compact).
class SimilarAdData {
  final String id, name, price, details;
  final String? year;
  final String photo; // photoHtml
  final bool liked, barter, credit, onOrder, sold, premium, vip;
  const SimilarAdData({
    required this.id,
    required this.name,
    required this.year,
    required this.price,
    required this.details,
    required this.photo,
    required this.liked,
    required this.barter,
    required this.credit,
    required this.onOrder,
    required this.sold,
    required this.premium,
    required this.vip,
  });
}

String similarAdHtml(
  SimilarAdData c, {
  required int truck,
  required int heart,
  required int heartEmpty,
  required int swap,
  required int percent,
  required String premiumIcon,
  required String vipIcon,
  required String onOrderLabel,
  required String soldLabel,
  required String likeLabel,
}) {
  final marks = [
    if (c.premium) '<img src="${esc(premiumIcon)}" alt="Premium">',
    if (c.vip) '<img src="${esc(vipIcon)}" alt="VIP">',
  ].join();
  return '<div class="sa tap" role="button" ${tapAttr('open', c.id)}><div class="sph">${iconHtml(truck, 36, color: 'var(--soft)')}${c.photo}'
      '<button type="button" class="ht${c.liked ? ' on' : ''}" aria-label="${esc(likeLabel)}" ${tapAttr('like', c.id)}>${iconHtml(c.liked ? heart : heartEmpty, 18)}</button>'
      '${c.barter || c.credit ? '<div class="db">${c.barter ? '<em>${iconHtml(swap, 16.12)}</em>' : ''}${c.credit ? '<em class="cr1">${iconHtml(percent, 16.12)}</em>' : ''}</div>' : ''}'
      '${c.onOrder ? '<span class="oo">${esc(onOrderLabel)}</span>' : ''}${c.sold ? '<div class="sold">${esc(soldLabel)}</div>' : ''}</div>'
      '<div class="stx"><div class="n">${esc(c.name)}</div>${c.year == null ? '' : '<small>${esc(c.year)}</small>'}'
      '<div class="p"><b>${esc(c.price)}</b>$marks</div><small class="d">${esc(c.details)}</small></div></div>';
}

/// Laid over browserPageCss + browserDetailCss: only the ad page's own.
const adPageCss = '''
.adp .in>.gw{margin:0 12px}.adp .gal{border-radius:18px;aspect-ratio:1.7}
.adp .gal .rb1{width:calc(24px*var(--ts) + 16px);height:calc(24px*var(--ts) + 16px);background:rgba(0,0,0,.55)}
.adp .gal .lt,.adp .gal .rg{top:calc(50% - 12px*var(--ts) - 8px)}.adp .gal .lt{left:8px}.adp .gal .rg{right:8px}.adp .gal .fs{right:12px;bottom:12px}
.adp .pill{position:absolute;right:12px;top:12px;display:flex;align-items:center;padding:6px 12px;border-radius:14px;background:rgba(0,0,0,.6);color:#fff;pointer-events:none}.adp .pill .ic{margin-right:6px}
.adp .vb{flex:none;display:inline-flex;align-items:center;gap:4px;padding:3px 8px;border-radius:20px;background:var(--gold);color:#000;font-size:calc(12px*var(--ts));font-weight:700}.adp .vb.big{position:absolute;left:12px;top:12px;padding:5px 12px;font-size:calc(15px*var(--ts));pointer-events:none}
.adp .hd1{margin-top:14px}
.adp .sbn{margin-bottom:12px;padding:12px;border:1px solid var(--ln);border-radius:12px;background:var(--alt);font-size:calc(13.5px*var(--ts));line-height:1.35;white-space:pre-line}
.adp .ti{display:flex;align-items:flex-start}.adp .ti h1{flex:1;min-width:0;font-size:calc(24px*var(--ts));font-weight:700;overflow-wrap:anywhere}
.adp .apr{display:flex;align-items:center;margin-top:4px}.adp .apr b{flex:1;min-width:0;font-size:calc(28px*var(--ts));color:var(--ac)}
.adp .apr button{flex:none;display:flex;align-items:center;gap:4px;font-size:calc(13px*var(--ts));color:var(--soft);white-space:nowrap}
.adp .meta{display:flex;flex-wrap:wrap;gap:6px 14px;margin-top:10px;color:var(--soft);font-size:calc(13.5px*var(--ts))}.adp .meta span{display:flex;align-items:center;gap:5px}
.adp .bx{border:1px solid var(--ln);border-radius:16px;background:var(--card)}
.adp .sc{margin-top:14px;padding:6px 14px}.adp .sr{display:flex;align-items:center;padding:10px 0}.adp .sr+.sr{border-top:1px solid var(--ln)}
.adp .sr em{flex:none;width:42px;height:42px;display:grid;place-items:center;border-radius:12px;background:var(--sq);color:var(--soft)}
.adp .sr span{flex:none;margin:0 12px 0 14px;font-size:calc(15px*var(--ts));color:var(--soft);white-space:nowrap}.adp .sr p{flex:1;min-width:0;text-align:right;font-size:calc(16px*var(--ts));overflow-wrap:break-word}
.adp .sel{margin-top:12px;padding:12px;display:flex;align-items:center}.adp .sel>div{flex:1;min-width:0;margin-left:12px}.adp .sel p{font-size:calc(16px*var(--ts));overflow-wrap:anywhere}
.adp .aw{position:relative;flex:none}.adp .od{position:absolute;right:-1px;bottom:-1px;width:11.8px;height:11.8px;border-radius:50%;border:2px solid var(--hero);background:var(--soft)}.adp .od.on{background:var(--on)}
.adp .sw{display:flex;flex-wrap:wrap;gap:0 10px;margin-top:2px;font-size:calc(12.5px*var(--ts))}.adp .sw span{display:flex;align-items:center;gap:4px}.adp .gr{color:var(--on)}
.adp .pro{margin-top:16px}.adp .ph1{margin-bottom:8px!important;font-size:calc(13px*var(--ts));color:var(--soft)}.adp h4{margin:0 0 8px;font-size:calc(17px*var(--ts));font-weight:700}
.adp .pcs{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px}.adp .apc{padding:10px 8px 10px 10px;border-radius:14px;background:var(--card);box-shadow:inset 0 0 0 1px var(--so35)}
.adp .apt{display:flex;align-items:center;gap:4px}.adp .apt>div{flex:1;min-width:0}.adp .apt b{display:block;width:max-content;font-size:calc(16px*var(--ts));transform-origin:0 50%}.adp .apt img{width:26px;height:26px}
.adp .apc .low{margin-top:6px}.adp .apc .low span{display:block;width:max-content;font-size:calc(14px*var(--ts));color:var(--blue);transform-origin:0 0}.adp .apc p{margin-top:6px;font-size:calc(13px*var(--ts));color:var(--soft)}
.adp .dsc,.adp .plc{margin-top:16px}.adp .dh{display:flex;align-items:center}.adp .dh h2{flex:1}.adp .dh button{width:max(48px,calc(24px*var(--ts) + 16px));height:max(48px,calc(24px*var(--ts) + 16px));display:grid;place-items:center;color:var(--iv)}
.adp .dt1{font-size:calc(15px*var(--ts));line-height:1.4;color:var(--soft);white-space:pre-wrap;overflow-wrap:anywhere}.adp .dt1:not(.op){display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
.adp .lc{display:flex;align-items:center;margin-top:8px;padding:14px}.adp .lp{flex:1;min-width:0;display:flex;align-items:center;gap:10px}.adp .lp>div{min-width:0;overflow-wrap:break-word}.adp .lp small{display:block;font-size:calc(12px*var(--ts));color:var(--soft)}
.adp .lc.st1{display:block}.adp .st1 .lp{align-items:flex-start}.adp .st1 .fbt{width:100%;margin-top:10px}.adp .lc .fbt{flex:none}
.adp .rep{margin-top:6px}
.adp .sim{margin:16px 0 0!important}.adp .smh{display:flex;align-items:center;padding:0 16px}.adp .smh h2{flex:1;min-width:0;overflow-wrap:anywhere}.adp .smh button{min-height:48px;padding:0 12px;display:flex;align-items:center;flex:none;font-size:calc(14px*var(--ts));letter-spacing:.1px;color:var(--ac)}
.adp .side{display:flex;gap:10px;height:250px;padding:0 16px;overflow-x:auto;overflow-y:hidden;touch-action:pan-x pan-y;scrollbar-width:none}.adp .side::-webkit-scrollbar{display:none}
.adp .sa{flex:none;width:180px;height:100%;overflow:hidden;border:1px solid var(--ln);border-radius:16px;background:var(--card)}
.adp .sph{position:relative;aspect-ratio:1.45;overflow:hidden;background:var(--alt);display:grid;place-items:center}.adp .sph>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.adp .sph>img.bad{display:none}
.adp .ht{position:absolute;right:6px;top:6px;padding:7px;border-radius:50%;background:rgba(0,0,0,.45);color:#fff;display:grid}.adp .ht.on{color:var(--ac)}
.adp .db{position:absolute;left:8px;top:8px;display:flex;gap:5px}.adp .db em{width:26px;height:26px;border-radius:50%;background:var(--on);color:#fff;display:grid;place-items:center}.adp .db .cr1{background:var(--pv)}
.adp .oo{position:absolute;left:8px;bottom:8px;padding:3px 8px;border-radius:10px;background:var(--af);color:#fff;font-size:calc(12px*var(--ts))}
.adp .sold{position:absolute;inset:0;display:grid;place-items:center;background:rgba(0,0,0,.55);color:#fff;font-size:calc(18px*var(--ts));font-weight:700}
.adp .stx{padding:8px 10px 10px}.adp .stx .n{font-size:calc(14.5px*var(--ts));white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.adp .stx small{display:block;font-size:calc(12px*var(--ts));color:var(--soft)}
.adp .stx .p{display:flex;align-items:center;gap:4px;margin-top:2px}.adp .stx .p b{flex:1;min-width:0;font-size:calc(17px*var(--ts));color:var(--ac);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.adp .stx .p img{width:18px;height:18px}
.adp .stx .d{margin-top:2px;display:-webkit-box!important;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
''';
