// UTEP Reklam — ad business management (owner, 10.11.2026, SQL 0110).
// Plain data + the small sums the screens show; the server is the only
// source of the numbers (days, jobs, targets, expenses).

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
double? _dn(Object? v) => v == null ? null : _d(v);
DateTime? _t(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
DateTime _date(Object? v) {
  final p = DateTime.tryParse('$v');
  return p == null ? DateTime(2000) : DateTime(p.year, p.month, p.day);
}

/// What Profil shows (adbiz_me): null = the module is off for this account.
class AdbizMe {
  final bool chief;
  final String? companyId, companyName, role;
  final bool managesStaff;
  final double dailyTarget;
  const AdbizMe({
    this.chief = false,
    this.companyId,
    this.companyName,
    this.role,
    this.managesStaff = false,
    this.dailyTarget = 0,
  });

  factory AdbizMe.fromJson(Map<String, dynamic> j) => AdbizMe(
        chief: j['chief'] == true,
        companyId: j['company_id'] as String?,
        companyName: j['company_name'] as String?,
        role: j['role'] as String?,
        managesStaff: j['manages_staff'] == true,
        dailyTarget: _d(j['daily_target']),
      );

  bool get isMember => companyId != null;
  bool get isOwner => isMember && role == 'owner';
  bool get isWorker => isMember && role == 'worker';
}

class AdbizCompany {
  final String id, name;
  final double dailyTarget;
  final bool ownerManagesStaff, isActive;

  /// The owner's words (0113): the caption shown instead of "Hədəfə qalan"
  /// and the task for every worker; null = none.
  final String? targetLabel, taskNote;

  /// The workers see the target, the bar and "Mənfi" (0113; on by default).
  final bool showTarget;

  /// SQL 0113 is run: the card tick, the words and the switch work.
  final bool v113;

  /// The owner's day-result messages (0114): below the target / at or over
  /// it; {qalan}, {gəlir}, {hədəf} become the day's numbers. null = the
  /// app's own words.
  final String? resultMissText, resultHitText;

  /// SQL 0114 is run: the result messages can be written.
  final bool v114;
  const AdbizCompany({
    required this.id,
    required this.name,
    this.dailyTarget = 0,
    this.ownerManagesStaff = false,
    this.isActive = true,
    this.targetLabel,
    this.taskNote,
    this.showTarget = true,
    this.v113 = false,
    this.resultMissText,
    this.resultHitText,
    this.v114 = false,
  });

  factory AdbizCompany.fromJson(Map<String, dynamic> j) => AdbizCompany(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? '',
        dailyTarget: _d(j['daily_target']),
        ownerManagesStaff: j['owner_manages_staff'] == true,
        isActive: j['is_active'] != false,
        targetLabel: _txt(j['target_label']),
        taskNote: _txt(j['task_note']),
        showTarget: j['show_target'] != false,
        v113: j.containsKey('show_target'),
        resultMissText: _txt(j['result_miss_text']),
        resultHitText: _txt(j['result_hit_text']),
        v114: j.containsKey('result_miss_text'),
      );
}

String? _txt(Object? v) {
  final t = '${v ?? ''}'.trim();
  return t.isEmpty ? null : t;
}

class AdbizDay {
  final String id, companyId, userId, status;
  final DateTime workDate;
  final double target;
  final DateTime? openedAt, closedAt;

  /// Who closed it; null on a closed day = closed automatically after 23:59
  /// (0112).
  final String? closedBy;
  const AdbizDay({
    required this.id,
    required this.companyId,
    required this.userId,
    required this.workDate,
    this.status = 'open',
    this.target = 0,
    this.openedAt,
    this.closedAt,
    this.closedBy,
  });

  factory AdbizDay.fromJson(Map<String, dynamic> j) => AdbizDay(
        id: j['id'] as String,
        companyId: j['company_id'] as String,
        userId: j['user_id'] as String,
        workDate: _date(j['work_date']),
        status: (j['status'] as String?) ?? 'open',
        target: _d(j['target']),
        openedAt: _t(j['opened_at']),
        closedAt: _t(j['closed_at']),
        closedBy: j['closed_by'] as String?,
      );

  bool get isOpen => status == 'open';

  /// Open for work on [today]: an open day of an earlier date counts as
  /// closed — every day ends at 23:59 Baku (owner, 10.11.2026, 0112).
  bool openOn(DateTime today) => isOpen && !workDate.isBefore(today);

  /// Closed by nobody = closed automatically after 23:59.
  bool closedAutomatically(DateTime today) => (!isOpen && closedBy == null) || (isOpen && workDate.isBefore(today));
}

class AdbizEntry {
  final String id, dayId, title;
  final double amount;
  final DateTime? createdAt;

  /// Paid by card (the tick, 0113); false = cash.
  final bool paidCard;

  /// The worker's own price fix (0132): the first price and his note
  /// (Qeyd); null = never changed by the worker.
  final double? fixedFrom;
  final String? fixNote;
  const AdbizEntry(
      {required this.id,
      required this.dayId,
      required this.title,
      required this.amount,
      this.createdAt,
      this.paidCard = false,
      this.fixedFrom,
      this.fixNote});

  factory AdbizEntry.fromJson(Map<String, dynamic> j) => AdbizEntry(
        id: j['id'] as String,
        dayId: j['day_id'] as String,
        title: (j['title'] as String?) ?? '',
        amount: _d(j['amount']),
        createdAt: _t(j['created_at']),
        paidCard: j['paid_card'] == true,
        fixedFrom: j['fixed_from'] == null ? null : _d(j['fixed_from']),
        fixNote: (j['fix_note'] as String?)?.trim().isEmpty ?? true ? null : (j['fix_note'] as String).trim(),
      );

  /// Changed by the worker (0132).
  bool get isFixed => fixedFrom != null && fixedFrom != amount;
}

/// The jobs in ONE fixed order whatever source sent them (owner, 20.11.2026:
/// "qiymət ardıcıllığı yer dəyişir … sabit et"): written first → last; the
/// same moment → by id. The screen shows them newest on top.
List<AdbizEntry> adbizSortEntries(Iterable<AdbizEntry> list) {
  final out = list.toList();
  out.sort((a, b) {
    final ta = a.createdAt, tb = b.createdAt;
    if (ta != null && tb != null && ta != tb) return ta.compareTo(tb);
    if (ta == null && tb != null) return 1;
    if (ta != null && tb == null) return -1;
    return a.id.compareTo(b.id);
  });
  return out;
}

/// The server's list plus the jobs this device has just saved but the list
/// has not brought yet (a late / lost realtime message never hides them);
/// one row per id, in the fixed order.
List<AdbizEntry> adbizMergeEntries(List<AdbizEntry> server, Iterable<AdbizEntry> justSaved) {
  final ids = {for (final e in server) e.id};
  return adbizSortEntries([...server, for (final e in justSaved) if (!ids.contains(e.id)) e]);
}

/// The same job (name and amount) already written in the last [within]
/// (owner, 20.11.2026: the worker wrote it twice) — asked before adding.
AdbizEntry? adbizRecentTwin(List<AdbizEntry> list, String title, double amount, DateTime now,
    {Duration within = const Duration(minutes: 10)}) {
  // Case and the Azerbaijani I / ı / İ do not matter.
  String key(String v) => v.trim().replaceAll(RegExp(r'\s+'), ' ').replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll('ı', 'i');
  final t = key(title);
  for (final e in list.reversed) {
    final at = e.createdAt;
    if (at == null || now.difference(at).abs() > within) continue;
    if (key(e.title) == t && (e.amount - amount).abs() < 0.005) return e;
  }
  return null;
}

/// The money of the jobs paid by card.
double cardTotal(Iterable<AdbizEntry> entries) =>
    (entries.where((e) => e.paidCard).fold<double>(0, (s, e) => s + e.amount) * 100).roundToDouble() / 100;

class AdbizExpense {
  final String id, title;
  final DateTime spentOn;
  final double amount;

  /// A worker's day expense (rasxod, 0111): its day and worker; null = a
  /// company expense the owner wrote.
  final String? dayId, userId;
  final DateTime? createdAt;
  const AdbizExpense({
    required this.id,
    required this.title,
    required this.spentOn,
    required this.amount,
    this.dayId,
    this.userId,
    this.createdAt,
  });

  factory AdbizExpense.fromJson(Map<String, dynamic> j) => AdbizExpense(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        spentOn: _date(j['spent_on']),
        amount: _d(j['amount']),
        dayId: j['day_id'] as String?,
        userId: j['user_id'] as String?,
        createdAt: _t(j['created_at']),
      );
}

class AdbizWorkerSum {
  final String userId, name, role;
  final bool isActive;
  final double total, card;
  final int days;
  final double? personalTarget;

  /// The owner's task for this worker (0113).
  final String? taskNote;
  const AdbizWorkerSum({
    required this.userId,
    required this.name,
    required this.role,
    this.isActive = true,
    this.total = 0,
    this.card = 0,
    this.days = 0,
    this.personalTarget,
    this.taskNote,
  });

  factory AdbizWorkerSum.fromJson(Map<String, dynamic> j) => AdbizWorkerSum(
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'worker',
        isActive: j['is_active'] != false,
        total: _d(j['total']),
        card: _d(j['card']),
        taskNote: _txt(j['task_note']),
        days: (j['days'] as num?)?.toInt() ?? 0,
        personalTarget: _dn(j['personal_target']),
      );
}

class AdbizReport {
  final double income, expenses, net;

  /// Jobs paid by card / in cash (0113; before it everything counts as cash).
  final double card;
  double get cash => income - card;
  final int daysOpen, daysClosed;
  final List<AdbizWorkerSum> workers;
  final List<(DateTime, double)> byDay;
  const AdbizReport({
    this.income = 0,
    this.expenses = 0,
    this.net = 0,
    this.card = 0,
    this.daysOpen = 0,
    this.daysClosed = 0,
    this.workers = const [],
    this.byDay = const [],
  });

  factory AdbizReport.fromJson(Map<String, dynamic> j) => AdbizReport(
        income: _d(j['income']),
        expenses: _d(j['expenses']),
        net: _d(j['net']),
        card: _d(j['card']),
        daysOpen: (j['days_open'] as num?)?.toInt() ?? 0,
        daysClosed: (j['days_closed'] as num?)?.toInt() ?? 0,
        workers: [
          for (final w in (j['workers'] as List? ?? const [])) AdbizWorkerSum.fromJson(Map<String, dynamic>.from(w as Map)),
        ],
        byDay: [
          for (final d in (j['by_day'] as List? ?? const []))
            (_date((d as Map)['date']), _d(d['income'])),
        ],
      );
}

class AdbizUserHit {
  final String id, name;
  final String? email, phone, companyId, companyName, role;
  final bool? isActive;
  const AdbizUserHit({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.companyId,
    this.companyName,
    this.role,
    this.isActive,
  });

  factory AdbizUserHit.fromJson(Map<String, dynamic> j) => AdbizUserHit(
        id: j['id'] as String,
        name: (j['full_name'] as String?) ?? '',
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        companyId: j['company_id'] as String?,
        companyName: j['company_name'] as String?,
        role: j['role'] as String?,
        isActive: j['is_active'] as bool?,
      );
}

/// The day's numbers (owner, 10.11.2026): collected = the sum of the jobs;
/// spent = the day's expenses (rasxod, 0111); the day's money left (net) =
/// collected − spent; what is left to the target and the bar follow the
/// money left (120 − 30 = 90 → 145 to 235, 38.3 %). Remaining never below
/// 0; the target only motivates — more is fine (no upper limit).
class DayProgress {
  final double collected, target, spent;
  const DayProgress(this.collected, this.target, [this.spent = 0]);

  factory DayProgress.of(Iterable<AdbizEntry> entries, double target, [Iterable<AdbizExpense> expenses = const []]) =>
      DayProgress(
        entries.fold<double>(0, (s, e) => s + e.amount),
        target,
        expenses.fold<double>(0, (s, e) => s + e.amount),
      );

  double get net => _r2(collected - spent);
  double get remaining => (target - net) > 0 ? _r2(target - net) : 0;
  double get bar => target <= 0 ? (net > 0 ? 1 : 0) : (net / target).clamp(0, 1).toDouble();

  /// Percent of the target, one decimal (38.3); never below 0.
  double get percentExact => target <= 0 || net <= 0 ? 0 : (net / target * 1000).round() / 10;
  int get percent => percentExact.round();
  String get percentLabel {
    final v = percentExact;
    return v == v.roundToDouble() ? '${v.toInt()}%' : '${v.toStringAsFixed(1)}%';
  }

  bool get reached => target > 0 && net >= target;

  static double _r2(double v) => (v * 100).roundToDouble() / 100;
}

/// One month / year card (0115): the net income and the closed days'
/// minus / plus against their own targets.
class AdbizPeriodSum {
  final int key;
  final double net, gap;

  /// The old account carried over (0116): this month has old figures, and
  /// what they are (already inside [net] / [gap]).
  final bool imported;
  final double impNet, impGap;

  /// The month's target (0133); null = the old way (days' gaps).
  final double? target;
  const AdbizPeriodSum(this.key, this.net, this.gap, {this.imported = false, this.impNet = 0, this.impGap = 0, this.target});

  factory AdbizPeriodSum.fromJson(Map<String, dynamic> j) => AdbizPeriodSum((j['key'] as num).toInt(), _d(j['net']), _d(j['gap']),
      imported: j['imported'] == true, impNet: _d(j['imp_net']), impGap: _d(j['imp_gap']), target: j['target'] == null ? null : _d(j['target']));
}

/// The worker's own month (0133, owner 21.11.2026): the monthly target the
/// Baş admin set, what he collected (jobs − his rasxod, + the old account
/// when he is the month's only worker) and the "Ümumi mənfi" = collected −
/// target (≥ 0 = the month's target reached). [target] null = no monthly
/// target for that month (nothing shown).
class AdbizMonth {
  final DateTime month;
  final double? target;
  final double collected;
  final int days;
  const AdbizMonth({required this.month, this.target, this.collected = 0, this.days = 0});

  factory AdbizMonth.fromJson(Map<String, dynamic> j) => AdbizMonth(
        month: DateTime.tryParse('${j['month']}') ?? DateTime.now(),
        target: j['target'] == null ? null : _d(j['target']),
        collected: _d(j['collected']),
        days: (j['days'] as num?)?.toInt() ?? 0,
      );

  /// collected − target (negative = still in the minus).
  double get gap => target == null ? 0 : ((collected - target!) * 100).roundToDouble() / 100;
  bool get reached => target != null && gap >= 0;

  /// 0…1 of the target (for the still bar).
  double get share => target == null || target! <= 0 ? 0 : (collected / target!).clamp(0, 1).toDouble();
}

/// "−3 615" / "+230" / "0": a signed whole-or-cents amount with a real minus.
String adbizSigned(double v) {
  final a = v.abs();
  final n = a == a.roundToDouble() ? a.toInt().toString() : a.toStringAsFixed(2);
  final g = n.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');
  if (v < 0) return '−$g';
  if (v > 0) return '+$g';
  return g;
}

/// A typed signed amount: "-215", "11", "−4693", "5 784,50" → the number;
/// null when it is not one.
double? parseSigned(String s) {
  final t = s.trim().replaceAll('−', '-').replaceAll(RegExp(r'[^0-9,.\-]'), '').replaceAll(',', '.');
  if (t.isEmpty || t == '-') return null;
  final v = double.tryParse(t);
  return v == null ? null : (v * 100).roundToDouble() / 100;
}

/// The cards of one year: its 12 months and every year with work.
class AdbizPeriods {
  final List<AdbizPeriodSum> months, years;
  const AdbizPeriods({this.months = const [], this.years = const []});

  factory AdbizPeriods.fromJson(Map<String, dynamic> j) => AdbizPeriods(
        months: [for (final m in (j['months'] as List? ?? const [])) AdbizPeriodSum.fromJson(Map<String, dynamic>.from(m as Map))],
        years: [for (final y in (j['years'] as List? ?? const [])) AdbizPeriodSum.fromJson(Map<String, dynamic>.from(y as Map))],
      );
}

/// The owner panel's chosen view, kept on the device (owner, 21.11.2026:
/// "proqramı açıb hansını seçdimsə o qalsın"): "month|2026-11-01".
String adbizViewEncode(AdbizPeriod p, DateTime d) =>
    '${p.name}|${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Back from the device; null = nothing / broken (the default view).
(AdbizPeriod, DateTime)? adbizViewDecode(String? v) {
  if (v == null) return null;
  final parts = v.split('|');
  if (parts.length != 2) return null;
  final p = AdbizPeriod.values.where((x) => x.name == parts[0]).firstOrNull;
  final d = DateTime.tryParse(parts[1]);
  if (p == null || d == null) return null;
  return (p, DateTime(d.year, d.month, d.day));
}

/// Day / month / year of a date — the owner's report periods.
enum AdbizPeriod { day, month, year }

(DateTime, DateTime) periodRange(AdbizPeriod p, DateTime d) => switch (p) {
      AdbizPeriod.day => (DateTime(d.year, d.month, d.day), DateTime(d.year, d.month, d.day)),
      AdbizPeriod.month => (DateTime(d.year, d.month, 1), DateTime(d.year, d.month + 1, 0)),
      AdbizPeriod.year => (DateTime(d.year, 1, 1), DateTime(d.year, 12, 31)),
    };

/// The work day follows Baku (UTC+4, no summer time), like the server.
DateTime bakuToday([DateTime? now]) {
  final b = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 4));
  return DateTime(b.year, b.month, b.day);
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A typed amount: "20", "20,5", "20.50", "20 AZN" → 20.5; null when not a
/// positive number.
double? parseAmount(String s) {
  final t = s.replaceAll(RegExp(r'[^0-9,.]'), '').replaceAll(',', '.');
  final v = double.tryParse(t);
  return v == null || v <= 0 ? null : (v * 100).roundToDouble() / 100;
}

