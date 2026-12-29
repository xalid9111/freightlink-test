import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/whatsapp_open.dart';
import '../../browser_work/adbiz_data.dart';
import '../../finance/domain/finance_models.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

/// Borclar (owner's approved picture, 03.12.2026; SQL 0141): on the right of
/// the worker's notebook and of the owner's panel. Every open debt (name,
/// date, who, amount, 🗑), "Cəmi borc" and a line to add one (Kimdən / nə
/// üçün + Məbləğ + "+"). A worker deletes only with a note; the owner is told.
/// Phone (owner, 03.12.2026, SQL 0142): required, the field starts with +994;
/// each debt shows its number (a tap calls) and the WhatsApp logo (a tap
/// opens the chat) — in the worker's notebook and on the owner's panel.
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

  /// The browser-scrolled page draws the card instead (the same list and actions).
  final Widget Function(AdbDebtsView view)? page;
  const AdbizDebtsCard(
      {super.key,
      required this.s,
      required this.debts,
      this.userId,
      this.workers = const [],
      this.noteRequired = false,
      this.onChanged,
      this.page});

  @override
  ConsumerState<AdbizDebtsCard> createState() => _AdbizDebtsCardState();
}

class _AdbizDebtsCardState extends ConsumerState<AdbizDebtsCard> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _phone = TextEditingController();
  String _key = adbizClientKey();
  String? _worker;
  bool _busy = false;
  String? _error;

  AppStrings get s => widget.s;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _phone.dispose();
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
    final phone = adbizDebtPhone(_phone.text);
    if (who == null || title.isEmpty || amount == null || amount <= 0) {
      setState(() => _error = s.t(who == null ? 'adb_debt_pick_worker' : 'adb_debt_err_form'));
      return;
    }
    if (phone == null) {
      setState(() => _error = s.t('adb_err_phone_required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adbizRepositoryProvider).addDebt(who, title, amount, _key, phone);
      _key = adbizClientKey();
      _title.clear();
      _amount.clear();
      _phone.clear();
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
    if (widget.page != null) {
      return widget.page!(AdbDebtsView(
        debts: widget.debts,
        names: names,
        workers: widget.userId == null && widget.workers.length > 1 ? widget.workers : const [],
        worker: _worker,
        error: _error,
        busy: _busy,
        title: _title,
        amount: _amount,
        phone: _phone,
        add: _add,
        delete: _delete,
        call: adbizCallDebt,
        chat: (d) => adbizChatDebt(context, s, d),
        pick: (v) => setState(() => _worker = v),
      ));
    }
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
                    if (d.phone != null) _DebtPhoneLine(s: s, debt: d),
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
          TextField(
            key: const ValueKey('adb-debt-title'),
            controller: _title,
            maxLength: 120,
            decoration: InputDecoration(hintText: s.t('adb_debt_who'), counterText: '', isDense: true),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey('adb-debt-phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: const [AdbizPhoneFormatter()],
            decoration: InputDecoration(
              hintText: '77 123 45 67',
              // "+994" fixed in front: never typed over or deleted.
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 10, right: 4),
                child: Text(kAdbizPhoneCode,
                    key: const ValueKey('adb-debt-phone-code'),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.text)),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
              isDense: true,
            ),
          ),
          const SizedBox(height: 6),
          Row(children: [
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

/// "+994501234567" → "+994 50 123 45 67"; other countries as stored.
String adbizPhoneText(String phone) {
  final m = RegExp(r'^[+]994([0-9]{2})([0-9]{3})([0-9]{2})([0-9]{2})$').firstMatch(phone);
  return m == null ? phone : '+994 ${m[1]} ${m[2]} ${m[3]} ${m[4]}';
}

void adbizCallDebt(AdbizDebt debt) => launchUrl(Uri(scheme: 'tel', path: debt.phone!));

/// WhatsApp opens the chat with the debt's number (the app itself on a phone).
void adbizChatDebt(BuildContext context, AppStrings s, AdbizDebt debt) {
  final digits = debt.phone!.replaceAll(RegExp(r'[^0-9]'), '');
  final messenger = ScaffoldMessenger.maybeOf(context);
  openWhatsAppChat(digits, onNotOpened: () {
    messenger?.showSnackBar(SnackBar(
      content: Text(s.t('chat_whatsapp_not_opened')),
      action: SnackBarAction(
        label: s.t('chat_whatsapp_open_web'),
        onPressed: () => launchUrl(whatsAppWebUri(digits), mode: LaunchMode.externalApplication),
      ),
    ));
  });
}

/// Under a debt: the number (a tap calls) and the WhatsApp logo (a tap opens
/// the chat with it, the app itself on a phone — openWhatsAppChat).
class _DebtPhoneLine extends StatelessWidget {
  final AppStrings s;
  final AdbizDebt debt;
  const _DebtPhoneLine({required this.s, required this.debt});

  @override
  Widget build(BuildContext context) {
    final phone = debt.phone!;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 1),
      child: Row(children: [
        Flexible(
          child: InkWell(
            key: ValueKey('adb-debt-call-${debt.id}'),
            onTap: () => adbizCallDebt(debt),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.phone, size: 14, color: AppColors.blue),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(adbizPhoneText(phone),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: AppColors.blue)),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: s.t('adb_debt_whatsapp'),
          child: InkResponse(
            key: ValueKey('adb-debt-wa-${debt.id}'),
            radius: 18,
            onTap: () => adbizChatDebt(context, s, debt),
            child: const AdbizWhatsAppLogo(size: 24),
          ),
        ),
      ]),
    );
  }
}

/// The WhatsApp mark drawn in code (no picture file): a green circle, the
/// white speech-bubble ring with its tail lower left, a white handset inside.
class AdbizWhatsAppLogo extends StatelessWidget {
  final double size;
  const AdbizWhatsAppLogo({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: const _WaPainter(AppColors.whatsapp),
          child: Center(child: Icon(Icons.phone, size: size * 0.36, color: Colors.white)),
        ),
      );
}

class _WaPainter extends CustomPainter {
  final Color green;
  const _WaPainter(this.green);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = green);
    final ring = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.13;
    final rr = r * 0.58;
    // The ring, open where the tail leaves it (lower left).
    canvas.drawArc(Rect.fromCircle(center: c, radius: rr), math.pi * 0.80, math.pi * 1.75, false, ring);
    final tail = Path()
      ..moveTo(c.dx + rr * math.cos(math.pi * 0.80), c.dy + rr * math.sin(math.pi * 0.80))
      ..lineTo(c.dx - r * 0.66, c.dy + r * 0.66)
      ..lineTo(c.dx + rr * math.cos(math.pi * 0.55), c.dy + rr * math.sin(math.pi * 0.55));
    canvas.drawPath(tail, ring..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant _WaPainter old) => old.green != green;
}

/// Keeps the phone field to the 9 local digits written "77 107 89 27": a
/// pasted "+994 77 107 89 27" (WhatsApp's copy) or "994771078927" loses its
/// code, a leading 0 goes, anything over 9 digits is cut; the caret ends up
/// after the last digit typed.
class AdbizPhoneFormatter extends TextInputFormatter {
  const AdbizPhoneFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var raw = newValue.text;
    // A paste of a whole number (9+ digits) replaces what was there, so
    // "+994" or old digits are never doubled (owner, 03.12.2026: "+994+994").
    final start = oldValue.selection.isValid ? oldValue.selection.start : -1;
    final end = newValue.selection.isValid ? newValue.selection.end : -1;
    if (start >= 0 && end > start && end <= raw.length) {
      final pasted = raw.substring(start, end);
      if (pasted.replaceAll(RegExp(r'[^0-9]'), '').length >= kAdbizLocalDigits) raw = pasted;
    }
    final text = adbizLocalPhoneText(adbizLocalPhone(raw));
    if (text == newValue.text) return newValue;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
