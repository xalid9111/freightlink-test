import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_strings.dart';
import '../../models/cargo_model.dart';

import '../../repositories/profile_page_repository.dart';
import '../../repositories/profile_repository.dart' show PublicProfile;

/// What PublicProfileScreen read and what its buttons do, for the same page
/// scrolled by the phone's browser.
class UserPageData {
  final AppStrings s;
  final String lang, userId;
  final PublicProfile profile;
  final bool isMe, signedIn, online, blocked, emptyForMe, opening;
  final ProfileDetails? details;
  final List<CatalogItem> catalog;
  final List<OwnedService> services;
  final AsyncValue<List<CargoModel>> loads;

  /// [phone] / [email] only when the server released them.
  final String? phone, email, role, country;
  final int? age;
  final VoidCallback onBack, onShare, onMessage, onEditInfo;

  /// The cover's width / height as it is shown.
  final ValueChanged<double> onCover;
  final Future<void> Function() onRefresh;
  const UserPageData({
    required this.s,
    required this.lang,
    required this.userId,
    required this.profile,
    required this.isMe,
    required this.signedIn,
    required this.online,
    required this.blocked,
    required this.emptyForMe,
    required this.opening,
    required this.details,
    required this.catalog,
    required this.services,
    required this.loads,
    required this.phone,
    required this.email,
    required this.role,
    required this.country,
    required this.age,
    required this.onBack,
    required this.onShare,
    required this.onMessage,
    required this.onEditInfo,
    required this.onCover,
    required this.onRefresh,
  });
}
