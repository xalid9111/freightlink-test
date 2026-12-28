// What a load's page and a TIR Bazarı ad's page share as HTML for the phone's
// own scrolling (the look on top of browserPageCss). Pure text building, every
// value escaped.
import 'browser_loads_html.dart';

/// One picture: the light copy first, then (an ad only) the original over it.
class GalleryPhoto {
  final String url;
  final String? light;
  final bool original;
  const GalleryPhoto(this.url, {this.light, this.original = false});
}

/// The page's own pictures, moved by the finger. Only the first is asked for
/// at once (BrowserPageView asks for the others when they are near).
/// [over] = what lies on them (count, arrows, full screen).
String galleryHtml(List<GalleryPhoto> photos, {required int icon, required String over, String cls = ''}) {
  final slides = StringBuffer();
  for (final (i, p) in photos.indexed) {
    final original = safeImageUrl(p.url);
    final light = safeImageUrl(p.light);
    // The first light copy (the list's own, mostly at hand already) is drawn
    // together with the words, not a moment after them.
    String img(String url, String later, String? again) =>
        '<img ${i == 0 ? 'src' : later}="${esc(url)}"${again == null ? '' : ' data-o="${esc(again)}"'} decoding="${i == 0 && later == 'data-p' ? 'sync' : 'async'}" alt="">';
    slides.write('<div class="sl tap" ${tapAttr('photo', '$i')}>');
    if (original != null) {
      if (!p.original) {
        slides.write(img(light ?? original, 'data-p', light == null || light == original ? null : original));
      } else {
        if (light != null && light != original) slides.write(img(light, 'data-p', null));
        slides.write(img(original, 'data-f', null));
      }
    }
    slides.write('${iconHtml(icon, 36, color: 'var(--soft)')}</div>');
  }
  return '<div class="gal${cls.isEmpty ? '' : ' $cls'}"><div class="ads">${slides.isEmpty ? '<div class="sl">${iconHtml(icon, 36, color: 'var(--soft)')}</div>' : slides}</div>$over</div>';
}

/// Label and value rows (_InfoRow).
String infoRowsHtml(List<(String, String)> rows) =>
    [for (final (label, value) in rows) '<div class="ir"><span>${esc(label)}</span><p>${esc(value)}</p></div>'].join();

/// A button with a sign: [kind] 'fbt' filled, 'ob' outlined, 'tb' text.
String signButtonHtml(String kind, String action, int icon, String label, {double size = 18, String value = '', bool on = true, String color = '', String iconColor = ''}) =>
    '<button type="button" class="$kind tap"${on ? ' ${tapAttr(action, value)}' : ' disabled'}${color.isEmpty ? '' : ' style="color:$color!important"'}>'
    '${iconHtml(icon, size, color: iconColor)}<span>${esc(label)}</span></button>';

/// The page's own look: [asset] gives the address of the ✓ sign's font.
String browserDetailCss({required String Function(String asset) asset}) => '''
@font-face{font-family:FLCheck;src:url(${asset('assets/fonts/signs/TirLinkCheck-Regular.ttf')});unicode-range:U+2713}
.dtl.blp{font-family:FLCheck,FLFlags,FLSans,FLSigns,Arial,sans-serif}
.dtl .dayroad,.dtl .road,.dtl .sky{display:none!important}
.dtl .in{padding:var(--ptop) 0 var(--pb)}
.dtl p,.dtl h1,.dtl h2,.dtl h3{margin:0;font-weight:400}.dtl .in>*{margin-left:16px;margin-right:16px}
.dtl h2{font-size:calc(20px*var(--ts));font-weight:700}.dtl h3{font-size:calc(18px*var(--ts));font-weight:700;margin-bottom:6px}
.dtl .gal{position:relative;overflow:hidden;border-radius:16px;aspect-ratio:4/3;background:var(--alt)}
.dtl .gal .ads{height:100%}.dtl .sl{position:relative;flex:none;width:100%;height:100%;scroll-snap-align:start;scroll-snap-stop:always;display:grid;place-items:center;overflow:hidden}
.dtl .sl:active{filter:none!important}
.dtl .sl img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.dtl .sl img.bad,.dtl .sl img:not([src]){display:none}
.dtl .gal button{position:absolute;display:grid;place-items:center;border-radius:50%;color:#fff}
.dtl .fbt,.dtl .ob,.dtl .tb{display:inline-flex;align-items:center;justify-content:center;gap:8px;min-height:48px;font-size:calc(15px*var(--ts));line-height:1.15;letter-spacing:0;text-align:center;border-radius:12px}
.dtl .fbt,.dtl .ob{padding:0 calc(24px*clamp(1,var(--ts),1.5)) 0 calc(16px*clamp(1,var(--ts),1.5))}
.dtl .fbt{background:var(--af);color:#fff}.dtl .ob{border:1px solid var(--ln)}
.dtl .tb{padding:0 16px 0 12px;color:var(--ac);font-size:calc(14px*var(--ts));line-height:1.43;letter-spacing:.1px}
.dtl button:disabled{opacity:.38}
.dtl .cd{position:relative;border-radius:18px;background:var(--card);padding:14px;margin-top:16px}
.dtl .cd::after{content:"";position:absolute;inset:0;border:1px solid var(--ln);border-radius:inherit;pointer-events:none}
.dtl .ir{display:flex;align-items:flex-start;padding:5px 0;line-height:1.3}
.dtl .ir span{flex:none;width:clamp(140px,calc(140px*var(--ts)),190px);padding-right:10px;font-size:calc(15px*var(--ts));color:var(--soft);overflow-wrap:break-word}
.dtl .ir p{flex:1;min-width:0;font-size:calc(17px*var(--ts));overflow-wrap:anywhere}
''';