/// Borclar (0141, owner 03.12.2026): one open debt in a worker's notebook,
/// shown until it is deleted (= paid); the open total is added to Ümumi mənfi.
class AdbizDebt {
  final String id, companyId, userId, title;
  final double amount;
  final DateTime? createdAt;

  /// The debtor's number (0142: required for a new debt, +digits); debts
  /// added before 0142 have none.
  final String? phone;
  const AdbizDebt(
      {required this.id,
      required this.companyId,
      required this.userId,
      required this.title,
      required this.amount,
      this.createdAt,
      this.phone});

  factory AdbizDebt.fromJson(Map<String, dynamic> j) => AdbizDebt(
        id: j['id'] as String,
        companyId: j['company_id'] as String,
        userId: j['user_id'] as String,
        title: (j['title'] as String?) ?? '',
        amount: _d(j['amount']),
        createdAt: _t(j['created_at']),
        phone: ((j['phone'] as String?) ?? '').trim().isEmpty ? null : (j['phone'] as String).trim(),
      );

  /// Only the open ones (a deleted debt stays in the table).
  static List<AdbizDebt> openOf(List<Map<String, dynamic>> rows) => [
        for (final r in rows)
          if (r['deleted_at'] == null) AdbizDebt.fromJson(r)
      ]..sort((a, b) => (a.createdAt ?? DateTime(2000)).compareTo(b.createdAt ?? DateTime(2000)));
}

