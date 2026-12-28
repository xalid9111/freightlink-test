import 'package:flutter/foundation.dart';

import '../../../../models/cargo_model.dart';
import '../../../../models/offer_model.dart';

/// What the load's page (CargoDetailScreen) hands to its browser-scrolled twin:
/// the same values and actions, so both always say and do the same.
class BrowserLoadState {
  final CargoModel cargo;
  final bool isOwner;

  /// Its own pictures, else the template of its type, else none.
  final List<String> pictures;
  final List<(String label, String value)> info;

  /// Payment terms and free waiting; null = none given.
  final List<(String label, String value)>? terms;

  /// Only on one's own load.
  final BrowserOffers? offers;
  final void Function(int at) onPhoto;
  final void Function(double lat, double lng, String label) onNavigate;

  /// Null = this user has no such button.
  final VoidCallback? onClearPicture, onAddPicture, onReport;
  const BrowserLoadState({
    required this.cargo,
    required this.isOwner,
    required this.pictures,
    required this.info,
    required this.terms,
    required this.offers,
    required this.onPhoto,
    required this.onNavigate,
    required this.onClearPicture,
    required this.onAddPicture,
    required this.onReport,
  });
}

/// "Daxil olan təkliflər": what is going on and the answers.
class BrowserOffers {
  final bool openingChat;
  final Set<String> busy;
  final String? error;
  final void Function(String carrierId) onMessage;
  final void Function(OfferModel offer, String status) onRespond;
  const BrowserOffers({
    required this.openingChat,
    required this.busy,
    required this.error,
    required this.onMessage,
    required this.onRespond,
  });
}
