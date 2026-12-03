import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/light_image.dart';

import '../theme/app_theme.dart';
import 'framed_image.dart';

/// Round profile photo with initials fallback and an optional online dot.
class UserAvatar extends StatefulWidget {
  final String? imageUrl;
  final String initials;
  final double radius;
  final bool? online;

  const UserAvatar({super.key, this.imageUrl, required this.initials, this.radius = 19, this.online});

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  /// The image service did not answer: the stored file, shrunk here (as
  /// before 04.12.2026).
  bool _original = false;

  @override
  void didUpdateWidget(UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.imageUrl != widget.imageUrl) _original = false;
  }

  void _fallBack() {
    if (_original) return;
    scheduleMicrotask(() {
      if (mounted && !_original) setState(() => _original = true);
    });
  }

  /// The picture at about [px] wide: from the image service (light, no
  /// shrinking on the phone), else the stored file shrunk to [px].
  ImageProvider _image(String url, int px) {
    final light = _original ? url : lightAvatarUrl(url, px);
    if (light == url) return ResizeImage(NetworkImage(url), width: px);
    return NetworkImage(light, headers: kLightImageHeaders);
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.imageUrl;
    final radius = widget.radius;
    final online = widget.online;
    final initials = widget.initials;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final framing = ImageFraming.of(imageUrl);
    final framed = hasImage && !framing.isDefault;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: AppColors.cardAlt,
          foregroundImage: hasImage && !framed ? _image(imageUrl, (radius * 6).round()) : null,
          onForegroundImageError: hasImage && !framed ? (_, __) => _fallBack() : null,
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
                  _fallBack();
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