/// The debt form's phone (owner, 03.12.2026: "+994 toxunulmaz olsun.
/// Yapışdır edəndə avtomatik düzənlənsin"): "+994" stands fixed in front of
/// the field, the field holds only the 9 local digits written as WhatsApp
/// writes them ("77 107 89 27"). Whatever is typed or pasted — "+994 77 107
/// 89 27", "994771078927", "00994…", "077 107 89 27" — becomes those digits.
const kAdbizPhoneCode = '+994';
const kAdbizLocalDigits = 9;

/// The local digits (at most 9) in [raw].
String adbizLocalPhone(String raw) {
  // "77 1+994 77 107 89 27" (a paste after a few typed digits): the number
  // after the last "+" is the whole one.
  final plus = raw.lastIndexOf('+');
  if (plus > 0) raw = raw.substring(plus);
  final intl = raw.trimLeft().startsWith('+') || raw.trimLeft().startsWith('00');
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if ((intl || d.length > kAdbizLocalDigits) && d.startsWith('994')) d = d.substring(3);
  d = d.replaceFirst(RegExp(r'^0+'), '');
  return d.length > kAdbizLocalDigits ? d.substring(0, kAdbizLocalDigits) : d;
}

/// "771078927" → "77 107 89 27" (as WhatsApp shows it); shorter = as far as
/// it goes.
String adbizLocalPhoneText(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i == 2 || i == 5 || i == 7) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

