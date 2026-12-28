import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../models/message_model.dart';
import '../../../../repositories/profile_repository.dart';
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../providers/chat_providers.dart';
import '../widgets/chat_scroll.dart';
import '../widgets/location_message.dart';
import '../widgets/message_actions.dart' show ChatDateChip;
import '../widgets/voice/voice_audio.dart';
import 'browser_thread_html.dart';
import 'browser_thread_part.dart';

/// The messages of a chat with the phone browser's own scrolling (owner,
/// 28.12.2026 — the admins' trial, the same switch as Yüklər). The header, the
/// writing field and the messages' menu stay the classic screens'.
class BrowserThreadPage extends ConsumerStatefulWidget {
  final AppStrings strings;
  final List<ThreadRow> rows;
  final bool group;

  /// The messages are on their way: the box stands ready with the wait sign.
  final bool loading;

  /// Older messages may be in the archive; [onOlder] asks for them.
  final bool hasOlder;
  final VoidCallback onOlder;

  /// Other people's message ids, oldest first (the count on ⌄).
  final List<String> incoming;
  final ValueChanged<String>? onTopic;
  final ValueChanged<ThreadMessage> onHold;
  const BrowserThreadPage({
    super.key,
    required this.strings,
    required this.rows,
    this.group = false,
    this.loading = false,
    required this.hasOlder,
    required this.onOlder,
    required this.incoming,
    this.onTopic,
    required this.onHold,
  });

  /// So many rows are written at first; more as the top comes near.
  static const firstRows = 40, moreRows = 60;

  @override
  ConsumerState<BrowserThreadPage> createState() => _BrowserThreadPageState();
}

/// A voice message that has been played here.
class _Voice {
  final VoiceAudio player = VoiceAudio();
  final _subs = <StreamSubscription<dynamic>>[];
  bool playing = false, failed = false;
  Duration pos = Duration.zero;
  Duration? dur;

  _Voice(VoidCallback changed) {
    void on<T>(Stream<T> s, void Function(T) f) => _subs.add(s.listen((v) {
          f(v);
          changed();
        }));
    on(player.playing, (p) => playing = p);
    on(player.position, (p) => pos = p);
    on(player.duration, (d) => dur = d > Duration.zero ? d : dur);
    on(player.completed, (_) => pos = Duration.zero);
    on(player.failed, (_) => failed = true);
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
  }
}

class _BrowserThreadPageState extends ConsumerState<BrowserThreadPage> {
  static final _css = browserPageCss(asset: browserAssetUrl) + threadPageCss;

  int _shown = BrowserThreadPage.firstRows;
  bool _away = false;
  final _seen = <String>{};
  final _voices = <String, _Voice>{};

  @override
  void initState() {
    super.initState();
    _seen.addAll(widget.incoming);
  }

  @override
  void didUpdateWidget(BrowserThreadPage old) {
    super.didUpdateWidget(old);
    if (!_away) _seen.addAll(widget.incoming);
  }

  @override
  void dispose() {
    for (final v in _voices.values) {
      v.dispose();
    }
    super.dispose();
  }

  ThreadMessage? _message(String id) {
    for (final r in widget.rows) {
      if (r is ThreadMessage && r.message.id == id) return r;
    }
    return null;
  }

  String? _url(MessageModel m) => m.hasAttachment ? ref.read(attachmentUrlProvider(m.attachmentPath!)).valueOrNull : null;

  void _tap(String action, String value) {
    switch (action) {
      case 'topic':
        widget.onTopic?.call(value);
      case 'user':
        context.pushOnce('/user/$value');
      case 'link':
        final link = Uri.parse(value), inApp = appPathOf(link);
        inApp != null ? GoRouter.of(context).go(inApp) : launchUrl(link, mode: LaunchMode.externalApplication);
      case 'place':
        final loc = ChatLocation.parse(_message(value)?.message.message);
        if (loc != null) showNavigationPicker(context, widget.strings, loc);
      case 'file':
        final m = _message(value)?.message, url = m == null ? null : _url(m);
        if (url != null) launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      case 'voice':
        _voice(value);
    }
  }

