import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/framed_image.dart';
import '../../core/utils/light_image.dart' show avatarLightUrl;
import '../adbiz/domain/adbiz_models.dart';
import '../adbiz/presentation/adbiz_bonus_ribbon.dart' show AdbizBonusRibbon, adbizBonusPaths;
import '../adbiz/presentation/adbiz_debts.dart' show adbizPhoneText;
import '../adbiz/presentation/adbiz_month_taken.dart' show adbizTakenWhat;
import '../adbiz/presentation/adbiz_notebook_screen.dart' show adbizAmount;
import '../adbiz/presentation/adbiz_salary.dart' show adbizNumText;
import '../adbiz/presentation/adbiz_widgets.dart' show dmy;
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart' show cssColor;
import '../finance/domain/finance_models.dart' show money;
import 'adbiz_data.dart';
import 'work_html.dart';

// The pieces of UTEP Reklam's pages as HTML (owner, 28.12.2026), measured as
// Flutter draws them. Every value a user typed goes through esc().

const soft = 'var(--soft)', accent = 'var(--ac)', green = 'var(--on)', red = 'var(--dg)', blue = 'var(--bl)';
String get aTeal => cssColor(AppColors.adbTeal);
String get aText => cssColor(AppColors.adbText);
String get aSoft => cssColor(AppColors.adbTextSoft);
String get aLine => cssColor(AppColors.adbLine);
String get aPanel => cssColor(AppColors.adbPanel);
String get aHigh => cssColor(AppColors.adbPanelHi);
String get aIncome => cssColor(AppColors.adbIncome);
String get aSpend => cssColor(AppColors.adbSpend);
String get aNet => cssColor(AppColors.adbNet);
String get aGold => cssColor(AppColors.adbGold);
String plusMinus(double v) => v < 0 ? red : green;

/// What a tap on the page does: the closure is kept under the tapped element's
/// own name (a stable one, so a block's HTML does not change by itself).
class AdbActions {
  final _on = <String, VoidCallback>{};

  /// [f] under [key]; gives [key] back.
  String put(String key, VoidCallback f) {
    _on[key] = f;
    return key;
  }

  String tap(String key, VoidCallback f) => tapAttr(put(key, f));
  void run(String key) => _on[key]?.call();
}

String wide(double w) => '<s style="width:${w}px"></s>';
String ico(IconData i, double size, [String c = '']) => iconHtml(i.codePoint, size, color: c);

/// An amount: never wrapped.
String sum(String text, double size, String c, {bool b = true}) => tx(text, s: size, b: b, c: c, tag: 'span', cls: 'nw');

/// IconButton ([side] 48, compact 40).
String iconBtn(AdbActions a, String key, IconData icon, VoidCallback? f, {double size = 24, String c = '', double side = 48, String label = ''}) =>
    '<button type="button" class="ib${f == null ? '' : ' tap'}" ${f == null ? 'disabled' : a.tap(key, f)}${label.isEmpty ? '' : ' aria-label="${esc(label)}"'}'
    ' style="--ib:${side}px;--is:${size}px${c.isEmpty ? '' : ';color:$c!important'}">${iconHtml(icon.codePoint, size)}</button>';

/// An outlined button in its own colour, radius 10; [small] = compact.
String outBtn(AdbActions a, String key, String label, VoidCallback? f, String c, {IconData? icon, double size = 18, bool small = false}) => workButton(
      'ob',
      f == null ? '' : a.put(key, f),
      label,
      icon: icon?.codePoint,
      size: size,
      on: f != null,
      cls: small ? 'sml' : '',
      style: 'color:$c;border-radius:10px;box-shadow:inset 0 0 0 1px $c',
    );

/// AdbizGlass; [hi] = the brighter teal edge.
String glass(String html, {String p = '14px', bool hi = false, double r = 20, String style = '', String tap = ''}) {
  final teal = AppColors.adbTeal;
  final look = hi
      ? 'background:linear-gradient(135deg,$aHigh,$aPanel);border:1px solid transparent;background-origin:border-box;'
          'box-shadow:inset 0 0 0 1.3px ${cssColor(teal, 0.55)},0 0 22px ${cssColor(teal, 0.16)}'
      : 'background:$aPanel;border:1px solid $aLine';
  return '<div${tap.isEmpty ? '' : ' class="tap" $tap'} style="border-radius:${r}px;padding:$p;$look${style.isEmpty ? '' : ';$style'}">$html</div>';
}