/// The number sent to the server (+994 and the 9 digits); null = not full.
String? adbizDebtPhone(String raw) {
  final d = adbizLocalPhone(raw);
  return d.length == kAdbizLocalDigits ? '$kAdbizPhoneCode$d' : null;
}

/// The open debts' total.
double adbizDebtTotal(Iterable<AdbizDebt> debts) =>
    (debts.fold<double>(0, (s, d) => s + d.amount) * 100).roundToDouble() / 100;


/// Kassa (0144, owner 04.12.2026): one worker's cash since the day after his
/// last "Kassa bağlandı" — cash jobs (not by card) − his rasxod − his salary
/// (20 AZN a weekday, 10 AZN on Sunday unless the Baş admin changed it).
/// Shown only on the owner's panel.
class AdbizKassaRow {
  final String userId, name;
  final DateTime? from;
  final double cash, expenses, salary, amount, weekday, sunday;
  /// Salary of closed days the worker did not take (0149, "Yığılmış maaş").
  final double owed;
  final int owedDays;
  /// "Hər gün əlavə" and the account (0150; 0 / false before it is run).
  final double extra, bonusBalance;
  /// "Ödənildi" also pays [owed] (0162); false before it is run.
  final bool salaryPay;
  /// The part of the last payout that was piled-up daily pay (0162).
  final double lastPayoutSalary;
  /// The Baş admin's bonus set and not taken yet (0151); null = none.
  final double? adminOpen;
  /// The rate is the 0150 kind: Sunday pays the weekday amount, [sunday] is a bonus.
  final bool sundayBonus;
  /// The last "Ödənildi" not taken back (0153, "Geri qaytar"); null = none.
  final double? lastPayoutAmount;
  final DateTime? lastPayoutAt;
  /// How the last payout was paid (0156): 'cash' (from the kassa) or 'card'.
  final String? lastPayoutMethod;
  const AdbizKassaRow(
      {required this.userId,
      required this.name,
      this.from,
      required this.cash,
      required this.expenses,
      required this.salary,
      required this.amount,
      required this.weekday,
      required this.sunday,
      this.owed = 0,
      this.owedDays = 0,
      this.extra = 0,
      this.bonusBalance = 0,
      this.adminOpen,
      this.sundayBonus = false,
      this.lastPayoutAmount,
      this.lastPayoutAt,
      this.lastPayoutMethod,
      this.salaryPay = false,
      this.lastPayoutSalary = 0});

