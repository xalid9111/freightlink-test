// TIR Bazarı as HTML for the phone's own scrolling (the look on top of
// browserPageCss). Pure text building, every value escaped.
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// What one ad's card shows (MarketFeedCard).
class MarketCardData {
  final String id, price, name, details, place;

  /// The light copy first, then the original.
  final String? photo, light;
  final bool liked, barter, credit, onOrder, sold, premium, vip;
  const MarketCardData({
    required this.id,
    required this.price,
    required this.name,
    required this.details,
    required this.place,
    required this.photo,
    required this.light,
    this.liked = false,
    this.barter = false,
    this.credit = false,
    this.onOrder = false,
    this.sold = false,
    this.premium = false,
    this.vip = false,
  });
}

/// The signs and words of the cards, the same for every card.
class MarketCardLook {
  final int truck, heart, heartEmpty, swap, percent;
  final String premiumIcon, vipIcon, onOrderLabel, soldLabel, likeLabel;
  const MarketCardLook({
    required this.truck,
    required this.heart,
    required this.heartEmpty,
    required this.swap,
    required this.percent,
    required this.premiumIcon,
    required this.vipIcon,
    required this.onOrderLabel,
    required this.soldLabel,
    required this.likeLabel,
  });
}

/// A web picture: [light] first, the original when it does not come.
String photoHtml(String? url, String? light, {String style = ''}) {
  final original = safeImageUrl(url);
  if (original == null) return '';
  final first = safeImageUrl(light) ?? original;
  return '<img src="${esc(first)}"${first == original ? '' : ' data-o="${esc(original)}"'} decoding="async" alt=""'
      '${style.isEmpty ? '' : ' style="$style"'}>';
}

/// The same card as MarketFeedCard (market_card.dart).
String marketCardHtml(MarketCardData c, MarketCardLook l) {
  final marks = [
    if (c.premium) '<img src="${esc(l.premiumIcon)}" alt="Premium">',
    if (c.vip) '<img src="${esc(l.vipIcon)}" alt="VIP">',
  ].join();
  return '<div class="mc tap" role="button" ${tapAttr('open', c.id)}><div class="ph">${iconHtml(l.truck, 36, color: 'var(--soft)')}'
      '${photoHtml(c.photo, c.light)}'
      '<button type="button" class="ht${c.liked ? ' on' : ''}" aria-label="${esc(l.likeLabel)}" aria-pressed="${c.liked}" ${tapAttr('like', c.id)}>'
      '${iconHtml(c.liked ? l.heart : l.heartEmpty, 18)}</button>'
      '${c.barter || c.credit ? '<div class="db">${c.barter ? '<em>${iconHtml(l.swap, 16.12)}</em>' : ''}${c.credit ? '<em class="cr1">${iconHtml(l.percent, 16.12)}</em>' : ''}</div>' : ''}'
      '${c.onOrder ? '<span class="oo">${esc(l.onOrderLabel)}</span>' : ''}'
      '${c.sold ? '<div class="sold">${esc(l.soldLabel)}</div>' : ''}</div>'
      '<b class="pc1">${esc(c.price)}</b><div class="nm">${esc(c.name)}</div>'
      '${c.details.isEmpty ? '' : '<div class="dl">${esc(c.details)}</div>'}'
      '<div class="ll"><span>${esc(c.place)}</span>$marks</div></div>';
}

/// The page's banner (PageHeroBanner): [words] with [photo] appear together
/// with the picture; [known] false = only its ground (the first visit).
String marketBannerHtml({
  required String? photo,
  required String? light,
  required String place,
  required double zoom,
  required bool known,
  required bool texts,
  required String kicker,
  required String title,
  required String accent,
  required String subtitle,
  required int icon,
  required int pencil,
  required String? editLabel,
}) {
  final img = photoHtml(photo, light, style: 'object-position:$place${zoom == 1 ? '' : ';transform:scale($zoom);transform-origin:$place'}');
  final words = !texts
      ? ''
      : '<div class="wd${editLabel == null ? '' : ' adm'}"><div class="kk"><u></u>${esc(kicker.toUpperCase())}</div>'
          '<div class="tt"><p>${esc(title)}</p><p class="a">${esc(accent)}</p></div><div class="st">${esc(subtitle)}</div></div>';
  return '<div class="ban${img.isEmpty ? '' : ' pic'}">$img${known ? iconHtml(icon, 90, color: 'var(--ac)').replaceFirst('class="ic"', 'class="ic gi"') : ''}$words'
      '${editLabel == null ? '' : '<button type="button" class="ed tap" aria-label="${esc(editLabel)}" ${tapAttr('hero-edit')}>${iconHtml(pencil, 20)}</button>'}</div>';
}