String rule([double margin = 0]) => '<div style="height:1px;background:$aLine;margin:${margin}px 0"></div>';

/// A card in several blocks (a field's block is never written anew while it is
/// written in): the top, the middle and the bottom piece of one frame.
String piece(String html, {bool first = false, bool last = false, String p = '0 14px', String outer = ''}) {
  final cls = 'pcx${first ? ' pcxt' : ''}${last ? ' pcxb' : ''}';
  final inner = '<div class="$cls" style="--pc:var(--ln);background:var(--card);padding:$p">$html</div>';
  return outer.isEmpty ? inner : '<div class="$cls" style="--pc:$outer">$inner</div>';
}

/// TextField: [name] = the page's field (PageField).
String field(String name, String hint,
        {IconData? icon, bool dense = false, int? max, String mode = 'text', String enter = 'done', String before = ''}) =>
    '<label class="fi${dense ? ' dns' : ''}${icon == null ? '' : ' fic0'}">${icon == null ? '' : ico(icon, 20, soft)}'
    '${before.isEmpty ? '' : '<b>$before</b>'}'
    '<input data-in="$name" type="${mode == 'tel' ? 'tel' : 'text'}" inputmode="$mode" enterkeyhint="$enter" autocomplete="off" autocorrect="off" spellcheck="false"'
    '${max == null ? '' : ' maxlength="$max"'} placeholder="${esc(hint)}" aria-label="${esc(hint)}"></label>';

/// IconButton.filled.
String plusBtn(AdbActions a, String key, VoidCallback f, String label) =>
    '<button type="button" class="plb tap" ${a.tap(key, f)} aria-label="${esc(label)}"><u>${ico(Icons.add, 24)}</u></button>';

/// AdbizCompanyChip.
String companyChip(String name) => '<span class="l1 cch" style="border-color:$aLine;color:$aSoft">${esc(name)}</span>';

String _head(IconData icon, String title, {String? chip}) =>
    rowOf([ico(icon, 24, aTeal), wide(8), grow(tx(title, s: 17, b: true, c: aText)), if (chip != null) companyChip(chip)]);

/// AdbizKassaCard; a tap opens the worker's Kassa page.
String kassaCard(AppStrings s, AdbizKassa k, AdbActions a, void Function(AdbizKassaRow) open, {String id = '', String? company, String? title}) => glass([
      _head(Icons.point_of_sale_outlined, title ?? s.t('adb_kassa'), chip: company),
      gap(4),
      tx(s.t('adb_kassa_hint'), s: 12.5, c: aSoft),
      gap(10),
      if (k.rows.isEmpty) '<div style="padding:8px">${tx(s.t('adb_no_workers'), s: 12.5, c: aSoft)}</div>',
      for (final r in k.rows)
        '<div class="rw tap" ${a.tap('kassa$id-${r.userId}', () => open(r))} style="margin-bottom:8px;padding:10px 6px 10px 12px;border-radius:14px;border:1px solid $aLine">'
            '${grow([
          tx(r.name, s: 15, c: aText, n: 1),
          if (r.owed > 0) tx('${s.t('adb_salary_owed')}: ${adbizAmount(r.owed)}', s: 12.5, c: accent),
        ].join())}${sum(adbizAmount(r.amount), 17, plusMinus(r.amount))}${ico(Icons.chevron_right, 24, aSoft)}</div>',
      rowOf([
        grow(tx(s.t('adb_kassa_total'), s: 15, c: aText)),
        sum(adbizAmount(k.total), 17, plusMinus(k.total)),
      ], style: 'padding:10px 12px;border-radius:12px;background:${cssColor(AppColors.adbTeal, 0.12)}'),
    ].join());