  /// The piled-up daily pay "Ödənildi" settles, and all it can pay — the same
  /// "Hesabda yığılıb" the worker sees.
  double get payableSalary => salaryPay ? owed : 0;
  double get payable => ((bonusBalance + payableSalary) * 100).roundToDouble() / 100;

  factory AdbizKassaRow.fromJson(Map<String, dynamic> j) => AdbizKassaRow(
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? '',
        from: _t(j['from']),
        cash: _d(j['cash']),
        expenses: _d(j['expenses']),
        salary: _d(j['salary']),
        amount: _d(j['amount']),
        weekday: _d(j['weekday']),
        sunday: _d(j['sunday']),
        owed: _d(j['owed']),
        owedDays: _d(j['owed_days']).round(),
        extra: _d(j['extra']),
        bonusBalance: _d(j['bonus_balance']),
        adminOpen: j['admin_open'] == null ? null : _d(j['admin_open']),
        sundayBonus: j['sunday_bonus'] == true,
        lastPayoutAmount: j['last_payout'] is Map ? _d((j['last_payout'] as Map)['amount']) : null,
        lastPayoutAt: j['last_payout'] is Map ? _t((j['last_payout'] as Map)['paid_at']) : null,
        lastPayoutMethod: j['last_payout'] is Map ? (j['last_payout'] as Map)['method'] as String? : null,
        salaryPay: j['salary_pay'] == true,
        lastPayoutSalary: j['last_payout'] is Map ? _d((j['last_payout'] as Map)['salary']) : 0,
      );
}

