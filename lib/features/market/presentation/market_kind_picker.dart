import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/retry_asset_image.dart';
import '../domain/market_kinds.dart';

/// The sale form's "Kateqoriya" (owner's approved design, 30.11.2026): one
/// field — a tap opens the list right under it with a search on top; rows in
/// three groups, the icon left of the name; a tap on a row picks it (the form
/// then moves on by itself).
class MarketKindPicker extends StatefulWidget {
  const MarketKindPicker({super.key, required this.s, required this.selected, required this.onPick, this.fallbackLabel});

  final AppStrings s;
  final MarketKind? selected;
  final ValueChanged<MarketKind> onPick;

  /// Shown when an older ad stands on no row (its category's own name).
  final String? fallbackLabel;

  @override
  State<MarketKindPicker> createState() => _MarketKindPickerState();
}

class _MarketKindPickerState extends State<MarketKindPicker> {
  final _search = TextEditingController();
  late bool _open = widget.selected == null && widget.fallbackLabel == null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final sel = widget.selected;
    final field = InkWell(
      key: const ValueKey('mk-kind-field'),
      onTap: () => setState(() => _open = !_open),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.hero,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(children: [
          if (sel != null)
            _KindIcon(kind: sel)
          else
            Icon(Icons.search, color: AppColors.textSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              sel != null ? s.t(sel.labelKey) : (widget.fallbackLabel ?? s.t('mk_kind_pick')),
              style: TextStyle(fontSize: 16, color: sel == null && widget.fallbackLabel == null ? AppColors.textSoft : AppColors.text),
            ),
          ),
          Icon(_open ? Icons.expand_less : Icons.expand_more, color: AppColors.textSoft),
        ]),
      ),
    );
    if (!_open) return field;
    final rows = marketKindsMatching(_search.text, s.t);
    final children = <Widget>[];
    MarketKindGroup? group;
    for (final k in rows) {
      if (k.group != group) {
        group = k.group;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
          child: Text(s.t(marketKindGroupKey(k.group)),
              style: TextStyle(color: AppColors.accent, fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
        ));
      }
      final on = sel?.code == k.code;
      children.add(Material(
        color: on ? AppColors.accent.withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: ValueKey('mk-kind-${k.code}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setState(() {
              _open = false;
              _search.clear();
            });
            widget.onPick(k);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line.withValues(alpha: 0.6)))),
            child: Row(children: [
              _KindIcon(kind: k),
              const SizedBox(width: 12),
              Expanded(child: Text(s.t(k.labelKey), style: const TextStyle(fontSize: 16))),
              Icon(on ? Icons.check : Icons.chevron_right, color: on ? AppColors.accent : AppColors.textSoft),
            ]),
          ),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      field,
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('mk-kind-search'),
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: s.t('mk_kind_search'),
          prefixIcon: const Icon(Icons.search),
          isDense: true,
        ),
      ),
      if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(s.t('svc_sugg_none'), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
        ),
      ...children,
    ]);
  }
}

/// The row's icon (the Loads section's / the owner's), the same box for all.
class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind});
  final MarketKind kind;

  @override
  Widget build(BuildContext context) {
    final asset = kind.iconAsset(night: !AppColors.isDay);
    return SizedBox(
      width: 60,
      height: 32,
      child: asset == null
          ? Icon(kind.code == 'construction' ? Icons.construction : Icons.more_horiz, color: AppColors.textSoft)
          : RetryAssetImage(asset, fit: BoxFit.contain),
    );
  }
}