/// AdbizSalaryCard.
String salaryCard(AppStrings s, AdbizKassa k, AdbActions a, AdbAdminData d, {String id = '', String? company}) {
  String chip(String label, String value) => '<span class="slc" style="background:$aHigh;color:$aSoft">${esc(label)} <span style="color:$aText">${esc(value)}</span></span>';
  String row(AdbizKassaRow r) {
    final key = '$id-${r.userId}';
    final open = r.adminOpen;
    return '<div style="margin-top:8px;padding:6px 6px 12px 12px;border-radius:14px;border:1px solid $aLine">${[
      rowOf([
        grow(tx(r.name, s: 15, c: aText, n: 1)),
        iconBtn(a, 'sal-edit$key', Icons.edit_outlined, () => d.onEdit(r), size: 20, c: aTeal, label: s.t('adb_salary')),
      ]),
      '<div class="wp" style="gap:6px">${[
        chip(s.t('adb_salary_daily'), adbizAmount(r.weekday)),
        if (r.sundayBonus) ...[
          chip(s.t('adb_salary_sunday_bonus'), '+${adbizAmount(r.sunday)}'),
          chip(s.t('adb_salary_extra'), '+${adbizAmount(r.extra)}'),
        ] else
          chip(s.t('adb_sunday_short'), adbizAmount(r.sunday)),
      ].join()}</div>',
      '<div class="wp m8" style="gap:6px 8px">${[
        if (open != null) tx(s.t('adb_admin_bonus_open', {'sum': adbizAmount(open)}), s: 13, c: aIncome),
        outBtn(a, 'sal-bonus$key', s.t('adb_admin_bonus'), () => d.onBonus(r), aIncome, icon: Icons.card_giftcard_outlined, small: true),
        if (open != null) outBtn(a, 'sal-nobonus$key', s.t('adb_admin_bonus_remove'), () => d.onBonusRemove(r), red, icon: Icons.close, small: true),
      ].join()}</div>',
      rowOf([
        grow([
          tx(s.t('adb_bonus_balance'), s: 12, c: aSoft),
          tx(adbizAmount(r.bonusBalance), s: 18, b: true, c: aGold),
          tx(s.t('adb_bonus_leaves_kassa'), s: 12, c: aSoft),
        ].join()),
        outBtn(a, 'sal-pay$key', s.t('adb_bonus_pay'), r.bonusBalance > 0 ? () => d.onPay(r) : null, r.bonusBalance > 0 ? aTeal : aLine),
      ], cls: 'm10', style: 'padding:8px 8px 8px 10px;border-radius:10px;background:${cssColor(AppColors.adbGold, 0.08)}'),
      if (r.lastPayoutAmount != null)
        rowOf([
          grow(tx(
              s.t('adb_bonus_last_paid', {
                    'sum': adbizAmount(r.lastPayoutAmount!),
                    'date': r.lastPayoutAt == null ? '' : dmy(r.lastPayoutAt!.toLocal()),
                  }) +
                  (r.lastPayoutMethod == 'card' ? ' · ${s.t('adb_pay_card')}' : ''),
              s: 12.5,
              c: aSoft)),
          outBtn(a, 'sal-unpay$key', s.t('adb_bonus_unpay'), () => d.onUnpay(r), red, icon: Icons.undo, small: true),
        ], cls: 'm8'),
    ].join()}</div>';
  }

  return glass([
    _head(Icons.account_balance_wallet_outlined, s.t('adb_salaries'), chip: company),
    gap(4),
    tx(s.t('adb_salary_hint'), s: 12.5, c: aSoft),
    if (k.rows.isEmpty) '<div style="padding:8px">${tx(s.t('adb_no_workers'), s: 12.5, c: aSoft)}</div>',
    for (final r in k.rows) row(r),
  ].join());
}

