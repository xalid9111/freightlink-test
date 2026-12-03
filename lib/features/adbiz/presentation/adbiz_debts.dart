import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../finance/domain/finance_models.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

/// Borclar (owner's approved picture, 03.12.2026; SQL 0141): on the right of
/// the worker's notebook and of the owner's panel. Every open debt (name,
/// date, who, amount, 🗑), "Cəmi borc" and a line to add one (Kimdən / nə
/// üçün + Məbləğ + "+"). A worker deletes only with a note; the owner is told.
/// [workers] (the owner's panel): the debt goes into the chosen worker's
/// notebook and each row names its worker.
class AdbizDebtsCard extends ConsumerStatefulWidget {
  final AppStrings s;
  final List<AdbizDebt> debts;

  /// The notebook's person (the worker's own notebook, or the one the owner
  /// opened); null = the owner's panel ([workers] to choose from).
  final String? userId;
  final List<({String id, String name})> workers;

  /// A note is required to delete (the worker himself).
  final bool noteRequired;
  final VoidCallback? onChanged;
  const AdbizDebtsCard(
      {super.key,
      required this.s,
      required this.debts,
      this.userId,
      this.workers = const [],
      this.noteRequired = false,
      this.onChanged});

  @override
  ConsumerState<AdbizDebtsCard> createState() => _AdbizDebtsCardState();
}

class _AdbizDebtsCardState extends ConsumerState<AdbizDebtsCard> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  String _key = adbizClientKey();
  String? _worker;
  bool _busy = false;
  String? _error;

  AppStrings get s => widget.s;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _refresh() {
    if (widget.userId != null) ref.invalidate(adbizUserDebtsProvider(widget.userId!));
    for (final d in widget.debts) {
      ref.invalidate(adbizCompanyDebtsProvider(d.companyId));
    }
    widget.onChanged?.call();
  }

  Future<void> _add() async {
    if (_busy) return;
    final who = widget.userId ?? _worker ?? (widget.workers.length == 1 ? widget.workers.first.id : null);
    final title = _title.text.trim();
    final amount = parseAmount(_amount.text);
    if (who == null || title.isEmpty || amount == null || amount <= 0) {
      setState(() => _error = s.t(who == null ? 'adb_debt_pick_worker' : 'adb_debt_err_form'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adbizRepositoryProvider).addDebt(who, title, amount, _key);
      _key = adbizClientKey();
      _title.clear();
      _amount.clear();
      _refresh();
    } catch (e) {
      if (mounted) setState(() => _error = adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(AdbizDebt d) async {
    final note = TextEditingController();
    String? err;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(s.t('adb_debt_delete')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d.title} · ${money(d.amount)}', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 8),
            Text(s.t('adb_debt_delete_body'), style: TextStyle(color: AppColors.textSoft)),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('adb-debt-note'),
              controller: note,
              maxLength: 200,
              decoration: InputDecoration(
                hintText: s.t(widget.noteRequired ? 'adb_debt_note' : 'adb_debt_note_optional'),
                errorText: err,
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
            FilledButton(
              key: const ValueKey('adb-debt-delete-ok'),
              onPressed: () {
                if (widget.noteRequired && note.text.trim().length < 3) {
                  set(() => err = s.t('adb_err_note_required'));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(s.t('adb_debt_delete_ok')),
            ),
          ],
        ),
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true) return;
    try {
      await ref.read(adbizRepositoryProvider).deleteDebt(d.id, text.isEmpty ? null : text);
      _refresh();
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = {for (final w in widget.workers) w.id: w.name};
    final total = adbizDebtTotal(widget.debts);
    final soft = TextStyle(fontSize: 12, color: AppColors.textSoft);
    return Container(
      key: const ValueKey('adb-debts'),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.accent.withValues(alpha: 0.55))),
      child: AdbizCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(s.t('adb_debts'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text))),
            Text(s.t('adb_debts_until'), style: soft),
          ]),
          const SizedBox(height: 8),
          if (widget.debts.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(s.t('adb_debt_none'), style: soft)),
          for (final d in widget.debts)
            Container(
              key: ValueKey('adb-debt-${d.id}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.title, style: TextStyle(fontSize: 14.5, color: AppColors.text)),
                    Text([if (d.createdAt != null) dmy(d.createdAt!.toLocal()), if (names[d.userId] != null) names[d.userId]!].join(' · '),
                        style: soft),
                  ]),
                ),
                Text(money(d.amount), style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.danger)),
                IconButton(
                  key: ValueKey('adb-debt-del-${d.id}'),
                  tooltip: s.t('adb_debt_delete'),
                  icon: Icon(Icons.delete_outline, color: AppColors.textSoft),
                  onPressed: () => _delete(d),
                ),
              ]),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: AppColors.cardAlt, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(child: Text(s.t('adb_debt_total'), style: TextStyle(color: AppColors.text))),
              Text(money(total), key: const ValueKey('adb-debt-total'), style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.danger)),
            ]),
          ),
          const SizedBox(height: 10),
          if (widget.userId == null && widget.workers.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DropdownButtonFormField<String>(
                key: const ValueKey('adb-debt-worker'),
                initialValue: _worker,
                isExpanded: true,
                decoration: InputDecoration(hintText: s.t('adb_debt_worker'), isDense: true),
                items: [for (final w in widget.workers) DropdownMenuItem(value: w.id, child: Text(w.name, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _worker = v),
              ),
            ),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                key: const ValueKey('adb-debt-title'),
                controller: _title,
                maxLength: 120,
                decoration: InputDecoration(hintText: s.t('adb_debt_who'), counterText: '', isDense: true),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: TextField(
                key: const ValueKey('adb-debt-amount'),
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(hintText: s.t('adb_amount'), isDense: true),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              key: const ValueKey('adb-debt-add'),
              tooltip: s.t('adb_debt_add'),
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add),
            ),
          ]),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: TextStyle(color: AppColors.danger))),
          const SizedBox(height: 8),
          Text(s.t('adb_debt_hint'), style: soft),
        ]),
      ),
    );
  }
}
