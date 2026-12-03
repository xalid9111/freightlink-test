import 'dart:async';

import 'package:flutter/widgets.dart';

// Faster site, stage 1 (owner, 16.11.2026): the admins' own pictures — the
// load-type templates (2.5 MB PNG each) and the page banners (2.7 MB PNG) —
// are asked for at the size they are shown, as WebP, through Supabase's
// image service (/storage/v1/render/image/...): ~45 KB per template card,
// ~120–185 KB per banner. The stored files and every saved address stay as
// they are; when the service does not answer, the original file is shown.

/// The widths asked for (shared steps, so phones of one size share the
/// server's cache).
// 2400 = the sharpest a banner is ever decoded at (heroDecodeWidth), so a
// banner stays as sharp as before.
const kLightWidths = [480, 640, 960, 1280, 1920, 2400];

/// The step at or above [px] (the largest one for bigger screens).
int lightWidthStep(int px) => kLightWidths.firstWhere((w) => w >= px, orElse: () => kLightWidths.last);

/// The image service sends WebP only when it is asked for it.
const kLightImageHeaders = {'Accept': 'image/webp,image/*'};

const _object = '/storage/v1/object/public/';

/// Whether [url] is one of the pictures handled here: a load-type template
/// (cargo-photos/templates/…) or a page banner (…/hero_….); with [photo]
/// also a TIR Bazarı ad photo (market-photos/<user>/<file>) on a list card
/// (owner, 16.11.2026: the phone shrank the 1600 px photo in the middle of a
/// scroll). Never a GIF (it would stop moving); the stored file is never
/// changed.
bool isLightImage(String url, {bool photo = false}) {
  final i = url.indexOf(_object);
  if (i < 0 || url.contains('?')) return false;
  final path = url.substring(i + _object.length).toLowerCase();
  if (path.endsWith('.gif')) return false;
  if (photo && RegExp(r'^market-photos/[^/]+/[^/]+\.(jpe?g|png|webp)$').hasMatch(path)) return true;
  return path.startsWith('cargo-photos/templates/') || RegExp(r'/hero_[^/]+$').hasMatch(path);
}

/// The light address of [url] for a picture shown [px] pixels wide; any
/// other address comes back unchanged. `resize=contain` keeps the WHOLE
/// picture in its own proportions (owner, 16.11.2026: with only a width the
/// service kept the original height and cut a narrow strip out of it).
String lightImageUrl(String url, int px, {bool photo = false}) {
  if (!isLightImage(url, photo: photo)) return url;
  final i = url.indexOf(_object);
  final host = url.substring(0, i).replaceAll(RegExp(r'/+$'), '');
  final path = url.substring(i + _object.length);
  return '$host/storage/v1/render/image/public/$path?width=${lightWidthStep(px)}&resize=contain&quality=80';
}

/// Draws [url] through [builder] with its light address (and the headers it
/// needs); if that fails, once more with the original address. [onError] is
/// shown only when the original fails too.
///
/// A light picture already comes at about its shown size: [builder] gets
/// headers only then, and must NOT shrink it again (no cacheWidth). On
/// iPhone Safari Flutter shrinks a picture on the main thread (a canvas
/// drawImage) — 300–480 ms stops while scrolling (owner's meter, 16.11.2026).
class LightImage extends StatefulWidget {
  final String url;
  final int px;
  final Widget Function(BuildContext context, String src, Map<String, String>? headers, ImageErrorWidgetBuilder onError)
      builder;
  final ImageErrorWidgetBuilder onError;

  /// Also a TIR Bazarı ad photo (list cards only), see [isLightImage].
  final bool photo;
  const LightImage(
      {super.key, required this.url, required this.px, required this.builder, required this.onError, this.photo = false});

  @override
  State<LightImage> createState() => _LightImageState();
}

class _LightImageState extends State<LightImage> {
  bool _original = false;

  @override
  void didUpdateWidget(LightImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _original = false;
  }

  @override
  Widget build(BuildContext context) {
    final light = _original ? widget.url : lightImageUrl(widget.url, widget.px, photo: widget.photo);
    if (light == widget.url) return widget.builder(context, widget.url, null, widget.onError);
    return widget.builder(context, light, kLightImageHeaders, (c, e, s) {
      scheduleMicrotask(() {
        if (mounted && !_original) setState(() => _original = true);
      });
      return widget.onError(c, e, s);
    });
  }
}

/// Widths a profile picture is asked for (owner, 04.12.2026: "elanları
/// sürüşdürərkən takılma olur … ilişməsin"). Every load row and chat shows
/// its poster's picture at ~31 pt; the stored file is up to 1024 px, and the
/// iPhone shrank it on the main thread (300+ ms) the moment a new poster's
/// row scrolled in. The image service sends it at about the shown size.
const kAvatarWidths = [96, 160, 240, 480];

const _avatars = '${_object}avatars/';

/// [url] of a profile picture (bucket "avatars", any file name, with its
/// `?v=` cache-buster and framing) asked for at about [px] wide; any other
/// address — or a size above the largest step (a big, zoomed picture on a
/// profile page keeps the stored file) — is returned as it is.
String lightAvatarUrl(String url, int px) {
  final i = url.indexOf(_avatars);
  if (i < 0 || px > kAvatarWidths.last) return url;
  final uri = Uri.tryParse(url);
  if (uri == null) return url;
  final host = url.substring(0, url.indexOf(_object)).replaceAll(RegExp(r'/+$'), '');
  final path = uri.path.substring(uri.path.indexOf(_object) + _object.length);
  if (path.toLowerCase().endsWith('.gif')) return url;
  final w = kAvatarWidths.firstWhere((w) => w >= px, orElse: () => kAvatarWidths.last);
  final v = uri.queryParameters['v'];
  return '$host/storage/v1/render/image/public/$path?width=$w&resize=contain&quality=80${v == null ? '' : '&v=$v'}';
}