/// AdbizMonthTakenCard: the total for the worker; the parts, the corrections
/// and their 🗑 only where the server gave them.
String takenCard(AppStrings s, AdbTakenView v, AdbActions a) {
  final m = v.m;
  String chip(String label, double x) =>
      '<span class="slc" style="padding:6px 10px;line-height:calc(var(--lh) + 1px);background:$aHigh;color:$aSoft">${esc(label)} <span style="font-size:calc(12.5px*var(--ts));color:$aText">${esc(adbizAmount(x))}</span></span>';
  String row(int i, AdbizTakenItem it) {
    final adjust = it.kind == 'adjust', note = adjust ? it.note ?? '' : '';
    return rowOf([
      '<div style="flex:none;width:92px">${tx(dmy(it.date), s: 13.5, c: aText)}</div>',
      grow(tx(adbizTakenWhat(s, it), s: 13.5, c: aText) + (note.isEmpty ? '' : tx(note, s: 12, c: aSoft))),
      sum(adjust && it.amount > 0 ? '+${adbizAmount(it.amount)}' : adbizAmount(it.amount), 13.5, adjust && it.amount < 0 ? red : aText),
      if (adjust && m!.canEdit && it.id != null)
        iconBtn(a, 'taken-del-$i', Icons.delete_outline, () => v.delete(it), size: 20, c: red, side: 40, label: s.t('adb_taken_delete_ask')),
    ], cls: 'top', style: 'padding:8px 0;border-top:1px solid $aLine');
  }

  return glass(p: '16px', [
    rowOf([
      grow(tx(s.t('adb_taken_title').toUpperCase(), s: 13, c: aSoft, st: 'letter-spacing:.4px')),
      iconBtn(a, 'taken-prev', Icons.chevron_left, () => v.step(-1), c: aText, side: 40),
      tx(v.title, c: aText, tag: 'span'),
      iconBtn(a, 'taken-next', Icons.chevron_right, v.atNow ? null : () => v.step(1), c: v.atNow ? aLine : aText, side: 40),
    ]),
    fitted(sum(adbizAmount(m?.total ?? 0), 34, aGold)),
    if (m != null) ...[
      if (m.adjust != null)
        '<div class="wp m10">${chip(s.t('adb_taken_daily', {'n': '${m.salaryDays}'}), m.salary)}${chip(s.t('adb_pay_cash'), m.payoutCash)}'
            '${chip(s.t('adb_pay_card'), m.payoutCard)}${chip(s.t('adb_taken_adjust'), m.adjust!)}</div>',
      if (m.owed > 0) '${gap(8)}${tx(s.t('adb_taken_owed', {'sum': adbizAmount(m.owed)}), s: 13, c: aSoft)}',
      if (m.items.isNotEmpty) gap(8),
      for (final (i, it) in m.items.indexed) row(i, it),
      if (v.add case final add?) '${gap(10)}${outBtn(a, 'taken-add', s.t('adb_taken_edit'), add, aTeal, icon: Icons.edit_note, size: 20)}'.replaceFirst('class="bt', 'class="full bt'),
    ],
  ].join());
}

