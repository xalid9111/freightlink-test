// The Yüklər page as HTML for the phone's own scrolling (owner, 27.12.2026:
// smooth also with the battery saver on). Pure text building: no browser, no
// Flutter widgets, so every value and its escaping is tested.
import 'dart:convert';

/// Any text from users / the server, safe inside HTML and attributes.
String esc(Object? v) => const HtmlEscape(HtmlEscapeMode.element).convert('${v ?? ''}').replaceAll('"', '&quot;').replaceAll("'", '&#39;');

/// Only pictures from the web (never "javascript:" and the like).
String? safeImageUrl(String? url) {
  final u = url == null ? null : Uri.tryParse(url.trim());
  return u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty ? url!.trim() : null;
}

/// Where the button last tapped on such a page stands on the screen (left, top,
/// width, height): its menu opens over it.
(double, double, double, double) browserTapBox = (0, 0, 0, 0);

/// One block of the page: the browser keeps it as it is until [html] changes.
class PageBlock {
  final String key;
  final String html;

  /// The block's own class (a card's place in a grid).
  final String cls;
  const PageBlock(this.key, this.html, {this.cls = ''});

  @override
  bool operator ==(Object other) => other is PageBlock && other.key == key && other.html == html && other.cls == cls;
  @override
  int get hashCode => Object.hash(key, html, cls);
}

/// A sign of Flutter's own icon font ([code] = IconData.codePoint).
String iconHtml(int code, double size, {String color = ''}) =>
    '<i class="ic" style="font-size:calc(${size}px*var(--ts))${color.isEmpty ? '' : ';color:$color'}">&#$code;</i>';

/// [name] = what the page does on a tap, [value] = with what.
String tapAttr(String name, [String value = '']) => 'data-a="${esc(name)}" data-v="${esc(value)}"';

/// A round photo; the initials stay under it (and alone when it fails).
String avatarHtml({
  required String? url,
  required String? lightUrl,
  required String initials,
  required double radius,
  double ax = 0,
  double ay = 0,
  double z = 1,
}) {
  final original = safeImageUrl(url);
  final first = safeImageUrl(lightUrl) ?? original;
  final place = '${((ax + 1) * 50).toStringAsFixed(2)}% ${((ay + 1) * 50).toStringAsFixed(2)}%';
  final img = first == null
      ? ''
      : '<img src="${esc(first)}"${original != null && original != first ? ' data-o="${esc(original)}"' : ''} alt=""'
          ' style="object-position:$place${z == 1 ? '' : ';transform:scale($z);transform-origin:$place'}">';
  return '<span class="av" style="width:${radius * 2}px;height:${radius * 2}px;font-size:${radius * 0.85}px">'
      '<b>${esc(initials)}</b>$img</span>';
}

/// What one load card shows (all of it from the real load).
class LoadCardData {
  final String id, route, weight, date, price, currency;
  final String? type, typeIcon; // the type's name and its own icon file
  final String avatar; // avatarHtml
  final bool premium, vip, liked;
  const LoadCardData({
    required this.id,
    required this.route,
    required this.weight,
    required this.date,
    required this.price,
    required this.currency,
    required this.avatar,
    this.type,
    this.typeIcon,
    this.premium = false,
    this.vip = false,
    this.liked = false,
  });
}

/// The signs and words of the cards, the same for every card.
class LoadCardLook {
  final int calendar, truck, chevron, heart, heartEmpty, share;
  final String premiumIcon, vipIcon, likeLabel, shareLabel;
  const LoadCardLook({
    required this.calendar,
    required this.truck,
    required this.chevron,
    required this.heart,
    required this.heartEmpty,
    required this.share,
    required this.premiumIcon,
    required this.vipIcon,
    required this.likeLabel,
    required this.shareLabel,
  });
}