  /// Only one voice message plays at a time. Everything up to play() happens
  /// inside the tap (iPhone).
  void _voice(String id) {
    final m = _message(id)?.message, url = m == null ? null : _url(m);
    if (url == null) return;
    final v = _voices[id] ??= _Voice(() {
      if (mounted) setState(() {});
    });
    if (v.playing) return v.player.pause();
    for (final o in _voices.values) {
      if (o.playing) o.player.pause();
    }
    v.failed = false;
    v.player.play(url);
  }

  void _more() {
    if (widget.rows.length > _shown) {
      setState(() => _shown += BrowserThreadPage.moreRows);
    } else if (widget.hasOlder) {
      widget.onOlder();
    }
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _mmss(Duration d) => '${d.inMinutes}:${_two(d.inSeconds % 60)}';
  static String _size(int? b) => b == null
      ? ''
      : b < 1024
          ? '$b B'
          : b < 1024 * 1024
              ? '${(b / 1024).toStringAsFixed(0)} KB'
              : '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';

  Duration _total(MessageModel m) => _voices[m.id]?.dur ?? Duration(milliseconds: m.audioDurationMs ?? 0);

  String _attachment(MessageModel m, ThreadLook l) {
    final url = ref.watch(attachmentUrlProvider(m.attachmentPath!));
    String file(bool ready) => threadFileHtml(m.id, m.attachmentName ?? 'file', _size(m.attachmentSize), l, ready: ready);
    switch (m.attachmentType) {
      case 'image':
        return url.when(
          loading: () => threadPhotoHtml(m.id, null, ''),
          error: (_, __) => file(false),
          data: (u) => threadPhotoHtml(m.id, u, file(true)),
        );
      case 'audio':
        return url.when(
          loading: () => threadVoiceWait,
          error: (_, __) => threadTextHtml([(widget.strings.t('chat_voice_message'), null)]),
          data: (_) => threadVoiceHtml(m.id, l,
              playing: _voices[m.id]?.playing ?? false,
              time: _mmss(Duration(milliseconds: m.audioDurationMs ?? 0)),
              failed: _voices[m.id]?.failed ?? false ? widget.strings.t('chat_voice_cant_play') : null),
        );
      default:
        return file(url.valueOrNull != null);
    }
  }

  String _bubble(ThreadMessage r, ThreadLook l) {
    final m = r.message, s = widget.strings, text = m.message ?? '';
    final loc = r.deleted ? null : ChatLocation.parse(text);
    // Our own "📍 <link>" is fully represented by the card.
    final bare = loc != null && text.replaceAll(loc.url, '').replaceAll('📍', '').trim().isEmpty;
    final at = m.createdAt.toLocal();
    return threadBubbleHtml(
      id: m.id,
      mine: r.mine,
      group: widget.group,
      senderId: r.showSender ? m.senderId : null,
      sender: r.showSender ? ref.watch(publicProfileProvider(m.senderId)).valueOrNull?.fullName ?? '…' : '',
      parts: [
        if (r.deleted) threadDeletedHtml(s.t('chat_message_deleted'), l),
        if (!r.deleted && m.hasAttachment) _attachment(m, l),
        if (loc != null)
          threadPlaceHtml(m.id, l,
              title: s.t('chat_location'),
              sub: loc.hasCoords ? '${loc.lat!.toStringAsFixed(5)}, ${loc.lng!.toStringAsFixed(5)}' : s.t('chat_location_open_link'),
              go: s.t('chat_location_navigate')),
        if (!r.deleted && text.isNotEmpty && !bare) threadTextHtml(splitLinks(text)),
      ],
      time: '${_two(at.hour)}:${_two(at.minute)}',
      tick: widget.group || !r.mine || r.deleted ? null : (m.readAt != null ? l.read : l.sent),
      read: m.readAt != null,
    );
  }

  PageBlock _block(int i, ThreadLook l) {
    switch (widget.rows[i]) {
      case ThreadDay(:final day):
        final d = day.toLocal();
        return PageBlock('d-${d.year}-${d.month}-${d.day}', threadDayHtml(ChatDateChip.label(day, widget.strings)));
      case ThreadTopic(:final id, :final label, :final isLoad, :final selected):
        // The same subject may come back: known by the message under it.
        final next = i + 1 < widget.rows.length ? widget.rows[i + 1] : null;
        return PageBlock('t-${next is ThreadMessage ? next.message.id : id}', threadTopicHtml(id, label, l, isLoad: isLoad, selected: selected));
      case final ThreadMessage r:
        return PageBlock('m-${r.message.id}', _bubble(r, l));
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = ThreadLook(
      blocked: Icons.block.codePoint,
      sent: Icons.done.codePoint,
      read: Icons.done_all.codePoint,
      play: Icons.play_circle_fill.codePoint,
      pause: Icons.pause_circle_filled.codePoint,
      file: Icons.insert_drive_file_outlined.codePoint,
      place: Icons.location_on.codePoint,
      go: Icons.navigation.codePoint,
      load: Icons.local_shipping_outlined.codePoint,
      chat: Icons.chat_bubble_outline.codePoint,
      down: Icons.keyboard_arrow_down_rounded.codePoint,
    );
    final width = MediaQuery.sizeOf(context).width;
    final from = widget.rows.length > _shown ? widget.rows.length - _shown : 0;
    return BrowserPageView(
      key: const ValueKey('browser-thread'),
      cls: 'thr',
      css: _css,
      vars: {
        ...browserColorVars(context),
        '--mw': '${width * 0.75}px',
        '--gw': '${width * 0.78}px',
        '--cm': cssColor(ChatColors.mine),
        '--ct': cssColor(ChatColors.theirs),
        '--ctx': cssColor(ChatColors.text),
        '--ctx25': cssColor(ChatColors.text, 0.25),
        '--ctx80': cssColor(ChatColors.text, 0.8),
        '--tx25': cssColor(AppColors.text, 0.25),
        '--hero25': cssColor(AppColors.hero, 0.25),
        '--cme': cssColor(ChatColors.meta),
        '--crt': cssColor(ChatColors.readTick),
        '--cdc': cssColor(ChatColors.dateChip),
        '--rs': cssColor(AppColors.routeSoft),
        '--rt': cssColor(AppColors.route),
      },
      day: AppColors.isDay,
      guardHeight: 0,
      onTap: _tap,
      onNearEnd: _more,
      onHold: (id) {
        final r = _message(id);
        if (r != null) widget.onHold(r);
      },
      onScrolling: (_) {},
      floating: threadJumpHtml(look, widget.strings.t('chat_jump_latest'), _away ? unseenAfter(widget.incoming, _seen) : 0),
      floatPast: ChatJumpToLatest.showAfter,
      onPast: (away) {
        if (!away) _seen.addAll(widget.incoming);
        setState(() => _away = away);
      },
      live: {
        for (final MapEntry(key: id, value: v) in _voices.entries)
          if (_message(id)?.message case final m?)
            id: (
              text: _mmss(v.playing || v.pos > Duration.zero ? v.pos : _total(m)),
              fill: _total(m) > Duration.zero ? (v.pos.inMilliseconds / _total(m).inMilliseconds).clamp(0.0, 1.0) : 0.0,
            ),
      },
      blocks: [
        if (widget.loading) const PageBlock('wait', '<div class="mwt"><i class="mspin"></i></div>'),
        if (from > 0 || widget.hasOlder) const PageBlock('older', '<div class="wait" data-more="1"><i></i></div>'),
        for (var i = from; i < widget.rows.length; i++) _block(i, look),
      ],
    );
  }
}
