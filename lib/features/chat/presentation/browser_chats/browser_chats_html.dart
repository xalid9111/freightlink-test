// The Mesajlar list as HTML for the phone's own scrolling (owner, 28.12.2026).
// Pure text building; the shared parts (escaping, pictures, icons) come from
// the Yüklər page.
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';

/// One row of Mesajlar (a person or a group), worked out by ConversationsScreen.
class ChatRowData {
  /// The row's own key, and what a tap opens.
  final String key, path;

  /// Whom / which group a delete is for ('direct' / 'group').
  final String targetId, kind;
  final String name, line;

  /// Null = a group (its own round sign).
  final String? avatar;
  final bool online, verified, favorite;
  final int unread;
  const ChatRowData({
    required this.key,
    required this.path,
    required this.targetId,
    required this.kind,
    required this.name,
    required this.line,
    this.avatar,
    this.online = false,
    this.verified = false,
    this.favorite = false,
    this.unread = 0,
  });
}

/// One found person under "İnsanlar".
class ChatPersonData {
  final String id, avatar, name;
  final String? role;
  final bool online, opening;
  const ChatPersonData({required this.id, required this.avatar, required this.name, this.role, this.online = false, this.opening = false});
}

/// The signs and words of the rows.
class ChatRowLook {
  final int group, verified, heart, bin, message;
  final String deleteLabel;
  const ChatRowLook({
    required this.group,
    required this.verified,
    required this.heart,
    required this.bin,
    required this.message,
    required this.deleteLabel,
  });
}

String _face(String id, String avatar, bool online) =>
    '<span class="cface" ${tapAttr('user', id)}>$avatar<i class="cdot${online ? ' yes' : ''}"></i></span>';

/// The same row as _ConversationTile / _GroupTile over the red "Sil" of
/// _Deletable (data-sw = pulled to the left).
String chatRowHtml(ChatRowData r, ChatRowLook l) => '<div class="crow" data-sw="${esc(r.key)}">'
    '<div class="cred">${iconHtml(l.bin, 24)}<span>${esc(l.deleteLabel)}</span></div>'
    '<div class="cbox tap" role="button" ${tapAttr('chat', r.key)}>'
    '${r.avatar == null ? '<span class="cgrp">${iconHtml(l.group, 24)}</span>' : _face(r.targetId, r.avatar!, r.online)}'
    '<div class="ctxt"><div class="cnm"><b>${esc(r.name)}</b>'
    '${r.verified ? iconHtml(l.verified, 16, color: 'var(--bl)') : ''}'
    '${r.favorite ? iconHtml(l.heart, 14, color: 'var(--ac)') : ''}</div>'
    '<div class="cln">${esc(r.line)}</div></div>'
    '${r.unread > 0 ? '<span class="cbd">${r.unread > 99 ? '99+' : r.unread}</span>' : ''}</div></div>';

/// A found person (the Card + ListTile of the people search).
String chatPersonHtml(ChatPersonData p, ChatRowLook l) => '<div class="cbox cper${p.role == null ? ' one' : ''} tap" role="button" ${tapAttr('person', p.id)}>'
    '${_face(p.id, p.avatar, p.online)}<div class="ctxt"><div class="cln1">${esc(p.name)}</div>'
    '${p.role == null ? '' : '<div class="cln2">${esc(p.role)}</div>'}</div>'
    '${p.opening ? '<span class="cspin"></span>' : iconHtml(l.message, 24, color: 'var(--ac)')}</div>';

/// Mesajlar's own look, on top of [browserPageCss].
const chatsPageCss = '''
.cht .dayroad,.cht .road,.cht .sky{display:none!important}
.cht .in{padding:14px 14px var(--pb)}
.cht .crow{position:relative;margin-bottom:6px;overflow:hidden;border-radius:18px}
.cht .cred{position:absolute;inset:0;display:flex;align-items:center;justify-content:flex-end;gap:6px;padding:0 22px;border-radius:18px;background:var(--dg);color:#fff;clip-path:inset(0 0 0 calc(100% - var(--sx,0px)));transition:clip-path var(--sm,0s) ease-out}
.cht .cbox{position:relative;display:flex;align-items:center;padding:13px;border:1px solid var(--ln);border-radius:18px;background:var(--card);box-shadow:var(--cg)}
.cht .crow .cbox{transform:translateX(calc(-1*var(--sx,0px)));transition:transform var(--sm,0s) ease-out}
.cht .cface{position:relative;flex:none;margin-right:12px;cursor:pointer}
.cht .av img{pointer-events:none}
.cht .cdot{position:absolute;right:-1px;bottom:-1px;width:14.88px;height:14.88px;border-radius:50%;border:2px solid var(--hero);background:var(--soft)}.cht .cdot.yes{background:var(--on)}
.cht .cgrp{flex:none;width:48px;height:48px;margin-right:12px;border-radius:50%;display:grid;place-items:center;background:var(--rs);color:var(--rt)}.cht .cgrp .ic{font-size:24px!important}
.cht .ctxt{flex:1;min-width:0;padding:2px 0}
.cht .cgrp~.ctxt{padding:0}
.cht .cnm{display:flex;align-items:center;font-size:calc(16px*var(--ts));line-height:round(1.43em,1px);color:var(--tx)}
.cht .cnm b{font-weight:400;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.cht .cnm .ic{margin-left:4px}
.cht .cln{margin-top:3px;font-size:calc(13.5px*var(--ts));line-height:round(1.43em,1px);color:var(--soft);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.cht .cbd{flex:none;min-width:24px;height:24px;padding:0 7px;border-radius:12px;background:var(--af);color:#fff;font-size:calc(12px*var(--ts));line-height:24px;text-align:center}
.cht .csec{padding:14px 4px 8px;font-size:calc(12px*var(--ts));letter-spacing:1.1px;color:var(--soft)}
.cht .cper{min-height:72px;padding:7px 23px 7px 15px}.cht .cper .ctxt{padding:0}.cht .cper.one{min-height:56px}
.cht .cper .cface{margin-right:16px}.cht .cper .cdot{width:11.78px;height:11.78px}
.cht .cln1{font-size:calc(16px*var(--ts));line-height:1.5;letter-spacing:.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.cht .cln2{color:var(--iv)}
.cht .cper>.ic,.cht .cspin{margin-left:16px}
.cht .cspin{flex:none;width:20px;height:20px;border-radius:50%;border:2px solid transparent;border-top-color:var(--ac);border-right-color:var(--ac);animation:blpspin 1s linear infinite}
.cht .cnone{padding:8px;color:var(--soft)}
.cht .cerr{padding:24px;text-align:center}
.cht .cemp{padding-top:80px;text-align:center}.cht .cemp p{margin:12px 0 0}.cht .cemp p+p{margin-top:6px;color:var(--soft)}
.cht .cw{position:absolute;inset:0}.cht .cw .wait{height:100%;padding:0}
''';