/// One day's addition to the worker's account (0150).
class AdbizBonusDay {
  final DateTime date;
  final double extra, sunday;
  const AdbizBonusDay({required this.date, required this.extra, required this.sunday});
  double get total => extra + sunday;
}

/// "Hesabda yığılıb" (owner, 05.12.2026, 0150): every opened day adds
/// "Hər gün əlavə" (+ the Sunday bonus on a Sunday); it stays in the kassa
/// until the Baş admin presses "Ödənildi". The daily pay stays the worker's
/// choice.
class AdbizBonus {
  final double balance, weekday, sunday, extra, salaryToday;
  final bool sundayBonus, salaryTaken;
  final List<AdbizBonusDay> days;
  final double? lastPaidAmount;
  final DateTime? lastPaidAt;
  /// The Baş admin's bonus (0151): set and not taken (null = none) / taken, in the account.
  final double? adminOpen;
  final double adminTaken;
  /// Days an admin opened for the worker (0153): they add nothing; sent only
  /// to the owner / Baş admin, never to the worker himself.
  final List<DateTime> adminDays;
  const AdbizBonus(
      {required this.balance,
      required this.weekday,
      required this.sunday,
      required this.extra,
      required this.salaryToday,
      required this.sundayBonus,
      required this.salaryTaken,
      required this.days,
      this.lastPaidAmount,
      this.lastPaidAt,
      this.adminOpen,
      this.adminTaken = 0,
      this.adminDays = const []});

