import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

void cacheStartupAnimations(String json) {
  try {
    web.window.localStorage.setItem('fl_startup_animations_v1', json);
  } catch (_) {}
}

/// What web/index.html did with the animation at this device's last start.
String? lastStartupVideoStatus() {
  try {
    return web.window.localStorage.getItem('fl_startup_video_status');
  } catch (_) {
    return null;
  }
}

Widget startupVideoPreview(String source) => _StartupVideoPreview(source);

class _StartupVideoPreview extends StatefulWidget {
  const _StartupVideoPreview(this.source);

  final String source;

  @override
  State<_StartupVideoPreview> createState() => _StartupVideoPreviewState();
}

class _StartupVideoPreviewState extends State<_StartupVideoPreview> {
  web.HTMLVideoElement? _video;

  @override
  void dispose() {
    _video
      ?..pause()
      ..removeAttribute('src')
      ..load();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 320,
        height: 260,
        child: HtmlElementView.fromTagName(
          tagName: 'video',
          onElementCreated: (element) {
            if (!mounted) return;
            final video = element as web.HTMLVideoElement;
            _video = video;
            video
              ..muted = true
              ..defaultMuted = true
              ..controls = true
              ..playsInline = true
              ..preload = 'metadata'
              ..src = widget.source;
            video.style.objectFit = 'contain';
          },
        ),
      );
}
