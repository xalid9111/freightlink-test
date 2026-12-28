// The inside of a chat (a person's or a group's) as HTML for the phone's own
// scrolling (owner, 28.12.2026). Pure text building; the shared parts
// (escaping, icons) come from the Yüklər page.
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// The signs used in the bubbles.
class ThreadLook {
  final int blocked, sent, read, play, pause, file, place, go, load, chat, down;
  const ThreadLook({
    required this.blocked,
    required this.sent,
    required this.read,
    required this.play,
    required this.pause,
    required this.file,
    required this.place,
    required this.go,
    required this.load,
    required this.chat,
    required this.down,
  });
}

/// "Bu gün" / "Dünən" / "12.10.2026" (ChatDateChip).
String threadDayHtml(String label) => '<div class="mday"><span>${esc(label)}</span></div>';

/// Where the subject changes (_TopicMarker).
String threadTopicHtml(String id, String label, ThreadLook l, {required bool isLoad, required bool selected}) =>
    '<div class="mtop"><span class="tap${selected ? ' on' : ''}" role="button" ${tapAttr('topic', id)}>'
    '${iconHtml(isLoad ? l.load : l.chat, 14, color: 'var(--ac)')}<b>${esc(label)}</b></span></div>';

/// A message's words, its links underlined (LinkifiedText).
String threadTextHtml(List<(String, Uri?)> parts) => '<div class="mtx">${[
      for (final (text, link) in parts) link == null ? esc(text) : '<u role="link" ${tapAttr('link', '$link')}>${esc(text)}</u>',
    ].join()}</div>';

String threadDeletedHtml(String label, ThreadLook l) => '<div class="mdel">${iconHtml(l.blocked, 15)}<span>${esc(label)}</span></div>';

String threadFileHtml(String id, String name, String size, ThreadLook l, {required bool ready}) =>
    '<div class="mfil"${ready ? ' role="button" ${tapAttr('file', id)}' : ''}>${iconHtml(l.file, 28)}'
    '<div><p>${esc(name)}</p><small>${esc(size)}</small></div></div>';

/// A photo; [file] stands in its place when it cannot be shown. [url] null =
/// its address is on the way.
String threadPhotoHtml(String id, String? url, String file) {
  final src = safeImageUrl(url);
  if (src == null) return '<div class="mpw"><i class="mspin"></i></div>';
  return '<div class="mpic"><img src="${esc(src)}" alt="" decoding="async" ${tapAttr('file', id)}>$file</div>';
}

/// A voice message; the time and the line are moved in place ([threadLive]),
/// so its button never changes under the finger.
String threadVoiceHtml(String id, ThreadLook l, {required bool playing, required String time, String? failed}) =>
    '<div class="mvo"><button ${tapAttr('voice', id)}>${iconHtml(playing ? l.pause : l.play, 36)}</button><div><s><i data-fill="${esc(id)}"></i></s>'
    '${failed != null ? '<small class="mbad" ${tapAttr('file', id)}>${esc(failed)}</small>' : '<small data-text="${esc(id)}">${esc(time)}</small>'}</div></div>';

const threadVoiceWait = '<div class="mvw"><i></i></div>';

String threadPlaceHtml(String id, ThreadLook l, {required String title, required String sub, required String go}) =>
    '<div class="mloc" role="button" ${tapAttr('place', id)}><span>${iconHtml(l.place, 24)}</span><div><p>${esc(title)}</p>'
    '<small>${esc(sub)}</small><em>${iconHtml(l.go, 14)}${esc(go)}</em></div></div>';

/// One bubble (_MessageBubble / _GroupBubble). Held down = its menu (data-sw).
String threadBubbleHtml({
  required String id,
  required bool mine,
  required bool group,
  required List<String> parts,
  required String time,
  int? tick,
  bool read = false,
  String? senderId,
  String sender = '',
}) =>
    '<div class="mb${mine ? ' me' : ''}${group ? ' gr' : ''}${senderId == null ? '' : ' nm'}" data-sw="${esc(id)}">'
    '${senderId == null ? '' : '<div class="mnm" ${tapAttr('user', senderId)}>${esc(sender)}</div>'}'
    '${parts.join()}'
    '<div class="mtm">${esc(time)}${tick == null ? '' : iconHtml(tick, 14, color: read ? 'var(--crt)' : 'var(--cme)')}</div></div>';

/// The round ⌄ (ChatJumpToLatest) with the count of what came in meanwhile.
String threadJumpHtml(ThreadLook l, String label, int count) =>
    '<button class="mjmp tap" title="${esc(label)}" aria-label="${esc(label)}" ${tapAttr('to-end')}>${iconHtml(l.down, 30)}</button>'
    '${count > 0 ? '<b>${count > 99 ? '99+' : count}</b>' : ''}';