  factory AdbizBonus.fromJson(Map<String, dynamic> j) {
    final last = j['last_payout'] is Map ? Map<String, dynamic>.from(j['last_payout'] as Map) : null;
    return AdbizBonus(
      balance: _d(j['balance']),
      weekday: _d(j['weekday']),
      sunday: _d(j['sunday']),
      extra: _d(j['extra']),
      salaryToday: _d(j['salary_today']),
      sundayBonus: j['sunday_bonus'] == true,
      salaryTaken: j['salary_taken'] == true,
      days: [
        for (final d in (j['days'] as List? ?? const []))
          if (_t((d as Map)['date']) != null)
            AdbizBonusDay(date: _t(d['date'])!, extra: _d(d['extra']), sunday: _d(d['sunday'])),
      ],
      lastPaidAmount: last == null ? null : _d(last['amount']),
      lastPaidAt: last == null ? null : _t(last['paid_at']),
      adminOpen: j['admin_open'] == null ? null : _d(j['admin_open']),
      adminTaken: _d(j['admin_taken']),
      adminDays: [
        for (final d in (j['admin_days'] as List? ?? const []))
          if (_t(d) != null) _t(d)!,
      ],
    );
  }

  /// Days with "Hər gün əlavə" and their sum; Sundays with a bonus and their sum.
  int get extraDays => days.where((d) => d.extra > 0).length;
  double get extraSum => days.fold<double>(0, (s, d) => s + d.extra);
  int get sundayDays => days.where((d) => d.sunday > 0).length;
  double get sundaySum => days.fold<double>(0, (s, d) => s + d.sunday);

  /// The running total after each day, newest first ("13 → 16 → 19").
  List<(AdbizBonusDay, double)> get running {
    var sum = 0.0;
    final out = <(AdbizBonusDay, double)>[];
    for (final d in days) {
      sum += d.total;
      out.add((d, (sum * 100).roundToDouble() / 100));
    }
    return out.reversed.toList();
  }
}

/// One "Kassa bağlandı" in the history: the amount, the dates, who closed it.
class AdbizKassaClose {
  final String id, userId, name, closedByName;
  final DateTime? from, through, closedAt;
  /// Opened again by the Baş admin ("Kassanı aç", 0149).
  final DateTime? reopenedAt;
  final double amount;
  const AdbizKassaClose(
      {required this.id,
      required this.userId,
      required this.name,
      required this.closedByName,
      this.from,
      this.through,
      this.closedAt,
      this.reopenedAt,
      required this.amount});

  factory AdbizKassaClose.fromJson(Map<String, dynamic> j) => AdbizKassaClose(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? '',
        closedByName: (j['closed_by_name'] as String?) ?? '',
        from: _t(j['from']),
        through: _t(j['through']),
        closedAt: _t(j['closed_at']),
        reopenedAt: _t(j['reopened_at']),
        amount: _d(j['amount']),
      );
}

class AdbizKassa {
  final List<AdbizKassaRow> rows;
  final List<AdbizKassaClose> history;
  const AdbizKassa({required this.rows, required this.history});

  factory AdbizKassa.fromJson(Map<String, dynamic> j) => AdbizKassa(
        rows: [for (final r in (j['rows'] as List? ?? const [])) AdbizKassaRow.fromJson(Map<String, dynamic>.from(r as Map))],
        history: [
          for (final r in (j['history'] as List? ?? const [])) AdbizKassaClose.fromJson(Map<String, dynamic>.from(r as Map))
        ],
      );

  /// Every worker's kassa together.
  double get total => (rows.fold<double>(0, (s, r) => s + r.amount) * 100).roundToDouble() / 100;
}

/// The worker's own kassa (0145): only the open amount and today's salary.
class AdbizMyKassa {
  final double amount, salaryToday;
  final bool salaryTaken;
  /// "Yığılmış maaş" (0149): closed days whose salary was not taken.
  final double owed;
  final int owedDays;
  const AdbizMyKassa(
      {required this.amount, required this.salaryToday, required this.salaryTaken, this.owed = 0, this.owedDays = 0});

  factory AdbizMyKassa.fromJson(Map<String, dynamic> j) => AdbizMyKassa(
      amount: _d(j['amount']),
      salaryToday: _d(j['salary_today']),
      salaryTaken: j['salary_taken'] == true,
      owed: _d(j['owed']),
      owedDays: _d(j['owed_days']).round());
}

/// The owner's / Baş admin's Kassa page of one worker (0145, owner's picture):
/// now in the kassa, today's account (earlier rest, cash jobs, card, salary
/// paid, other cash expenses, taken out, end of day), the salary and history.
class AdbizKassaDetail {
  final String userId, name;
  final double amount, previous, cashToday, cardToday, salaryToday, expensesToday, closedToday, weekday, sunday;
  final bool salaryTaken;
  final List<AdbizKassaClose> history;
  /// "Yığılmış maaş" (0149) and the close "Kassanı aç" opens again.
  final double owed;
  final int owedDays;
  final String? lastCloseId;
  /// 0150: Sunday pays [weekday] too and [sunday] is the bonus.
  final bool sundayBonus;
  const AdbizKassaDetail(
      {this.sundayBonus = false,
      required this.userId,
      required this.name,
      required this.amount,
      required this.previous,
      required this.cashToday,
      required this.cardToday,
      required this.salaryToday,
      required this.expensesToday,
      required this.closedToday,
      required this.weekday,
      required this.sunday,
      required this.salaryTaken,
      required this.history,
      this.owed = 0,
      this.owedDays = 0,
      this.lastCloseId});

