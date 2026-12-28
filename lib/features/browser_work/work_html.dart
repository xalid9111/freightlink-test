import '../cargo/presentation/browser_loads/browser_loads_html.dart';

// The pieces of Maşınlarım and İş Mərkəzi as HTML (owner, 28.12.2026), measured
// as Flutter draws them. Every value a user typed goes through esc().

/// One text: [s] size, [b] the bold face, [c] colour, [n] at most n lines.
String tx(Object? text, {double s = 14, bool b = false, String c = '', int n = 0, String st = '', String tag = 'p', String cls = ''}) {
  final style = '${s == 14 ? '' : 'font-size:calc(${s}px*var(--ts));'}${b ? 'font-weight:700;' : ''}${c.isEmpty ? '' : 'color:$c;'}'
      '${n > 1 ? '-webkit-line-clamp:$n;' : ''}$st';
  final names = [if (n == 1) 'l1', if (n > 1) 'ln', if (cls.isNotEmpty) cls].join(' ');
  return '<$tag${names.isEmpty ? '' : ' class="$names"'}${style.isEmpty ? '' : ' style="$style"'}>${esc(text)}</$tag>';
}

/// An empty room of [h].
String gap(double h) => '<s style="height:${h}px"></s>';

/// FittedBox(scaleDown): shrinks to its place, never cut.
String fitted(String html, {String side = 'left', String cls = ''}) => '<div class="ft low $side $cls" data-fit=""><span>$html</span></div>';

/// The app's buttons. [kind]: 'fb' filled, 'ob' outlined, 'tb' text.
String workButton(String kind, String action, String label, {String value = '', int? icon, double size = 18, bool on = true, String style = '', String cls = ''}) =>
    '<button type="button" class="bt ${kind == 'fb' ? 'fbn' : kind}${icon == null ? '' : ' wi'}${on ? ' tap' : ''} $cls" ${on ? tapAttr(action, value) : 'disabled'}'
    '${style.isEmpty ? '' : ' style="$style"'}>${icon == null ? '' : iconHtml(icon, size)}<span>${esc(label)}</span></button>';

/// The three dots of a menu.
String dotsHtml(int icon, String action, String value) => '<button type="button" class="mdt tap" ${tapAttr(action, value)}>${iconHtml(icon, 24)}</button>';

/// [html] on a card's ground.
String cardBox(String html, {double r = 16, String p = '14px', String style = '', String cls = '', String? action, String value = ''}) =>
    '<div class="cd${action == null ? '' : ' tap'} $cls"${action == null ? '' : ' ${tapAttr(action, value)}'} style="border-radius:${r}px;padding:$p;$style">$html</div>';

String rowOf(Iterable<String> parts, {String cls = '', String style = ''}) => '<div class="rw $cls"${style.isEmpty ? '' : ' style="$style"'}>${parts.join()}</div>';
String grow(String html, {String cls = '', String style = ''}) => '<div class="x $cls"${style.isEmpty ? '' : ' style="$style"'}>$html</div>';

/// A rounded square with a sign.
String signSquare(int icon, double side, double radius, double size, String ground) =>
    '<span class="sq" style="width:${side}px;height:${side}px;border-radius:${radius}px;background:$ground;color:var(--ac)">${iconHtml(icon, size)}</span>';

