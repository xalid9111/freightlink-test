import 'package:flutter/material.dart';

/// One row of Profil's cards: the classic row and the browser-scrolled page
/// are written from the same one, so they can never say or do different things.
class ProfileRowView {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final int badge;
  final VoidCallback onTap;
  const ProfileRowView({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.titleColor,
    this.badge = 0,
  });
}

/// The card on top: the account's own cover, photo, name and roles.
class ProfileCardView {
  final String name, initials, role;
  final String? country, avatarUrl, coverUrl;
  final bool early, uploading;
  final VoidCallback onPhoto;

  /// The cover's width / height as it is shown.
  final ValueChanged<double> onCover;
  const ProfileCardView({
    required this.name,
    required this.initials,
    required this.role,
    required this.country,
    required this.avatarUrl,
    required this.coverUrl,
    required this.early,
    required this.uploading,
    required this.onPhoto,
    required this.onCover,
  });
}