/// Borclar in three pieces; the fields' own piece stays while the list changes.
List<PageBlock> debtBlocks(AppStrings s, AdbDebtsView v, AdbActions a, {String cls = ''}) {
  final outer = cssColor(AppColors.accent, 0.55);
  String debt(AdbizDebt d) => rowOf([
        grow([
          tx(d.title, s: 14.5),
          if (d.phone != null)
            '<div class="rw" style="padding:2px 0 1px;gap:8px"><button type="button" class="tap rw phl" ${a.tap('debt-call-${d.id}', () => v.call(d))}>'
                '${ico(Icons.phone, 14, blue)}${tx(adbizPhoneText(d.phone!), s: 13, c: blue, n: 1, tag: 'span')}</button>'
                '<button type="button" class="tap wal" ${a.tap('debt-chat-${d.id}', () => v.chat(d))} aria-label="${esc(s.t('adb_debt_whatsapp'))}">$_whatsApp</button></div>',
          tx([if (d.createdAt != null) dmy(d.createdAt!.toLocal()), if (v.names[d.userId] != null) v.names[d.userId]!].join(' · '), s: 12, c: soft),
        ].join()),
        sum(money(d.amount), 14, red),
        iconBtn(a, 'debt-del-${d.id}', Icons.delete_outline, () => v.delete(d), c: soft, label: s.t('adb_debt_delete')),
      ], style: 'margin-bottom:6px;padding:6px 4px 6px 10px;border-radius:10px;border:1px solid var(--ln)');
  final chosen = v.workers.where((w) => w.id == v.worker).firstOrNull;
  return [
    PageBlock(
        'debts',
        cls: cls,
        piece(first: true, outer: outer, p: '14px 14px 10px', [
          rowOf([grow(tx(s.t('adb_debts'), s: 16, b: true)), tx(s.t('adb_debts_until'), s: 12, c: soft, tag: 'span')]),
          gap(8),
          if (v.debts.isEmpty) '<div style="padding:6px 0">${tx(s.t('adb_debt_none'), s: 12, c: soft)}</div>',
          for (final d in v.debts) debt(d),
          rowOf([grow(tx(s.t('adb_debt_total'))), sum(money(adbizDebtTotal(v.debts)), 14, red)], style: 'padding:8px 10px;border-radius:10px;background:var(--alt)'),
          if (v.workers.isNotEmpty)
            '<button type="button" class="fi dns tap m10" ${a.tap('debt-worker', () {})} style="width:100%;margin-bottom:-2px;text-align:left"><span class="l1 x"${chosen == null ? ' style="color:$soft"' : ''}>'
                '${esc(chosen?.name ?? s.t('adb_debt_worker'))}</span>${ico(Icons.arrow_drop_down, 24, soft)}</button>',
        ].join())),
    PageBlock(
        'debt-in',
        piece(outer: outer, [
          field('debt-title', s.t('adb_debt_who'), dense: true, max: 120),
          gap(6),
          field('debt-phone', '77 123 45 67', dense: true, mode: 'tel', before: kAdbizPhoneCode),
          '<div class="rw m6">${grow(field('debt-amount', s.t('adb_amount'), dense: true, mode: 'decimal'))}${wide(6)}${plusBtn(a, 'debt-add', v.add, s.t('adb_debt_add'))}</div>',
        ].join())),
    PageBlock(
        'debt-end',
        piece(last: true, outer: outer, p: '0 14px 14px', [
          if (v.error != null) '${gap(6)}${tx(v.error, c: red)}',
          gap(8),
          tx(s.t('adb_debt_hint'), s: 12, c: soft),
        ].join())),
  ];
}

/// AdbizWhatsAppLogo, 24 pt.
final _whatsApp = '<svg width="24" height="24" viewBox="0 0 24 24"><circle cx="12" cy="12" r="12" fill="${cssColor(AppColors.whatsapp)}"/>'
    '<path d="M6.37 16.09A6.96 6.96 0 1 1 10.91 18.87L4.08 19.92Z" fill="none" stroke="#fff" stroke-width="1.56" stroke-linejoin="round"/></svg>${iconHtml(Icons.phone.codePoint, 8.64)}';

/// AdbizMyKassaCard.
String myKassaCard(AppStrings s, AdbizMyKassa k) => cardBox(p: '12px', [
      rowOf([ico(Icons.savings_outlined, 28, green), wide(8), tx(s.t('adb_kassa'), s: 16, b: true)]),
      rowOf([
        grow(tx(s.t('adb_kassa_now'), s: 16, b: true)),
        sum(adbizAmount(k.amount), 22, plusMinus(k.amount)),
      ], cls: 'm10', style: 'padding:13.6px 15.6px;border-radius:12px;background:${cssColor(AppColors.online, 0.12)};box-shadow:inset 0 0 0 1.6px $green'),
    ].join());

