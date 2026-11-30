import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// TIR Bazarı ad page on a narrow phone with a big text size (owner,
/// 30.11.2026: an Android phone at text size 5, Russian — the place text
/// stood one or two letters a line beside "Показать на карте", and
/// "Редакт / ироват / ь" in the owner's buttons). Each piece is measured
/// with the phone's own text size; what does not fit side by side goes
/// one under another. A wide enough screen keeps the old row exactly.

/// Width a button's [label] needs (icon, gap and padding included) with
/// the phone's text size.
double marketButtonWidth(BuildContext context, String label, {double extra = 72}) {
  final style = Theme.of(context).textTheme.labelLarge ?? const TextStyle(fontSize: 14);
  final p = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final w = p.width + extra;
  p.dispose();
  return w;
}

/// The least width the place text keeps beside the map button.
const double kMarketPlaceMinWidth = 140;

/// Whether the map button must go under the place text: the card's inner
/// width minus the pin (30 + 10) and the button leaves the text too little.
bool marketLocationStacked({required double innerWidth, required double buttonWidth}) =>
    innerWidth - 40 - buttonWidth < kMarketPlaceMinWidth;

/// "Yerləşmə" card: pin, the place, the honest note, "Xəritədə göstər".
class MarketLocationCard extends StatelessWidget {
  const MarketLocationCard({
    super.key,
    required this.place,
    required this.note,
    required this.mapLabel,
    this.onMap,
  });

  final String place;
  final String note;
  final String mapLabel;
  final VoidCallback? onMap;

  @override
  Widget build(BuildContext context) {
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(place, key: const ValueKey('mk-place-text'), style: const TextStyle(fontWeight: FontWeight.w400)),
      // Honest: say whether the pin is the seller's mark or only the city.
      Text(note, style: TextStyle(color: AppColors.textSoft, fontSize: 12)),
    ]);
    final pin = Icon(Icons.location_on, color: AppColors.danger, size: 30);
    Widget button() => FilledButton.icon(
          key: const ValueKey('mk-show-map'),
          onPressed: onMap,
          icon: const Icon(Icons.map_outlined, size: 18),
          label: Text(mapLabel),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line)),
      child: LayoutBuilder(builder: (context, c) {
        final stacked = onMap != null &&
            marketLocationStacked(innerWidth: c.maxWidth, buttonWidth: marketButtonWidth(context, mapLabel));
        if (!stacked) {
          return Row(children: [
            pin,
            const SizedBox(width: 10),
            Expanded(child: text),
            if (onMap != null) button(),
          ]);
        }
        return Column(
          key: const ValueKey('mk-location-stacked'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              pin,
              const SizedBox(width: 10),
              Expanded(child: text),
            ]),
            const SizedBox(height: 10),
            button(),
          ],
        );
      }),
    );
  }
}

/// The seller's own buttons on his ad (Redaktə et · Satıldı · 🗑): side by
/// side while both labels fit, else "Redaktə et" + 🗑 on one line and
/// "Satıldı kimi qeyd et" under it, full width.
class MarketOwnerButtons extends StatelessWidget {
  const MarketOwnerButtons({
    super.key,
    required this.editLabel,
    required this.onEdit,
    required this.soldLabel,
    required this.onSold,
    required this.deleteTooltip,
    required this.onDelete,
  });

  final String editLabel;
  final VoidCallback onEdit;
  final String soldLabel;

  /// Null when the ad is not active (no "sold" button).
  final VoidCallback? onSold;
  final String deleteTooltip;
  final VoidCallback onDelete;

  /// Whether the buttons stand one under another in [width].
  static bool stacked(BuildContext context, double width, String edit, String? sold) {
    const gaps = 8.0 * 2, delete = 48.0;
    final room = width - delete - (sold == null ? 8 : gaps);
    final each = sold == null ? room : room / 2;
    return marketButtonWidth(context, edit) > each || (sold != null && marketButtonWidth(context, sold) > each);
  }

  @override
  Widget build(BuildContext context) {
    final edit = OutlinedButton.icon(
      key: const ValueKey('mk-owner-edit'),
      onPressed: onEdit,
      icon: const Icon(Icons.edit_outlined),
      label: Text(editLabel),
    );
    final sold = onSold == null
        ? null
        : OutlinedButton.icon(
            key: const ValueKey('mk-owner-sold'),
            onPressed: onSold,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(soldLabel),
          );
    final delete = IconButton(
      tooltip: deleteTooltip,
      onPressed: onDelete,
      icon: Icon(Icons.delete_outline, color: AppColors.danger),
    );
    return LayoutBuilder(builder: (context, c) {
      if (!stacked(context, c.maxWidth, editLabel, sold == null ? null : soldLabel)) {
        return Row(children: [
          Expanded(child: edit),
          const SizedBox(width: 8),
          if (sold != null) ...[Expanded(child: sold), const SizedBox(width: 8)],
          delete,
        ]);
      }
      return Column(key: const ValueKey('mk-owner-stacked'), mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: edit), const SizedBox(width: 8), delete]),
        if (sold != null) ...[const SizedBox(height: 8), SizedBox(width: double.infinity, child: sold)],
      ]);
    });
  }
}
