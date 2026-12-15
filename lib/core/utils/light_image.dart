import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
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

/// A profile photo (bucket "avatars") on a load row (owner, 13.12.2026:
/// the stops while scrolling Yüklər): the photo is uploaded at up to
/// 1024 px and every row shrank it again on the phone's main thread. The
/// image service sends it at about its drawn size ([px] rounded up to 32,
/// at most 1600) as WebP; the cache-buster "v" is kept, the frame values
/// (ax / ay / z) stay with the original address only. null = not such a
/// photo (the original address is used as before).
String? avatarLightUrl(String url, int px) {
  final i = url.indexOf(_object);
  if (i < 0) return null;
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final path = uri.path.substring(uri.path.indexOf(_object) + _object.length);
  if (!path.startsWith('avatars/') || path.toLowerCase().endsWith('.gif')) return null;
  final host = url.substring(0, i).replaceAll(RegExp(r'/+$'), '');
  final w = (((px.clamp(1, 1600) + 31) ~/ 32) * 32).clamp(32, 1600);
  final v = uri.queryParameters['v'];
  return '$host/storage/v1/render/image/public/$path?width=$w&resize=contain&quality=80'
      '${v == null ? '' : '&v=${Uri.encodeQueryComponent(v)}'}';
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

// Faster pages, stage 2 (owner, 15.12.2026: "başqasının profili 3.6 MB …
// şəkillər orijinal ölçüdə gəlir"): the same light copy for any picture in a
// public storage bucket that a page shows smaller than its upload — the
// header logo, profile photos, profile / service / shop covers, logos and a
// service's photos. The stored files and addresses never change.

/// The light address of a public storage picture [url] at about [px] wide
/// (a [kLightWidths] step, WebP, the whole picture). The cache-buster "v"
/// is kept; the frame values (ax / ay / z) are not sent (the app applies
/// them as before). null = not a public storage picture, or a GIF (it would
/// stop moving): use the original address.
String? storageLightUrl(String url, int px) {
  final i = url.indexOf(_object);
  if (i < 0) return null;
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final at = uri.path.indexOf(_object);
  if (at < 0) return null;
  final path = uri.path.substring(at + _object.length);
  if (path.isEmpty || path.toLowerCase().endsWith('.gif')) return null;
  final host = url.substring(0, i).replaceAll(RegExp(r'/+$'), '');
  final v = uri.queryParameters['v'];
  return '$host/storage/v1/render/image/public/$path?width=${lightWidthStep(px)}&resize=contain&quality=80'
      '${v == null ? '' : '&v=${Uri.encodeQueryComponent(v)}'}';
}

/// [url] drawn from its light copy ([storageLightUrl]); if the light copy
/// cannot be had, the original file — the picture is never lost. Anything
/// else (a GIF, another site) is the plain [NetworkImage] as before. The
/// light copy already comes at about its shown size: never shrink it again.
@immutable
class LightNetworkImage extends ImageProvider<LightNetworkImage> {
  final String url;
  final int px;
  const LightNetworkImage(this.url, this.px);

  /// The address this picture is asked for first.
  String get firstAddress => storageLightUrl(url, px) ?? url;

  @override
  Future<LightNetworkImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(LightNetworkImage key, ImageDecoderCallback decode) {
    final light = storageLightUrl(url, px);
    final original = NetworkImage(url);
    if (light == null) return original.loadImage(original, decode);
    final lightImage = NetworkImage(light, headers: kLightImageHeaders);
    return OneFrameImageStreamCompleter(
      _firstFrame(lightImage, decode).catchError((Object _) => _firstFrame(original, decode)),
    );
  }

  static Future<ImageInfo> _firstFrame(NetworkImage p, ImageDecoderCallback decode) {
    final done = Completer<ImageInfo>();
    final stream = p.loadImage(p, decode);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      if (!done.isCompleted) {
        done.complete(info);
      } else {
        info.dispose();
      }
      scheduleMicrotask(() => stream.removeListener(listener));
    }, onError: (Object e, StackTrace? s) {
      if (!done.isCompleted) done.completeError(e, s);
      scheduleMicrotask(() => stream.removeListener(listener));
    });
    stream.addListener(listener);
    return done.future;
  }

  @override
  bool operator ==(Object other) => other is LightNetworkImage && other.url == url && lightWidthStep(other.px) == lightWidthStep(px);

  @override
  int get hashCode => Object.hash(url, lightWidthStep(px));

  @override
  String toString() => 'LightNetworkImage("$url", $px)';
}