/// AdbizMyAccountCard: the photo, the name, the Baş admin's bonus, the account.
String myAccountCard(AppStrings s, AdbAccountView v, AdbActions a) {
  final f = ImageFraming.of(v.photo);
  final photo = avatarHtml(
    url: v.photo,
    lightUrl: v.photo == null ? null : avatarLightUrl(v.photo!, (30 * 6 * f.z).round().clamp(1, 1600)),
    initials: v.initials,
    radius: 30,
    ax: f.ax,
    ay: f.ay,
    z: f.z,
  );
  return '<div style="padding:18.4px 2.4px 16.4px 16.4px;border-radius:18px;background:var(--card);box-shadow:inset 0 0 0 2.4px $green">${[
    rowOf([
      '<div style="position:relative;flex:none;line-height:0">$photo<button type="button" class="cam${v.changePhoto == null ? '' : ' tap'}" '
          '${v.changePhoto == null ? 'disabled' : a.tap('my-photo', v.changePhoto!)} aria-label="${esc(s.t('profile_change_photo'))}">'
          '${v.uploading ? '<i class="spn" style="width:15px;height:15px"></i>' : ico(Icons.photo_camera_outlined, 16)}</button></div>',
      wide(12),
      grow('<div style="padding-right:14px">${tx(v.name.toUpperCase(), s: 20, n: 2, st: 'letter-spacing:1px')}</div>'),
    ]),
    if (v.bonus case final bonus?) '<div style="margin:10px -2.4px 4px 0;display:flex;justify-content:flex-end">${_ribbon(s, adbizAmount(bonus), v.take, a)}</div>' else gap(12),
    '<div style="padding-right:14px">${tx(s.t('adb_day_warning'), s: 13.5, c: soft)}'
        '<div class="rw tap m10" ${a.tap('account', v.open)} style="padding:1.4px 1.4px 1.4px 11.4px;border-radius:14px;box-shadow:inset 0 0 0 1.4px $green">'
        '${ico(Icons.account_balance_wallet_outlined, 20, aGold)}${wide(8)}${grow(tx(s.t('adb_bonus_balance'), s: 14.5, b: true, n: 1))}'
        '<div style="flex:none;display:grid;place-items:center;min-height:52px;padding:0 13.4px;border-radius:14px;box-shadow:inset 0 0 0 1.4px $green">${sum(adbizNumText(v.total), 22, green)}</div>'
        '${ico(Icons.chevron_right, 24)}</div></div>',
  ].join()}</div>';
}

/// AdbizBonusRibbon: the owner's own shapes, the three texts over them.
String _ribbon(AppStrings s, String amount, VoidCallback? take, AdbActions a) {
  const k = 157 / AdbizBonusRibbon.kW;
  String n(double v) => (v * k).toStringAsFixed(3);
  String shape(String name, Color c) => '<path fill-rule="evenodd" fill="${cssColor(c)}" d="${adbizBonusPaths[name]}"/>';
  String text(String v, double cap, String side) =>
      '<div class="ft $side" data-fit=""><span style="font-size:calc(${n(cap / 0.716)}px*var(--ts));line-height:1;font-weight:700;color:#fff;letter-spacing:.25px">${esc(v)}</span></div>';
  String at(double l, double t, double r, double b, String html, {String tag = 'div', String attr = '', String p = '0'}) =>
      '<$tag $attr style="position:absolute;left:${n(l)}px;top:${n(t)}px;width:${n(r - l)}px;height:${n(b - t)}px;padding:$p;display:flex;flex-direction:column;justify-content:center;align-items:stretch">$html</$tag>';
  return '<div style="position:relative;flex:none;width:157px;height:${n(AdbizBonusRibbon.kH)}px">'
      '<svg style="position:absolute;inset:0;width:100%;height:100%;overflow:visible" viewBox="12640 8720 7852 4200">'
      '${shape('frame', AppColors.adbBonusGreen)}${shape('inner', AppColors.adbBonusBox)}${shape('giftBody', AppColors.adbBonusGift)}'
      '${shape('giftLines', AppColors.adbBonusText)}${shape('pill', AppColors.adbBonusGreen)}${shape('buttonFrame', AppColors.adbBonusGreen)}'
      '${shape('buttonInner', AppColors.adbBonusBox)}</svg>'
      '${at(454, 2700, 2980, 3420, text(s.t('adb_bonus_word'), 537, 'ctr'))}'
      '${at(1736, 900, 7338, 2920, text(amount, 651, 'right'), p: '0 0 0 ${n(2300)}px')}'
      '${at(3543, 3403, 7382, 4193, text(s.t('adb_bonus_take'), 332, 'ctr'), tag: 'button', attr: take == null ? 'type="button" disabled' : 'type="button" class="tap" ${a.tap('bonus-take', take)}', p: '0 ${n(300)}px')}'
      '</div>';
}