/// Laid over browserPageCss: only what TIR Bazarı has of its own.
const marketPageCss = '''
.mkt .dayroad,.mkt .road,.mkt .sky{display:none!important}
.mkt .in{display:grid;grid-template-columns:repeat(var(--cols),minmax(0,1fr));column-gap:12px;align-content:start;padding:10px 16px var(--pb)}
.mkt .in>*{grid-column:1/-1;min-width:0}.mkt .in>.c1{grid-column:auto;height:var(--ch);margin-bottom:18px}
.mkt .top{display:flex;align-items:center}.mkt .top h1{flex:1;min-width:0;margin:0 0 0 10px;font-size:calc(26px*var(--ts));font-weight:700;line-height:1.43}
.mkt .ib{position:relative;width:max(48px,calc(28px*var(--ts) + 16px));height:max(48px,calc(28px*var(--ts) + 16px));flex:none;display:grid;place-items:center}
.mkt .ib .bdg{left:29.5px;top:4.5px}.mkt .ib.fv{color:var(--iv)}
.mkt .ban{position:relative;height:150px;margin-top:8px;border-radius:18px;overflow:hidden;background:linear-gradient(to bottom right,var(--card),var(--g18))}
.mkt .ban>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:0}.mkt .ban>img.ok{opacity:1}.mkt .ban>img.bad{display:none}
.mkt .ban .gi{position:absolute;left:calc((100% - 1em)*.875);top:calc((100% - 1em)*.65);opacity:.12}
.mkt .pic .gi,.mkt .pic .wd{visibility:hidden}.mkt .pic .bad~.gi,.mkt .pic .ok~.wd,.mkt .pic .bad~.wd{visibility:visible}
.mkt .wd{position:absolute;inset:0;padding:0 16px;display:flex;flex-direction:column;justify-content:center}.mkt .wd.adm{padding-right:52px}
.mkt .pic .wd{color:#fff;text-shadow:0 0 12px rgba(0,0,0,.6);background:linear-gradient(to right,rgba(0,0,0,.8),rgba(0,0,0,.4) 50%,transparent 90%)}
.mkt .kk{display:flex;align-items:center;gap:7px;color:var(--ac);font-size:calc(11px*var(--ts));letter-spacing:1.2px;text-shadow:none}
.mkt .kk u{width:7px;height:7px;border-radius:50%;background:var(--af)}
.mkt .tt{margin-top:4px;font-size:calc(20px*var(--ts));font-weight:700;line-height:1.15;letter-spacing:.2px}
.mkt .tt p{margin:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mkt .tt .a{color:var(--ac)}
.mkt .st{margin-top:4px;font-size:calc(12.5px*var(--ts));line-height:1.3;color:var(--soft);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mkt .pic .st{color:rgba(255,255,255,.85)}
.mkt .ed{position:absolute;right:10px;top:10px;width:48px;height:48px;border-radius:50%;background:rgba(0,0,0,.55);color:#fff!important;display:grid;place-items:center}
.mkt .new{display:block;width:100%;min-height:58px;margin-top:14px!important;padding:12px 18px!important;border-radius:18px;background:var(--af);color:#fff!important}
.mkt .new div{display:flex;justify-content:center}.mkt .new span{display:flex;align-items:center;gap:10px;flex:none;font-size:calc(19px*var(--ts));letter-spacing:0;line-height:1.43;white-space:nowrap}
.mkt .sb{display:flex;align-items:center;height:calc(40px*var(--ts) + 16px);margin-top:14px;padding-right:calc(12px*var(--ts) - 12px);border-radius:14px;background:var(--card);border:1px solid var(--ln)}
.mkt .sb .q{flex:1;min-width:0;height:100%;display:flex;align-items:center;text-align:left;font-size:calc(16px*var(--ts));letter-spacing:.5px}
.mkt .sb .ib{width:48px;height:48px}.mkt .sb .q .ic{width:47px;margin-right:calc(16px*var(--ts) - 12px);text-align:center}.mkt .sb .q span{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mkt .sb .hint{color:var(--soft)}
.mkt .sb .x{color:var(--soft)!important}.mkt .sb .on{color:var(--ac)!important}
.mkt .sp{height:16px}
.mkt .gap{display:none}.mkt .adw{width:100%;max-width:none}
.mkt .xl{margin-bottom:14px}.mkt .xl>div:first-child{display:flex;align-items:center;gap:6px;font-size:calc(15px*var(--ts));font-weight:700}.mkt .xl>div img{width:20px;height:20px}
.mkt .xs{display:flex;gap:10px;height:92px;margin-top:8px;overflow-x:auto;overflow-y:hidden;touch-action:pan-x pan-y;scrollbar-width:none}.mkt .xs::-webkit-scrollbar{display:none}
.mkt .xc{flex:none;width:230px;overflow:hidden;display:flex;flex-direction:column;justify-content:safe center;padding:10px;border-radius:14px;background:var(--card);border:1.4px solid var(--pp)}
.mkt .xc>*{flex:none;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mkt .xc div{font-size:calc(14.5px*var(--ts))}.mkt .xc small{margin-top:4px;font-size:calc(12.5px*var(--ts));color:var(--soft)}.mkt .xc b{margin-top:4px}
.mkt .ah{display:flex;align-items:center;margin-bottom:6px}.mkt .ah h2{flex:1;min-width:0;overflow-wrap:anywhere;margin:0;font-size:calc(22px*var(--ts));font-weight:700;line-height:1.43}
.mkt .ah button{flex:none;white-space:nowrap;display:flex;align-items:center;min-height:48px;padding:0 12px!important;color:var(--soft)!important;font-size:calc(14px*var(--ts))!important;letter-spacing:.1px!important}
.mkt .bc{display:inline-flex;align-items:center;max-width:100%;min-height:34px;margin:7px 0 13px;padding-left:16px;border:1px solid var(--ln);border-radius:8px;background:var(--alt);letter-spacing:.1px}
.mkt .bc span{min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.mkt .bc button{width:34px;height:32px;display:grid;place-items:center;color:var(--iv)!important;flex:none}
.mkt .mc{height:100%;overflow:hidden}
.mkt .ph{position:relative;height:140px;margin-bottom:8px;border-radius:14px;overflow:hidden;background:var(--alt);display:grid;place-items:center}
.mkt .ph>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.mkt .ph>img.bad{display:none}
.mkt .ht{position:absolute;right:6px;top:6px;padding:7px!important;border-radius:50%;background:rgba(0,0,0,.45)!important;color:#fff!important;display:grid}.mkt .ht.on{color:var(--ac)!important}
.mkt .db{position:absolute;left:8px;top:8px;display:flex;gap:5px}.mkt .db em{width:26px;height:26px;border-radius:50%;background:var(--on);color:#fff;display:grid;place-items:center}.mkt .db .cr1{background:var(--pv)}
.mkt .oo{position:absolute;left:8px;bottom:8px;padding:3px 8px;border-radius:10px;background:var(--af);color:#fff;font-size:calc(12px*var(--ts))}
.mkt .sold{position:absolute;inset:0;display:grid;place-items:center;background:rgba(0,0,0,.55);color:#fff;font-size:calc(18px*var(--ts));font-weight:700}
.mkt .mc>b,.mkt .nm,.mkt .dl,.mkt .ll span{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mkt .pc1{font-size:calc(17px*var(--ts));margin-bottom:2px}.mkt .nm{font-size:calc(14.5px*var(--ts))}.mkt .dl{font-size:calc(13px*var(--ts))}
.mkt .ll{display:flex;align-items:center;gap:4px;margin-top:2px;color:var(--soft);font-size:calc(12px*var(--ts))}.mkt .ll span{flex:1;min-width:0;margin-right:-4px}.mkt .ll img{width:18px;height:18px;object-fit:contain;flex:none}
.mkt .wait{padding:16px}.mkt .wait.big{padding:30px}
.mkt .none{padding:24px 24px 40px;text-align:center;color:var(--soft);line-height:1.4}.mkt .none.er{padding:24px;line-height:1.43}
.mkt .float{position:absolute;z-index:2;right:16px;bottom:var(--fb);opacity:0;transform:translateY(40%);pointer-events:none;transition:opacity .2s,transform .2s ease-out}
.mkt .float.on{opacity:1;transform:none;pointer-events:auto}
.mkt .float button{display:flex;align-items:center;padding:12px 18px;border-radius:40px;background:var(--af);color:#fff;font-size:calc(16px*var(--ts));box-shadow:0 3px 8px rgba(0,0,0,.45)}
.mkt .float span{margin-left:8px}.mkt .float u{width:8px;height:8px;margin-left:6px;border-radius:50%;background:#fff}
''';