/// The same card as CargoListRow (cargo_card.dart).
String loadCardHtml(LoadCardData c, LoadCardLook l) {
  final type = c.type == null
      ? ''
      : '<u></u>${c.typeIcon == null ? iconHtml(l.truck, 16, color: 'var(--soft)') : '<img class="ki" src="${esc(c.typeIcon)}" alt="">'}'
          '<span class="ty">${esc(c.type)}</span>';
  final marks = [
    if (c.premium) '<img class="mk" src="${esc(l.premiumIcon)}" alt="Premium">',
    if (c.vip) '<img class="mk" src="${esc(l.vipIcon)}" alt="VIP">',
  ].join();
  return '<div class="row"><div class="card tap" role="button" ${tapAttr('open', c.id)}>'
      '<div class="main"><div class="route">${esc(c.route)}</div><div class="second"><span class="ring">${c.avatar}</span>'
      '<div class="mt"><div class="fit" data-fit><span>${esc(c.weight)}$type<u></u>${iconHtml(l.calendar, 15, color: 'var(--soft)')}'
      '<span class="dt">${esc(c.date)}</span></span></div></div></div></div>'
      '<div class="price"><div class="pf" data-fit><b>${esc(c.price)}</b></div><small>${esc(c.currency)}</small></div>'
      '${iconHtml(l.chevron, 22, color: 'var(--soft)')}</div>'
      '<div class="btns">$marks<button type="button" class="rb tap${c.liked ? ' on' : ''}" aria-label="${esc(l.likeLabel)}" '
      'aria-pressed="${c.liked}" ${tapAttr('like', c.id)}>${iconHtml(c.liked ? l.heart : l.heartEmpty, 19)}</button>'
      '<button type="button" class="rb sh tap" aria-label="${esc(l.shareLabel)}" ${tapAttr('share', c.id)}>${iconHtml(l.share, 19)}</button>'
      '</div></div>';
}

/// What one Daşıyıcılar card shows (EmptyTruckCarrierCard).
class CarrierCardData {
  final String id, owner, avatar, name, free, route, kindTons, ready;
  final String? kindIcon;
  final bool verified, liked;

  /// One's own ad has no heart and "Redaktə et" only; no number = no call
  /// button (a visitor sees it and signs in first).
  final bool own, canCall;
  const CarrierCardData({
    required this.id,
    required this.owner,
    required this.avatar,
    required this.name,
    required this.free,
    required this.route,
    required this.kindTons,
    required this.ready,
    required this.kindIcon,
    required this.verified,
    required this.liked,
    required this.own,
    required this.canCall,
  });
}

/// The signs and words of the carrier cards.
class CarrierCardLook {
  final int truck, calendar, chevron, heart, heartEmpty, call, message, edit;
  final String verifiedBadge, callLabel, messageLabel, editLabel, likeLabel, unlikeLabel;
  const CarrierCardLook({
    required this.truck,
    required this.calendar,
    required this.chevron,
    required this.heart,
    required this.heartEmpty,
    required this.call,
    required this.message,
    required this.edit,
    required this.verifiedBadge,
    required this.callLabel,
    required this.messageLabel,
    required this.editLabel,
    required this.likeLabel,
    required this.unlikeLabel,
  });
}