  factory AdbizKassaDetail.fromJson(Map<String, dynamic> j) => AdbizKassaDetail(
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? '',
        amount: _d(j['amount']),
        previous: _d(j['previous']),
        cashToday: _d(j['cash_today']),
        cardToday: _d(j['card_today']),
        salaryToday: _d(j['salary_today']),
        expensesToday: _d(j['expenses_today']),
        closedToday: _d(j['closed_today']),
        weekday: _d(j['weekday']),
        sunday: _d(j['sunday']),
        salaryTaken: j['salary_taken'] == true,
        owed: _d(j['owed']),
        owedDays: _d(j['owed_days']).round(),
        lastCloseId: j['last_close_id'] as String?,
        sundayBonus: j['sunday_bonus'] == true,
        history: [
          for (final r in (j['history'] as List? ?? const [])) AdbizKassaClose.fromJson(Map<String, dynamic>.from(r as Map))
        ],
      );
}

/// One of a worker's bonuses not paid yet (0152): open (not taken) or taken
/// (in his account). The Baş admin edits / deletes it.
class AdbizAdminBonus {
  final String id;
  final double amount;
  final DateTime? setAt, takenAt;
  const AdbizAdminBonus({required this.id, required this.amount, this.setAt, this.takenAt});
  bool get taken => takenAt != null;

  factory AdbizAdminBonus.fromJson(Map<String, dynamic> j) => AdbizAdminBonus(
        id: '${j['id']}',
        amount: _d(j['amount']),
        setAt: _t(j['set_at']),
        takenAt: _t(j['taken_at']),
      );
}

/// One row of "Bu ay götürdüyü" (0157): 'salary' (a daily pay taken),
/// 'payout' ("Ödənildi") or 'adjust' (the Baş admin's correction).
class AdbizTakenItem {
  final String kind;
  final String? id;
  final DateTime date;
  final double amount;
  final String? method;
  final String? note;
  final String? by;
  /// A correction's kind (0158): 'bonus' | 'extra' — shown to the worker too; null = a plain one.
  final String? type;
  const AdbizTakenItem(
      {required this.kind, this.id, required this.date, required this.amount, this.method, this.note, this.by, this.type});

  factory AdbizTakenItem.fromJson(Map<String, dynamic> j) => AdbizTakenItem(
        kind: (j['kind'] as String?) ?? '',
        id: j['id'] as String?,
        date: _t(j['date']) ?? DateTime(2000),
        amount: _d(j['amount']),
        method: j['method'] as String?,
        note: j['note'] as String?,
        by: j['by'] as String?,
        type: j['type'] as String?,
      );
}

/// "Bu ay götürdüyü" (0157, owner 21.12.2026): what a worker took in a month.
/// [adjust] is null for the worker himself (he sees only the total).
class AdbizMonthTaken {
  final int year, month;
  final double total, salary, payoutCash, payoutCard, owed;
  final int salaryDays;
  final double? adjust;
  final bool canEdit;
  final List<AdbizTakenItem> items;
  const AdbizMonthTaken(
      {required this.year,
      required this.month,
      required this.total,
      required this.salary,
      required this.salaryDays,
      required this.payoutCash,
      required this.payoutCard,
      required this.owed,
      this.adjust,
      this.canEdit = false,
      this.items = const []});

  factory AdbizMonthTaken.fromJson(Map<String, dynamic> j) => AdbizMonthTaken(
        year: _d(j['year']).round(),
        month: _d(j['month']).round(),
        total: _d(j['total']),
        salary: _d(j['salary']),
        salaryDays: _d(j['salary_days']).round(),
        payoutCash: _d(j['payout_cash']),
        payoutCard: _d(j['payout_card']),
        owed: _d(j['owed']),
        adjust: j['adjust'] == null ? null : _d(j['adjust']),
        canEdit: j['can_edit'] == true,
        items: [for (final r in (j['items'] as List? ?? const [])) AdbizTakenItem.fromJson(Map<String, dynamic>.from(r as Map))],
      );
}