/// The chat's own look, on top of [browserPageCss]. The box is anchored to its
/// end (column-reverse): the newest message stays in view when the keyboard
/// opens, and older ones coming in on top move nothing.
const threadPageCss = '''
.blp.thr{background:none;color:var(--ctx)}
.thr .dayroad,.thr .road,.thr .sky,.thr .pull,.thr .guard{display:none!important}
.thr .scr{overflow-anchor:none;display:flex;flex-direction:column-reverse}
.thr .in{flex:none;min-height:0;padding:14px}
.thr .in>div{display:flow-root}
.thr .in:has(.mwt){min-height:100%;display:grid;place-items:center}
.thr .mday{display:flex;justify-content:center;padding:8px 0}
.thr .mday span{padding:5px 12px;border-radius:8px;background:var(--cdc);color:var(--cme);font-size:calc(12.5px*var(--ts));line-height:round(1.43em,1px)}
.thr .mtop{display:flex;justify-content:center;padding:10px 0}
.thr .mtop span{display:flex;align-items:center;max-width:100%;padding:6px 12px;border-radius:20px;border:1px solid var(--ln);background:var(--alt);color:var(--soft);font-size:calc(12px*var(--ts));line-height:round(1.43em,1px)}
.thr .mtop .on{border-color:var(--ac)}.thr .mtop b{margin-left:6px;font-weight:400;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.thr .mb{display:flex;flex-direction:column;align-items:flex-end;width:fit-content;max-width:var(--mw);margin:4px 0;padding:10px 14px;border-radius:14px 14px 14px 4px;background:var(--ct);--fg:var(--tx);--fg25:var(--tx25);--fgs:var(--soft);--pg:var(--hero25)}
.thr .mb.me{margin-left:auto;border-radius:14px 14px 4px 14px;background:var(--cm);--fg:var(--ctx);--fg25:var(--ctx25);--fgs:var(--ctx80);--pg:rgba(0,0,0,.25)}
.thr .mb.gr{margin-top:3px;margin-bottom:3px;padding:9px 14px;max-width:var(--gw)}.thr .mb.gr:not(.me){align-items:flex-start}.thr .mb.nm{margin-top:8px}
.thr .mnm{margin-bottom:3px;color:var(--ac);font-size:calc(12.5px*var(--ts));line-height:round(1.43em,1px)}
.thr .mtx{max-width:100%;font-size:calc(14.5px*var(--ts));line-height:round(1.43em,1px);white-space:pre-wrap;overflow-wrap:anywhere}
.thr .mtx u{text-underline-offset:2px}
.thr .mtm{display:flex;align-items:center;margin-top:2px;color:var(--cme);font-size:calc(11px*var(--ts));line-height:round(1.43em,1px)}.thr .mtm .ic{margin-left:4px}
.thr .mdel{display:flex;align-items:center;gap:6px;color:var(--cme);font-style:italic}
.thr .mpw{width:220px;max-width:100%;height:160px;margin-bottom:4px;display:grid;place-items:center}
.thr .mspin{width:36px;height:36px;border-radius:50%;border:2px solid transparent;border-top-color:var(--ac);border-right-color:var(--ac);animation:blpspin 1s linear infinite}
.thr .mpic{margin-bottom:4px;max-width:100%}.thr .mpic img{display:block;width:220px;max-width:100%;min-height:160px;border-radius:10px}.thr .mpic img.ok{min-height:0}
.thr .mpic .mfil{display:none}.thr .mpic .bad{display:none}.thr .mpic .bad+.mfil{display:flex}
.thr .mfil{display:flex;align-items:center;min-height:44px;max-width:240px;margin-bottom:4px;color:var(--fg)}.thr .mpic .mfil{margin:0}
.thr .mfil div{min-width:0;margin-left:8px}.thr .mfil p{margin:0;line-height:round(1.43em,1px);overflow:hidden;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow-wrap:anywhere}
.thr .mfil small{display:block;opacity:.7;font-size:calc(11px*var(--ts));line-height:round(1.43em,1px)}
.thr .mvo{display:flex;align-items:center;width:220px;max-width:100%;margin-bottom:4px;color:var(--fg)}
.thr .mvo button{flex:none;width:calc(36px*var(--ts) + 16px);height:calc(36px*var(--ts) + 16px);display:grid;place-items:center}.thr .mvo>div{flex:1;min-width:0}
.thr .mvo s{display:block;height:4px;border-radius:4px;overflow:hidden;background:var(--fg25)}.thr .mvo s i{display:block;height:100%;width:0;background:var(--fg)}
.thr .mvo small{display:block;margin-top:4px;opacity:.8;font-size:calc(11px*var(--ts));line-height:round(1.43em,1px);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.thr .mvo .mbad{opacity:1;text-decoration:underline}
.thr .mvw{display:flex;align-items:center;width:200px;height:40px;margin-bottom:4px}.thr .mvw i{flex:1;height:4px;background:var(--ac32)}
.thr .mloc{display:flex;align-items:center;width:230px;max-width:100%;padding:10px;margin-bottom:4px;border-radius:10px;background:var(--pg);color:var(--fg)}
.thr .mloc span{flex:none;width:40px;height:40px;margin-right:10px;border-radius:50%;display:grid;place-items:center;background:var(--rs);color:var(--rt)}
.thr .mloc div{min-width:0}.thr .mloc p{margin:0;line-height:round(1.43em,1px)}.thr .mloc small{display:block;color:var(--fgs);font-size:calc(11.5px*var(--ts));line-height:round(1.43em,1px)}
.thr .mloc em{display:flex;align-items:center;gap:4px;margin-top:4px;font-style:normal;font-size:calc(12.5px*var(--ts));line-height:round(1.43em,1px)}
.thr .mb [data-a]{cursor:pointer}
.thr .float{position:absolute;right:12px;bottom:12px;opacity:0;transform:scale(.8);transition:opacity .18s,transform .18s;pointer-events:none}
.thr .float.on{opacity:1;transform:none;pointer-events:auto}
.thr .mjmp{display:grid;place-items:center;width:44px;height:44px;border-radius:50%;background:var(--ct);box-shadow:0 1px 4px rgba(0,0,0,.3),0 2px 6px rgba(0,0,0,.2)}
.thr .float b{position:absolute;top:-6px;right:-4px;min-width:20px;padding:2px 5px;border-radius:10px;background:var(--ac);color:#fff;font-weight:400;font-size:calc(11.5px*var(--ts));line-height:round(1.43em,1px);text-align:center;pointer-events:none}
''';