/// The same card as EmptyTruckCarrierCard (empty_truck_widgets.dart). The
/// buttons carry the ad's id only; the number itself never stands in the page.
String carrierCardHtml(CarrierCardData c, CarrierCardLook l) {
  String button(String cls, String action, int icon, String label, [double size = 19]) =>
      '<button type="button" class="cb $cls tap" ${tapAttr(action, c.id)}>${iconHtml(icon, size)}<span>${esc(label)}</span></button>';
  return '<div class="car"><div class="ci tap" role="button" ${tapAttr('truck', c.id)}>'
      '<div class="ct"><span class="ring">${c.avatar}</span><div class="cn${c.verified ? ' v' : ''}"><b>${esc(c.name)}</b>'
      '${c.verified ? l.verifiedBadge : ''}<div class="fb" data-fit><span><i></i>${esc(c.free)}</span></div></div>'
      '${c.own ? '' : '<button type="button" class="ch tap${c.liked ? ' on' : ''}" aria-pressed="${c.liked}" '
          'aria-label="${esc(c.liked ? l.unlikeLabel : l.likeLabel)}" ${tapAttr('like-user', c.owner)}>'
          '${iconHtml(c.liked ? l.heart : l.heartEmpty, 20)}</button>'}</div>'
      '<div class="cl"></div><div class="cr"><div><div class="route">${esc(c.route)}</div><div class="cm">'
      '${c.kindIcon == null ? iconHtml(l.truck, 20, color: 'var(--soft)') : '<img src="${esc(c.kindIcon)}" alt="">'}<span>${esc(c.kindTons)}</span><u></u>'
      '${iconHtml(l.calendar, 16, color: 'var(--soft)')}<span>${esc(c.ready)}</span></div></div>${iconHtml(l.chevron, 24, color: 'var(--soft)')}</div></div>'
      '<div class="cbs">${c.own ? button('msgb own', 'truck-edit', l.edit, l.editLabel, 18) : '${!c.canCall ? '' : button('callb', 'call', l.call, l.callLabel)}'
          '${button('msgb', 'message', l.message, l.messageLabel)}'}</div></div>';
}

/// What one Premium place's ad card shows (PlaceAdCard).
class PlaceAdData {
  final String route, name, where;
  final String? photo, about;
  final int icon;
  final String fallback; // the default picture, under the photo
  const PlaceAdData({
    required this.route,
    required this.name,
    required this.where,
    required this.photo,
    required this.about,
    required this.icon,
    required this.fallback,
  });
}

/// The same strip as PlaceCrossStrip (promo_cross.dart): one card a page,
/// swiped left / right, dots under several.
String placeAdsHtml(List<PlaceAdData> ads,
    {required String badge, required String open, required int pin, required int chevron, String? Function(String url)? light}) {
  String card(PlaceAdData a) {
    final original = safeImageUrl(a.photo);
    final first = original == null ? null : safeImageUrl(light?.call(original)) ?? original;
    return '<div class="pa"><div class="pc tap" role="button" ${tapAttr('place', a.route)}>'
        '<div class="pp" style="background-image:url(&quot;${esc(a.fallback)}&quot;)">'
        '${first == null ? '' : '<img src="${esc(first)}"${first == original ? '' : ' data-o="${esc(original)}"'} alt="">'}</div>'
        '<div class="pi"><span class="pr">${esc(badge)}</span><div class="pn">${iconHtml(a.icon, 14, color: 'var(--ac)')}<b>${esc(a.name)}</b></div>'
        '${a.about == null ? '' : '<div class="pt">${esc(a.about)}</div>'}<div class="pw">'
        '${a.where.isEmpty ? '' : '${iconHtml(pin, 12, color: 'var(--soft)')}<span>${esc(a.where)}</span>'}'
        '<div class="po" data-fit><em>${esc(open)}${iconHtml(chevron, 14)}</em></div></div></div></div></div>';
  }

  return '<div class="gap half"></div><div class="adw"><div class="ads">${ads.map(card).join()}</div>'
      '${ads.length < 2 ? '' : '<div class="dots">${[for (var i = 0; i < ads.length; i++) '<i${i == 0 ? ' class="on"' : ''}></i>'].join()}</div>'}</div>'
      '<div class="gap half"></div>';
}

/// One counter under the slogan (StatCapsule).
String statHtml({required int icon, required String color, required String value, required String label, String? action}) =>
    '<span class="stat${action == null ? '' : ' tap'}" style="border-color:$color" title="${esc(label)}" aria-label="${esc('$label: $value')}"'
    '${action == null ? '' : ' role="button" ${tapAttr(action)}'}>'
    '<em style="background:color-mix(in srgb,$color 24%,transparent)">${iconHtml(icon, 10, color: color)}</em><b>${esc(value)}</b></span>';

