import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/light_image.dart' show avatarLightUrl, kLightImageHeaders;
import 'framed_image.dart';

/// Round profile photo with initials fallback and an optional online dot.
class UserAvatar extends StatefulWidget {
  final String? imageUrl;
  final String initials;
  final double radius;
  /// null = no presence dot; true/false = green/grey dot.
  final bool? online;

  /// Ask the image service for the photo at its drawn size (WebP) instead
  /// of the full upload, falling back to the original address once if that
  /// fails (owner, 13.12.2026: Yüklər rows; [avatarLightUrl]). On for
  /// every avatar since 15.12.2026 (an ad page / profile downloaded the
  /// whole ~1 MB upload for a small circle). Off = the original file.
  final bool light;

  const UserAvatar({super.key, this.imageUrl, required this.initials, this.radius = 19, this.online, this.light = true});

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  bool _original = false;

  @override
  void didUpdateWidget(UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.imageUrl != widget.imageUrl) _original = false;
  }

  void _useOriginal() {
    if (_original) return;
    scheduleMicrotask(() {
      if (mounted && !_original) setState(() => _original = true);
    });
  }

  /// The picture decoded at [px] wide: the light copy (already that size,
  /// never shrunk again on the phone) or the original shrunk as before.
  ImageProvider _image(String url, int px) {
    final light = widget.light && !_original ? avatarLightUrl(url, px) : null;
    if (light != null) return NetworkImage(light, headers: kLightImageHeaders);
    return ResizeImage(NetworkImage(url), width: px);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.imageUrl;
    final radius = widget.radius;
    final initials = widget.initials;
    final online = widget.online;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    // The place / zoom the owner chose in "Yerini düzəlt" (owner, 29.10.2026).
    final framing = ImageFraming.of(imageUrl);
    final framed = hasImage && !framing.isDefault;
    final lightTry = widget.light && !_original && hasImage && avatarLightUrl(imageUrl, 1) != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: AppColors.cardAlt,
          // Decoded at the size it is shown (×3 for sharp retina), not at
          // the full upload size — saves a lot of memory on iPhones.
          foregroundImage: hasImage && !framed ? _image(imageUrl, (radius * 6).round()) : null,
          // A picture that cannot be shown (e.g. an animated GIF the
          // browser fails to decode, AutoFix 08.11.2026): the initials
          // stay, as for a user without a photo — not an app error.
          // A light copy that fails: once more with the original address.
          onForegroundImageError: hasImage && !framed ? (_, __) => lightTry ? _useOriginal() : null : null,
          child: Text(initials, style: AppFonts.display(size: radius * 0.85, color: AppColors.text)),
        ),
        if (framed)
          SizedBox(
            width: radius * 2,
            height: radius * 2,
            child: ClipOval(
              child: FramedImage(
                image: _image(imageUrl, (radius * 6 * framing.z).round().clamp(1, 1600)),
                framing: framing,
                errorBuilder: (_, __, ___) {
                  if (lightTry) _useOriginal();
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        if (online != null)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: radius * 0.62,
              height: radius * 0.62,
              decoration: BoxDecoration(
                color: online ? AppColors.online : AppColors.textSoft,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hero, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Blue "verified" tick shown after a verified user's name.
class VerifiedTick extends StatelessWidget {
  final double size;
  const VerifiedTick({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Icon(Icons.verified, size: size, color: AppColors.blue);
}

/// The verified badge drawn ON a profile picture (owner, 08.11.2026): the
/// blue badge with a clean white tick, no white ring or frame around it.
/// The white disc sits only under the tick (inside the badge), so nothing
/// white shows past the badge's edge.
class VerifiedPhotoBadge extends StatelessWidget {
  final double size;
  const VerifiedPhotoBadge({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            width: size * 0.56,
            height: size * 0.56,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
          Icon(Icons.verified, size: size, color: AppColors.blue),
        ]),
      );
}

/// Small "Early member" pill.
class EarlyMemberChip extends StatelessWidget {
  final String label;
  const EarlyMemberChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 13, color: AppColors.accent),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.accent)),
        ],
      ),
    );
  }
}