/// The look of these pages, over workCss.
const adbizCss = '''
.adb .nw{flex:none;white-space:nowrap;line-height:var(--lh)}.adb .ft .nw{display:block}
.adb .ib{flex:none;width:max(var(--ib),calc(var(--is)*var(--ts) + 16px));height:max(var(--ib),calc(var(--is)*var(--ts) + 16px));display:grid;place-items:center}
.adb .sml{min-height:calc(40px + 4px*var(--dn))!important}
.adb .cch{flex:none;max-width:150px;padding:3px 9px;border-radius:20px;border:1px solid;font-size:calc(12.5px*var(--ts));line-height:var(--lh)}
.adb .slc{padding:5px 8px;border-radius:10px;font-size:calc(12px*var(--ts));line-height:var(--lh)}.adb .slc span{line-height:inherit}
.adb .ft.ctr{display:flex;justify-content:center}.adb .ft.ctr>span{flex:none;transform-origin:50% 50%}
.adb .pcx{display:flow-root;border:0 solid var(--pc);border-width:0 1px}.adb .pcxt{border-top-width:1px;border-radius:16px 16px 0 0}.adb .pcxb{border-bottom-width:1px;border-radius:0 0 16px 16px}
.adb .fi{display:flex;align-items:center;height:max(56px,calc(24px*var(--ts) + 32px + 4px*max(0,var(--dn))));padding:0 12px 0 16px;border-radius:12px;background:var(--hero);box-shadow:inset 0 0 0 1px var(--ln);font-size:calc(16px*var(--ts));letter-spacing:.5px;color:var(--tx)}.adb .fi:has(b){padding-left:12px}
.adb .fi.dns{height:max(48px,calc(24px*var(--ts) + 24px + 4px*max(0,var(--dn))))}.adb .fi.fic0{padding-left:14px}.adb .fic0>.ic{margin-right:14px}
.adb .fi:focus-within{box-shadow:inset 0 0 0 1.5px var(--ac)}.adb .fi b{flex:none;margin-right:8px;font-weight:400;font-size:calc(15px*var(--ts))}
.adb .fi input{flex:1 1 0;min-width:0;width:0;height:100%;padding:0;border:0;outline:0;background:none;color:inherit;font:inherit;letter-spacing:inherit;border-radius:0;-webkit-appearance:none;appearance:none;-webkit-user-select:text;user-select:text;caret-color:var(--ac)}
.adb .fi input::placeholder{color:var(--soft);opacity:1}
.adb .plb{--s:max(40px,calc(24px*var(--ts) + 16px));flex:none;width:max(48px,var(--s));height:max(48px,var(--s));display:grid;place-items:center}.adb .plb u{width:var(--s);height:var(--s);border-radius:50%;display:grid;place-items:center;text-decoration:none;background:var(--af);color:#fff}
.adb .plb:disabled u{background:var(--tx12);color:var(--tx38)}
.adb .phl{gap:4px;padding:3px 0;min-width:0;flex:0 1 auto}.adb .wal{flex:none;position:relative;width:24px;height:24px;color:#fff}.adb .wal svg{display:block}.adb .wal .ic{position:absolute;inset:0;display:grid;place-items:center}
.adb .cam{position:absolute;right:-4px;bottom:-2px;padding:5px;border-radius:50%;background:var(--card)}
.adb .spn{display:block;border-radius:50%;border:2px solid transparent;border-top-color:currentColor;border-right-color:currentColor;animation:blpspin 1s linear infinite}
.adb .asw{flex:none;width:60px;height:48px;display:grid;place-items:center}.adb .asw i{position:relative;display:block;width:52px;height:32px;border-radius:16px;background:var(--swo);box-shadow:inset 0 0 0 2px var(--swb)}
.adb .asw i::after{content:'';position:absolute;top:8px;left:8px;width:16px;height:16px;border-radius:50%;background:var(--swb)}
.adb .asw.on i{background:var(--swt);box-shadow:none}.adb .asw.on i::after{top:4px;left:24px;width:24px;height:24px;background:#fff}
.adb .dbl{white-space:pre-wrap}.adb .dl{display:flex;align-items:center;min-height:calc(48px + 4px*var(--dn));padding:0 24px 0 16px}.adb .dl.two2{padding:8px 24px 8px 16px;min-height:calc(64px + 4px*var(--dn))}
.adb .prd{display:flex;padding:3px;border-radius:30px}.adb .prd button{flex:1 1 0;min-width:0;height:44px;border-radius:26px;font-size:calc(16px*var(--ts))!important}
.adb .ck2{display:inline-flex;align-items:center;padding:4px 6px;border-radius:8px;line-height:var(--lh)}.adb .ck2.cmp2{padding:4px 2px}
.adb .ck2 u{flex:none;width:24px;height:24px;display:grid;place-items:center;text-decoration:none}.adb .ck2 u i{width:18px;height:18px;border-radius:2px;box-shadow:inset 0 0 0 2px var(--iv)}
.adb .ck2.on u i{background:var(--bl);box-shadow:none;-webkit-mask:none}.adb .ck2 u svg{display:block}
.adb .bar{position:relative;height:44px}.adb .bcp{position:absolute;left:0;right:22px;top:13px;height:18px;border-radius:9px}.adb .bwy{position:absolute;left:3px;right:25px;top:16px;height:12px}
.adb .bfl{position:absolute;inset:0;background:linear-gradient(90deg,var(--h0),var(--h1) 15%,var(--h2) 30%,var(--h3) 48%,var(--h4));clip-path:inset(0 calc(100% - max(12px,var(--v))) 0 0 round 6px);animation:adbfill .9s cubic-bezier(.215,.61,.355,1)}
.adb .bgl{position:absolute;inset:0;filter:blur(7px)}.adb .bgl .bfl{inset:-2px}
@keyframes adbfill{from{clip-path:inset(0 calc(100% - max(12px,var(--v0))) 0 0 round 6px)}}
.adb .btp{position:absolute;top:6px;left:var(--v);width:0;height:0;animation:adbtip .9s cubic-bezier(.215,.61,.355,1)}@keyframes adbtip{from{left:var(--v0)}}
.adb .btp i{position:absolute;left:-20px;top:-20px;width:40px;height:40px;animation:adbtw 1.1s ease-in-out infinite alternate}
.adb .btp .hal{border-radius:50%;background:radial-gradient(circle,var(--tip) 20%,transparent 68%)}
.adb .btp .ray{background:linear-gradient(var(--cor),var(--cor)) center/40px 1.6px no-repeat,linear-gradient(var(--cor),var(--cor)) center/1.6px 40px no-repeat,radial-gradient(circle,var(--cor) 3.4px,transparent 4.2px)}
@keyframes adbtw{from{transform:scale(.62);opacity:.72}}
.adb .str{position:absolute;right:0;top:0;width:44px;height:44px;border-radius:50%;display:grid;place-items:center;background:var(--trk);box-shadow:inset 0 0 0 2.5px var(--stc)}
.adb .str::before{content:'';position:absolute;inset:0;border-radius:50%;box-shadow:0 0 24px 2.5px var(--stg);animation:adbgl 1.1s ease-in-out infinite alternate}@keyframes adbgl{from{opacity:.3}}
.adb .str .ic{animation:adbst 1.1s ease-in-out infinite alternate;transform:scale(1.08)}@keyframes adbst{from{transform:scale(.88);opacity:.7}}
.adb .lit .str::before,.adb .lit .str .ic{animation:none}
.cmpn.adb{background:var(--grd)}
@media (prefers-reduced-motion:reduce){.adb .btp i,.adb .str::before,.adb .str .ic,.adb .bfl,.adb .btp{animation:none}}
''';