/// The look of these pages, over browserPageCss + browserListsCss.
const workCss = '''
.wk p,.wk h2{margin:0;line-height:var(--lh);overflow-wrap:break-word}.wk s{display:block;text-decoration:none;flex:none}
.wk .in{padding:var(--ptop) var(--side) var(--pb)}
.wk .l1{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.wk .ln{display:-webkit-box;-webkit-box-orient:vertical;overflow:hidden}
.wk .rw{display:flex;align-items:center}.wk .rw.top{align-items:flex-start}.wk .x{flex:1 1 0;min-width:0}
.wk .cd{background:var(--card);border:1px solid var(--ln)}
.wk .sq{flex:none;display:grid;place-items:center}
.wk .ft{overflow:visible;min-width:0}.wk .ft>span{display:block;width:max-content;transform-origin:0 0;line-height:var(--lh)}.wk .ft>span>span:not([class]){display:block;line-height:var(--lh)}.wk .st span,.wk .wtp span{line-height:var(--lh)}
.wk .ft.right{display:flex;align-items:flex-start;justify-content:flex-end}.wk .ft.right>span{flex:none;transform-origin:100% 0}
.wk .wp{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.wk .bt{--k:clamp(0,var(--ts) - 1,1);--d:calc(4px*max(0,var(--dn)));display:inline-flex;align-items:center;justify-content:center;gap:8px;max-width:100%;border-radius:12px;font-size:calc(15px*var(--ts))!important;line-height:var(--lh)!important;letter-spacing:0!important;text-align:left}
.wk .bt span{min-width:0;overflow-wrap:break-word}
.wk .fbn,.wk .ob{min-height:calc(48px + 4px*var(--dn));padding:0 calc(24px - 12px*var(--k) + var(--d))!important}
.wk .fbn.wi,.wk .ob.wi{padding:0 calc(24px - 12px*var(--k) + var(--d)) 0 calc(16px - 8px*var(--k) + var(--d))!important}
.wk .fbn{background:var(--af);color:#fff!important}.wk .ob{box-shadow:inset 0 0 0 1px var(--ln)}
.wk .tb{color:var(--ac)!important;min-height:calc(48px + 4px*var(--dn));font-size:calc(14px*var(--ts))!important;letter-spacing:.1px!important;padding:0 calc(12px - 4px*var(--k) + var(--d))!important}
.wk .tb.wi{padding:0 calc(16px - 12px*var(--k) + var(--d)) 0 calc(12px - 8px*var(--k) + var(--d))!important}
.wk .bt:disabled{color:var(--tx38)!important}.wk .fbn:disabled{background:var(--tx12)}.wk .full{width:100%}
.wk .mdt{flex:none;width:max(48px,calc(24px*var(--ts) + 16px));height:max(48px,calc(24px*var(--ts) + 16px));display:grid;place-items:center;color:var(--tx)!important}
.wk .hr{height:1px;background:var(--ln)}
.wk .pl{display:inline-flex;align-items:center;gap:7px;padding:9px 12px;border-radius:22px;background:var(--card);border:1px solid var(--ln);line-height:var(--lh)}
.wk i.dt0{flex:none;border-radius:50%;display:block}
.wk .m4{margin-top:4px}.wk .m6{margin-top:6px}.wk .m8{margin-top:8px}.wk .m10{margin-top:10px}.wk .m12{margin-top:12px}.wk .m14{margin-top:14px}.wk .m16{margin-top:16px}.wk .m18{margin-top:18px}.wk .m20{margin-top:20px}.wk .m22{margin-top:22px}
.wk .sg{display:flex;gap:4px;padding:3px;border-radius:19px;background:var(--card);border:1px solid var(--ln)}
.wk .sg button{flex:1 1 0;min-width:0;height:44px;border-radius:16px;display:flex;align-items:center;justify-content:center;gap:8px;font-size:calc(15px*var(--ts))}
.wk .sg .on{background:var(--af);color:#fff}
.wk .glow{border-color:var(--bl53)!important;box-shadow:0 0 26px var(--bl40);background:var(--card)}
.wk .t3{display:flex;align-items:flex-start;gap:8px}.wk .t3>div{flex:1 1 0;min-width:0;padding:8px;border-radius:12px}.wk .t3>.glow{padding:8px;border:1px solid}
.wk .st{display:inline-flex;align-items:center;gap:5px;padding:4px 9px;border-radius:20px;border:1px solid;line-height:var(--lh)}
.wk .wtp{display:inline-flex;max-width:100%;align-items:center;gap:5px;padding:4px 9px;border-radius:20px;background:var(--ubg);color:var(--ufg);line-height:var(--lh)}
.wk .nm{flex:0 0 calc((100% - 6px)*.6);min-width:0;margin-right:6px}.wk .nm+.ft{max-width:calc((100% - 6px)*.4)}
.wk .half{flex:0 0 50%;min-width:0}.wk .half+*{max-width:50%}
.wk .flt{display:inline-flex;flex:none;align-items:center;padding:8px 12px!important;border-radius:16px;border:1px solid var(--ln)!important}
.wk .plt{display:block;width:fit-content;max-width:100%;padding:3px 8px;border-radius:8px;background:var(--bg);border:1px solid var(--ln);line-height:var(--lh);letter-spacing:.5px;vertical-align:top}
.wk .mid2{position:absolute;inset:0;display:grid;place-items:center;padding:24px;text-align:center}
''';