/// The look of the whole page. Colours, the text size and the page's own
/// measures come as CSS variables (browserPageVars). "only light" by day:
/// Safari 27.3 (Adaptive Dark Mode) and Chrome's dark websites otherwise turn
/// a light page dark on a phone in dark mode (owner's pictures, 27.12.2026).
String browserPageCss({required String Function(String asset) asset}) => '''
@font-face{font-family:FLSans;src:url(${asset('assets/fonts/FreightLinkSans-Regular.ttf')});font-weight:400;font-display:block}
@font-face{font-family:FLSans;src:url(${asset('assets/fonts/FreightLinkSans-Bold.ttf')});font-weight:700;font-display:block}
@font-face{font-family:FLSigns;src:url(${asset('assets/fonts/signs/TirLinkSigns-Regular.ttf')});font-weight:400}
@font-face{font-family:FLSigns;src:url(${asset('assets/fonts/signs/TirLinkSigns-Bold.ttf')});font-weight:700}
@supports font-tech(color-COLRv1){@font-face{font-family:FLFlags;src:url(${asset('assets/fonts/flags/NotoColorEmoji-Flags.woff2')});unicode-range:U+1F1E6-1F1FF}}
@font-face{font-family:FLIcons;src:url(${asset('fonts/MaterialIcons-Regular.otf')});font-display:block}
.blp,.blp *{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
.blp{position:relative;width:100%;height:100%;overflow:hidden;background:var(--bg);color:var(--tx);font:400 calc(14px*var(--ts))/1.43 FLFlags,FLSans,FLSigns,Arial,sans-serif;letter-spacing:.25px;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none;-webkit-text-size-adjust:none;text-size-adjust:none}
.blp button{font:inherit;letter-spacing:inherit;color:inherit;background:none;border:0;padding:0;margin:0}
.blp.day{color-scheme:only light}
.blp .tap{cursor:pointer}.blp .tap:active{filter:brightness(1.18)}.day.blp .tap:active{filter:brightness(.95)}
.blp .ic{font-family:FLIcons;font-style:normal;font-weight:400;line-height:1;letter-spacing:0;display:inline-block;flex:none;direction:ltr}
.blp .dayroad{position:absolute;inset:0;display:none;background:var(--bg) var(--road) top/cover no-repeat}
.blp.day .dayroad{display:block}.blp .dayroad i{position:absolute;inset:0;background:linear-gradient(var(--bg0) 33%,var(--bg) 46%)}
.blp .dayroad b{position:absolute;inset:0;background:var(--bg);opacity:0}
.blp .scr{position:absolute;inset:0;overflow-x:hidden;overflow-y:auto;-webkit-overflow-scrolling:touch;overscroll-behavior-y:contain;touch-action:pan-y;scrollbar-width:none}
.blp .scr::-webkit-scrollbar{display:none}
.blp .in{position:relative;isolation:isolate;min-height:100%;padding-bottom:var(--pb)}
.blp .road{position:absolute;z-index:-1;top:0;left:0;right:0;height:var(--vh);background:linear-gradient(var(--bg0) 85%,var(--bg)),var(--road) top/cover no-repeat}
.blp .sky{position:absolute;z-index:-1;left:0;right:0;bottom:100%;height:900px;background:#04142D}
.blp.day .road,.blp.day .sky{display:none}
.blp .guard{position:absolute;left:0;right:0;bottom:0;touch-action:none}
.blp .hero{padding:var(--pt) 16px 16px}
.blp .hd{display:flex;align-items:center}.blp .hd>div:first-child{flex:1;min-width:0}
.blp .brand{display:flex;width:max-content;transform-origin:0 50%;line-height:1;white-space:nowrap}.blp .brand>span{position:relative;width:calc(34.54px*var(--ts));margin-right:5.4px;flex:none}
.blp .brand>span img{position:absolute;inset:0;width:100%;height:100%;object-fit:contain}
.blp .wm{font-size:calc(18px*var(--ts));font-weight:700;line-height:1.43;letter-spacing:.2px;color:var(--base)}.blp .wm b{color:var(--ac)}
.blp .site{font-size:calc(8px*var(--ts));line-height:1.1;letter-spacing:.3px;color:var(--base)}
.blp .slog{width:fit-content;max-width:100%;margin-top:2px;font-size:calc(12.5px*var(--ts));line-height:1.2;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;text-shadow:0 0 5px var(--bg95),0 0 2px var(--bg80)}
.blp .slog b{font-weight:400;color:var(--ac)}
.blp .circles{display:flex;gap:10px;flex:none}
.blp .hc{position:relative;width:42px;height:42px;border-radius:50%;background:var(--glass);border:1px solid var(--tl)!important;display:grid;place-items:center}
.blp .hc.me{width:48.3px;height:48.3px;margin:-3.15px}
.blp .bdg{position:absolute;left:23px;top:5px;min-width:16px;height:16px;padding:0 4px;border-radius:8px;color:#fff;font-size:calc(11px*var(--ts));line-height:16px;letter-spacing:.5px;text-align:center}
.blp .ver{position:absolute;right:-2px;bottom:-2px;width:18px;height:18px;display:grid;place-items:center;background:radial-gradient(circle,#fff 27%,transparent 29%)}
.blp .stats{margin-top:5px;height:22px}.blp .stats>div{display:flex;width:max-content;gap:5px;transform-origin:0 0}
.blp .stat{display:flex;align-items:center;height:22px;min-width:66px;padding:0 9px 0 3px;border:1.6px solid;border-radius:11px;background:var(--card92);white-space:nowrap}
.blp .stat em{width:16px;height:16px;border-radius:50%;display:grid;place-items:center;margin-right:5px;flex:none}
.blp .stat b{flex:1;text-align:center;font-size:calc(11.5px*var(--ts));line-height:1;font-variant-numeric:tabular-nums}
.blp .room{margin:8px -16px 0;aspect-ratio:var(--room)}
.blp .acts{display:flex;align-items:center;justify-content:space-between;margin-top:14px;gap:8px}
.blp .jobs{flex:none;white-space:nowrap;background:var(--jobs);border:1px solid var(--tl)!important;border-radius:18px;padding:5px 13px!important;text-align:center;font-size:calc(13px*var(--ts))!important}
.blp .jobs img{display:block;height:26px;margin:0 auto 2px}
.blp .add{position:relative;padding-right:20px!important;height:40px;display:flex;align-items:center;min-width:0}
.blp .add .plate{min-width:0;background:var(--card92);border:1px solid var(--ln);border-radius:23px;padding:8px 26px 8px 14px;font-size:calc(13.2px*var(--ts));white-space:nowrap;box-shadow:0 4px 12px rgba(0,0,0,.45)}
.blp .add span{display:block;width:max-content;transform-origin:0 0}
.blp .add em{position:absolute;right:0;top:0;width:40px;height:40px;border-radius:50%;background:var(--af);color:#fff;display:grid;place-items:center;box-shadow:0 3px 10px rgba(212,66,14,.4)}
.blp .types{display:flex;gap:12px;height:64px;margin:14px 16px 0;overflow-x:auto;overflow-y:hidden;touch-action:pan-x pan-y;scrollbar-width:none}
.blp .types::-webkit-scrollbar{display:none}
.blp .types button{width:64px;flex:none;display:flex;flex-direction:column;align-items:center;justify-content:center}
.blp .types em{width:64px;height:27px;background:currentColor;-webkit-mask:var(--m) center/contain no-repeat;mask:var(--m) center/contain no-repeat}
.blp .types div{width:64px;margin-top:6px;overflow:hidden}.blp .types span{display:block;width:fit-content;margin:0 auto;font-size:calc(11px*var(--ts));white-space:nowrap;transform-origin:0 50%}
.blp .types u{height:2.5px;width:0;margin-top:3px;border-radius:2px;background:var(--ac);transition:width .15s}
.blp .types .on{color:var(--ac)}.blp .types .on u{width:24px}
.blp .srch{margin:14px 16px 0;padding:11px;border-radius:18px;background:var(--card);border:1px solid var(--ln)}
.blp .srch .t{display:flex;align-items:center;gap:6px;min-height:20px}.blp .srch .t span{flex:1}
.blp .lnk{color:var(--ac)!important;font-size:calc(14px*var(--ts))!important;letter-spacing:.1px!important;padding:10px 12px!important;display:inline-flex;align-items:center;gap:8px}
.blp .ends{display:flex;margin-top:8px;align-items:center}
.blp .end{flex:1 1 0;min-width:0;min-height:52px;padding:8px 12px!important;border-radius:12px;background:var(--hero);border:1px solid var(--ln)!important;text-align:left;display:flex;flex-direction:column;justify-content:center}
.blp .end.on{border-color:var(--ac)!important}
.blp .end small{font-size:calc(11px*var(--ts));color:var(--soft)}.blp .end span{font-size:calc(14.5px*var(--ts));white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:100%}
.blp .swap{width:calc(24px*var(--ts) + 16px);height:48px;color:var(--ac)!important;display:grid;place-items:center;flex:none}
.blp .mine{font-size:calc(12px*var(--ts));color:var(--soft);margin:6px 0}
.blp .chips{display:flex;flex-wrap:wrap;gap:8px}.blp .chip{display:inline-flex;align-items:center;min-height:32px;border-radius:8px;border:1px solid var(--ln);padding:0 4px 0 12px}
.blp .chip.on{background:var(--ac20)}.blp .chip button:last-child{width:32px;height:32px;display:grid;place-items:center;color:var(--soft)}
.blp .sect{display:flex;gap:12px;margin:14px 16px 0}
.blp .sect button{flex:1;height:48px;border-radius:14px;background:var(--card);font-size:calc(17px*var(--ts))}
.blp .sect .on{background:var(--ac32);border:1.5px solid var(--ac)}
.blp .enr{display:flex;align-items:center;gap:10px;margin:12px 16px 0;padding:12px;border-radius:14px;background:var(--card);border:1px solid var(--ac60)}
.blp .enr div{flex:1}.blp .enr b{display:block}.blp .enr small{display:block;font-size:calc(12px*var(--ts));color:var(--soft)}
.blp .head{display:flex;align-items:center;margin:18px 16px 10px}
.blp .head h1{flex:1;min-width:0;margin:0;font-size:calc(22px*var(--ts));font-weight:700;letter-spacing:.2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .head small{font-size:calc(12.5px*var(--ts));color:var(--soft)}
.blp .row{position:relative;width:calc(100% - 24px);max-width:357px;margin:0 auto 10px;padding-top:19px}
.blp .card{display:flex;align-items:center;background:var(--card);border:1px solid var(--tl);border-radius:16px;padding:18px 4px 12px 12px}
.blp .main{flex:1;min-width:0}
.blp .route{font-size:calc(17px*var(--ts));font-weight:700;line-height:1.25;margin-bottom:6px;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
.blp .second{display:flex;align-items:center}
.blp .ring{flex:none;border:2px solid var(--ac);border-radius:50%;padding:1.5px;margin-right:10px;display:block}
.blp .av{position:relative;display:grid;place-items:center;border-radius:50%;overflow:hidden;background:var(--alt);letter-spacing:.2px}
.blp .av img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.blp .av img.bad{display:none}
.blp .mt{flex:1;min-width:0;border-top:1px solid var(--ln);padding-top:9px;font-size:calc(13.5px*var(--ts));line-height:1.25}
.blp .fit{height:calc(16.9px*var(--ts));overflow:hidden}.blp .fit>span{display:flex;width:max-content;align-items:center;white-space:nowrap;transform-origin:0 50%}
.blp .mt u{width:1px;height:15px;background:var(--ln);margin:0 6px;flex:none}
.blp .ki{width:24px;height:14px;object-fit:contain}.blp .ty{margin-left:5px;max-width:110px;overflow:hidden;text-overflow:ellipsis}.blp .dt{margin-left:5px}
.blp .price{border-left:1px solid var(--ln);margin-left:8px;padding:10px 0 10px 8px;text-align:center;flex:none}
.blp .pf{max-width:92px;margin:0 auto;width:fit-content;overflow:hidden;height:calc(24.2px*var(--ts))}.blp .pf b{display:inline-block;font-size:calc(22px*var(--ts));line-height:1.1;letter-spacing:.2px;color:var(--ac);white-space:nowrap;transform-origin:0 50%}
.blp .price small{display:block;margin-top:3px;font-size:calc(13px*var(--ts));color:var(--soft)}
.blp .btns{position:absolute;top:0;right:34px;display:flex;align-items:center}
.blp .rb{width:38px;height:38px;border-radius:50%;background:var(--card);border:1px solid var(--tl)!important;color:var(--soft)!important;display:grid;place-items:center;margin-left:4px!important}
.blp .rb.on{color:var(--ac)!important}.blp .rb.sh{color:var(--tx)!important;margin-left:6px!important}
.blp .mk{width:26px;height:26px;margin-left:4px}.blp .mk:first-child{margin-left:0}
.blp .gap{height:20px}.blp .gap.half{height:10px}
.blp .adw{width:calc(100% - 24px);max-width:357px;margin:0 auto;padding-bottom:14px}
.blp .ads{display:flex;height:calc(90px*clamp(1,var(--ts),1.5) + 8px);overflow-x:auto;overflow-y:hidden;scroll-snap-type:x mandatory;touch-action:pan-x pan-y;scrollbar-width:none}
.blp .ads::-webkit-scrollbar{display:none}
.blp .pa{flex:0 0 100%;min-width:0;padding:4px 2px;scroll-snap-align:start;scroll-snap-stop:always}
.blp .pc{display:flex;gap:10px;height:100%;padding:6px;border-radius:14px;background:linear-gradient(var(--ac22),var(--ac22)),var(--card);border:1.4px solid var(--ac75);box-shadow:0 0 11px .5px var(--ac22)}
.blp .pp{flex:9 1 0;min-width:0;position:relative;border-radius:10px;overflow:hidden;background:center/cover no-repeat}
.blp .pp img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.blp .pp img.bad{display:none}
.blp .pi{flex:11 1 0;min-width:0;display:flex;flex-direction:column;align-items:flex-start}
.blp .pr{padding:1px 6px;border-radius:6px;background:var(--ac22);color:var(--ac);font-size:calc(9px*var(--ts));font-weight:700;letter-spacing:.3px;margin-bottom:2px}
.blp .pn{display:flex;align-items:center;gap:5px;width:100%}.blp .pn b{flex:1;min-width:0;font-size:calc(13px*var(--ts));white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .pt{width:100%;margin-top:1px;font-size:calc(10px*var(--ts));line-height:1.25;color:var(--soft);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .pw{display:flex;align-items:center;width:100%;margin-top:auto}
.blp .pw>span{flex:2 1 0;min-width:0;margin:0 6px 0 2px;font-size:calc(10px*var(--ts));color:var(--soft);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .po{flex:3 1 0;min-width:0;display:flex;justify-content:flex-end}
.blp .po em{flex:none;display:flex;align-items:center;font-style:normal;font-size:calc(10.5px*var(--ts));line-height:1.15;letter-spacing:0;color:#fff;background:var(--af);border-radius:8px;padding:1px 8px;min-height:16px;white-space:nowrap;transform-origin:100% 50%}
.blp .dots{display:flex;justify-content:center;gap:6px;margin-top:6px}
.blp .dots i{width:6px;height:6px;border-radius:3px;background:var(--ln);transition:width .2s,background .2s}.blp .dots .on{width:16px;background:var(--ac)}
.blp .minr{display:flex;gap:8px;padding:0 12px 10px}
.blp .addt{flex:1;min-width:0;height:46px;margin:1px 0!important;padding:0 24px 0 16px!important;border:1px solid var(--ac)!important;border-radius:12px;color:var(--ac)!important;display:flex;align-items:center;justify-content:center;gap:8px;font-size:calc(16px*var(--ts))!important;letter-spacing:0!important}
.blp .addt span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .minr .lnk{flex:0 1 auto;max-width:calc(50% - 4px)}.blp .minr .lnk span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .minr.two .addt{flex:none;width:calc(50% - 4px)}
.blp .car{margin:0 12px 12px;border:1px solid var(--tl);border-radius:16px;background:var(--card);overflow:hidden}
.blp .ci{padding:12px 6px 8px 12px}
.blp .ct{display:flex;align-items:center}.blp .ct .ring{padding:2px;margin-right:12px}
.blp .cn{flex:1;min-width:0;display:flex;align-items:center;--fx:8px}.blp .cn.v{--fx:32px}
.blp .cn>b{max-width:calc((100% - var(--fx))*.6);font-size:calc(18px*var(--ts));white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.blp .cn .ver{position:static;flex:none;margin-left:6px}
.blp .fb{max-width:calc((100% - var(--fx))*.4);margin-left:8px;overflow:hidden}
.blp .fb span{display:flex;align-items:center;gap:5px;width:max-content;padding:3px 8px;border-radius:20px;border:1px solid var(--on60);background:var(--on14);color:var(--on);font-size:calc(12.5px*var(--ts));white-space:nowrap;transform-origin:0 50%}
.blp .fb i{width:7px;height:7px;border-radius:50%;background:var(--on)}
.blp .ch{width:48px;height:48px;flex:none;display:grid;place-items:center;color:var(--iv)!important}.blp .ch.on{color:var(--ac)!important}
.blp .cl{height:1px;margin:10px 0;background:var(--ln)}
.blp .cr{display:flex;align-items:center}.blp .cr>div{flex:1;min-width:0}
.blp .cr .route{font-size:calc(18px*var(--ts));line-height:1.2;margin-bottom:8px}
.blp .cm{display:flex;align-items:center;font-size:calc(14px*var(--ts));line-height:1.2}
.blp .cm img{width:28px;height:18px;object-fit:contain;flex:none}.blp .cm u{width:1px;height:18px;margin:0 10px;background:var(--ln);flex:none}
.blp .cm span{margin-left:6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:calc((100% - 61px - 16px*var(--ts))/2)}
.blp .cbs{display:flex;gap:10px;padding:4px 12px 14px}
.blp .cb span{overflow-wrap:anywhere;line-height:1.15}
.blp .cb{flex:1 1 0;min-width:0;min-height:44px;padding:0 24px 0 16px!important;border-radius:12px;display:flex;align-items:center;justify-content:center;gap:8px;font-size:calc(15.5px*var(--ts))!important;letter-spacing:0!important}
.blp .callb{background:var(--af);color:#fff!important}.blp .msgb{background:var(--alt);border:1px solid var(--ln)!important}
.blp .own{background:none;font-size:calc(15px*var(--ts))!important}
.blp .pull{position:absolute;z-index:3;left:50%;top:0;width:41px;height:41px;margin-left:-20.5px;border-radius:50%;background:var(--pull);box-shadow:0 1px 4px rgba(0,0,0,.4);display:grid;place-items:center;transform:translateY(-60px);visibility:hidden;pointer-events:none}
.blp .pull i{width:17px;height:17px;border-radius:50%;border:2.5px solid var(--ac);border-right-color:transparent;transform:rotate(var(--turn,0deg))}
.blp .pull.go{transition:transform .2s}.blp .pull.go i{animation:blpspin .9s linear infinite}
.blp .wait{padding:32px;display:grid;place-items:center}.blp .wait i{width:36px;height:36px;border-radius:50%;border:4px solid transparent;border-top-color:var(--ac);border-right-color:var(--ac);animation:blpspin 1s linear infinite}
@keyframes blpspin{to{transform:rotate(360deg)}}
.blp .msg{padding:24px;text-align:center}.blp .msg h2{font-size:calc(16px*var(--ts));font-weight:400;margin:12px 0 6px;letter-spacing:.15px}
.blp .msg p{margin:10px 0 0}.blp .out{border:1px solid var(--ln)!important;border-radius:20px;padding:10px 24px!important;margin-top:12px!important;color:var(--ac)!important}
''';
