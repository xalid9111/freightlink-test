import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/adbiz_models.dart';

/// The server has no such function (a newer SQL not run yet).
bool adbizRpcMissing(PostgrestException e) => e.code == 'PGRST202' || e.code == '42883';

/// "Ödənildi" with an amount / kartla needs SQL 0156, not run yet.
class AdbizPayNeedsSql implements Exception {
  const AdbizPayNeedsSql();
}

/// SQL 0110 not run yet in Supabase: the module stays hidden.
class AdbizNotReady implements Exception {
  const AdbizNotReady();
}

/// The server refused: 'day_closed', 'not_allowed', 'not_member',
/// 'chief_admin_only', 'invalid_argument', 'not_found', 'other_company'.
class AdbizRefused implements Exception {
  final String reason;
  const AdbizRefused(this.reason);
  @override
  String toString() => 'AdbizRefused($reason)';
}

/// A random id for "the same tap" — a double tap sends the same key and the
/// server gives back the same job / expense (no second row).
String adbizClientKey([Random? r]) {
  final rnd = r ?? Random.secure();
  final b = List<int>.generate(16, (_) => rnd.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  final s = [for (var i = 0; i < 16; i++) h(i)].join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}

String _ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const kAdbizReasons = [
  'day_closed', 'not_allowed', 'not_member', 'chief_admin_only', 'invalid_argument', 'not_found', 'other_company', 'company_deleted', 'note_required', 'phone_required',
];

/// UTEP Reklam (0110). Reads go through RLS (a member sees only his own
/// company; a worker only his own days), every write through the server
/// functions, which check company, role and rights again.
class AdbizRepository {
  SupabaseClient get _c => SupabaseConfig.client;
  static const _timeout = Duration(seconds: 15);

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f().timeout(_timeout);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == 'PGRST205' || e.code == '42P01' || e.code == '42883') throw const AdbizNotReady();
      for (final r in kAdbizReasons) {
        if (e.message.contains(r)) throw AdbizRefused(r);
      }
      rethrow;
    }
  }

  Future<AdbizMe?> me() => _run(() async {
        final r = await _c.rpc('adbiz_me');
        return r is Map ? AdbizMe.fromJson(Map<String, dynamic>.from(r)) : null;
      });

  // ---- the notebook ----------------------------------------------------------
  Future<AdbizDay?> dayOf(String userId, DateTime date) => _run(() async {
        final r = await _c.from('adbiz_days').select().eq('user_id', userId).eq('work_date', isoDate(date)).maybeSingle();
        return r == null ? null : AdbizDay.fromJson(r);
      });

  Future<List<AdbizDay>> days(String userId, {int limit = 60}) => _run(() async {
        final r = await _c.from('adbiz_days').select().eq('user_id', userId).order('work_date', ascending: false).limit(limit);
        return [for (final x in r) AdbizDay.fromJson(x)];
      });

  /// One day's expenses (rasxod) once.
  Future<List<AdbizExpense>> dayExpenses(String dayId) => _run(() async {
        final r = await _c.from('adbiz_expenses').select().eq('day_id', dayId);
        return [for (final x in r) AdbizExpense.fromJson(x)];
      });

  /// The company's days of one date (every worker's; owner / Baş admin).
  Future<List<AdbizDay>> daysOn(String companyId, DateTime date) => _run(() async {
        final r = await _c.from('adbiz_days').select().eq('company_id', companyId).eq('work_date', isoDate(date));
        return [for (final x in r) AdbizDay.fromJson(x)];
      });

  /// Deletes one work day with its jobs and rasxod (owner / Baş admin; kept
  /// whole in the history, 0115).
  Future<void> deleteDay(String dayId) => _run(() => _c.rpc('adbiz_delete_day', params: {'p_day': dayId}));

  /// The month / year cards of a year (0115).
  Future<AdbizPeriods> periods(String companyId, int year) => _run(() async {
        final r = await _c.rpc('adbiz_report_periods', params: {'p_company': companyId, 'p_year': year});
        return AdbizPeriods.fromJson(Map<String, dynamic>.from(r as Map));
      });

  /// A month's old figures (0116, owner / Baş admin; both null = taken off).
  Future<void> monthImportSave(String companyId, int year, int month, double? net, double? gap) => _run(() => _c.rpc(
      'adbiz_month_import_save',
      params: {'p_company': companyId, 'p_year': year, 'p_month': month, 'p_net': net, 'p_gap': gap}));

  Future<List<AdbizEntry>> entries(String dayId) => _run(() async {
        final r = await _c.from('adbiz_entries').select().eq('day_id', dayId).order('created_at');
        return [for (final x in r) AdbizEntry.fromJson(x)];
      });

  /// Live: the jobs of a day as they change on any device (realtime, RLS).
  Stream<List<AdbizEntry>> watchEntries(String dayId) => _c
      .from('adbiz_entries')
      .stream(primaryKey: ['id'])
      .eq('day_id', dayId)
      .order('created_at', ascending: true)
      .map((rows) => [for (final x in adbizUniqueRows(rows)) AdbizEntry.fromJson(x)]);

  /// Live: one person's days (status changes: closed / re-opened elsewhere).
  Stream<List<AdbizDay>> watchDays(String userId) => _c
      .from('adbiz_days')
      .stream(primaryKey: ['id'])
      .eq('user_id', userId)
      .order('work_date', ascending: false)
      .map((rows) => [for (final x in adbizUniqueRows(rows)) AdbizDay.fromJson(x)]);

  /// Live: one day's expenses (rasxod, 0111) — the worker sees his own.
  Stream<List<AdbizExpense>> watchDayExpenses(String dayId) => _c
      .from('adbiz_expenses')
      .stream(primaryKey: ['id'])
      .eq('day_id', dayId)
      .order('created_at', ascending: true)
      .map((rows) => [for (final x in adbizUniqueRows(rows)) AdbizExpense.fromJson(x)]);

  /// A day expense into the worker's own open day (the owner / Baş admin:
  /// any day); a double tap sends the same key = one expense.
  Future<String> addDayExpense(String dayId, String title, double amount, String clientKey) => _run(() async =>
      (await _c.rpc('adbiz_add_day_expense',
          params: {'p_day': dayId, 'p_title': title, 'p_amount': amount, 'p_client_key': clientKey})) as String);

  /// Closes the forgotten open days of earlier dates (each day ends at 23:59
  /// Baku, 0112). Before SQL 0112 there is nothing to do.
  Future<void> sweep() async {
    try {
      await _run(() => _c.rpc('adbiz_sweep'));
    } catch (_) {}
  }

  Future<String> openDay() => _run(() async => (await _c.rpc('adbiz_open_day')) as String);

  Future<String> openDayFor(String userId, DateTime date) =>
      _run(() async => (await _c.rpc('adbiz_open_day_for', params: {'p_user': userId, 'p_date': isoDate(date)})) as String);

  /// [card] is sent only once SQL 0113 is run (null = the old call).
  Future<String> addEntry(String dayId, String title, double amount, String clientKey, {bool? card}) => _run(() async =>
      (await _c.rpc('adbiz_add_entry', params: {
        'p_day': dayId,
        'p_title': title,
        'p_amount': amount,
        'p_client_key': clientKey,
        if (card != null) 'p_card': card,
      })) as String);

  /// The card tick of a saved job (0113): the worker on his own open day,
  /// the owner / Baş admin on any day; audited.
  Future<void> setEntryCard(String id, bool on) => _run(() => _c.rpc('adbiz_entry_set_card', params: {'p_entry': id, 'p_on': on}));

  Future<void> updateEntry(String id, String title, double amount) =>
      _run(() => _c.rpc('adbiz_update_entry', params: {'p_entry': id, 'p_title': title, 'p_amount': amount}));

  // ---- Borclar (0141) ---------------------------------------------------------
  /// Live open debts of one notebook ([userId]) or of the whole company.
  Stream<List<AdbizDebt>> watchDebts({String? userId, String? companyId}) {
    final q = _c.from('adbiz_debts').stream(primaryKey: ['id']);
    final f = userId != null ? q.eq('user_id', userId) : q.eq('company_id', companyId!);
    return f.map((rows) => AdbizDebt.openOf(adbizUniqueRows(rows)));
  }

  Future<List<AdbizDebt>> debts({String? userId, String? companyId}) => _run(() async {
        var q = _c.from('adbiz_debts').select().isFilter('deleted_at', null);
        q = userId != null ? q.eq('user_id', userId) : q.eq('company_id', companyId!);
        final r = await q.order('created_at');
        return AdbizDebt.openOf([for (final x in r) Map<String, dynamic>.from(x)]);
      });

  /// Into [userId]'s notebook (the worker himself, the owner, the Baş admin);
  /// a double tap with the same key = one debt.
  Future<String> addDebt(String userId, String title, double amount, String clientKey, String phone) => _run(() async =>
      (await _c.rpc('adbiz_debt_add',
          params: {'p_user': userId, 'p_title': title, 'p_amount': amount, 'p_client_key': clientKey, 'p_phone': phone}))
          as String);

  /// Deleted = paid; the worker must write a note; the owner is told.
  Future<void> deleteDebt(String id, String? note) =>
      _run(() => _c.rpc('adbiz_debt_delete', params: {'p_debt': id, 'p_note': note}));

  // ---- Maaş + Kassa (0144) ----------------------------------------------------
  /// The owner's panel: every worker's kassa + the history (owner / Baş admin).
  Future<AdbizKassa> kassa(String companyId) => _run(() async {
        final r = await _c.rpc('adbiz_kassa', params: {'p_company': companyId});
        return AdbizKassa.fromJson(Map<String, dynamic>.from(r as Map));
      });

  /// Weekday and Sunday salary of one worker (Baş admin only; from today).
  Future<void> salarySet(String userId, double weekday, double sunday) =>
      _run(() => _c.rpc('adbiz_salary_set', params: {'p_user': userId, 'p_weekday': weekday, 'p_sunday': sunday}));

  /// Salary + "Hər gün əlavə" (0150, Baş admin only; from today): Sunday then
  /// pays the weekday amount and [sunday] goes to the account as a bonus.
  Future<void> salarySet2(String userId, double weekday, double sunday, double extra) => _run(() => _c.rpc(
      'adbiz_salary_set2', params: {'p_user': userId, 'p_weekday': weekday, 'p_sunday': sunday, 'p_extra': extra}));

  /// "Hesabda yığılıb" (0150): the worker himself (null), the owner, the Baş admin.
  Future<AdbizBonus> bonus([String? userId]) => _run(() async =>
      AdbizBonus.fromJson(Map<String, dynamic>.from(await _c.rpc('adbiz_bonus', params: {'p_user': userId}) as Map)));

  /// "Ödənildi" (0150, Baş admin only); returns the amount. 0156: [amount]
  /// (null = the whole account) and [method] 'cash' (from the kassa) or
  /// 'card' (not from the kassa). Before 0156 is run only the old call
  /// (the whole account, from the kassa) exists.
  /// [salary] (0162): the piled-up daily pay too.
  Future<double> bonusPay(String userId, {double? amount, String method = 'cash', bool salary = false}) => _run(() async {
        Object? r;
        try {
          r = await _c.rpc('adbiz_bonus_pay',
              params: {'p_user': userId, 'p_amount': amount, 'p_method': method, if (salary) 'p_salary': true});
        } on PostgrestException catch (e) {
          if (!adbizRpcMissing(e)) rethrow;
          if (salary) rethrow;
          if (method != 'cash' || amount != null) throw const AdbizPayNeedsSql();
          r = await _c.rpc('adbiz_bonus_pay', params: {'p_user': userId});
        }
        return r is num ? r.toDouble() : double.tryParse('$r') ?? 0;
      });

  /// "Bu ay götürdüyü" (0157): the worker himself (null) or the owner / Baş admin.
  Future<AdbizMonthTaken> monthTaken(String? userId, int year, int month) => _run(() async => AdbizMonthTaken.fromJson(
      Map<String, dynamic>.from(await _c.rpc('adbiz_month_taken', params: {'p_user': userId, 'p_year': year, 'p_month': month}) as Map)));

  /// The Baş admin's correction (0157): signed amount, kassadan ('cash') / kartla ('card'), a note.
  /// [type] (0158): 'bonus' | 'extra' — the worker sees such a row; null = a plain correction (0157 call).
  Future<void> payAdjustAdd(String userId, DateTime date, double amount, String method, String note, {String? type}) =>
      _run(() => _c.rpc('adbiz_pay_adjust_add', params: {
            'p_user': userId,
            'p_date': isoDate(date),
            'p_amount': amount,
            'p_method': method,
            'p_note': note,
            if (type != null) 'p_kind': type,
          }));

  /// Takes a correction back (0157; the row stays in the history).
  Future<void> payAdjustDelete(String id) => _run(() => _c.rpc('adbiz_pay_adjust_delete', params: {'p_id': id}));

  /// "Geri qaytar" (0153, Baş admin only): the last "Ödənildi" taken back; returns the amount.
  Future<double> bonusUnpay(String userId) => _run(() async {
        final r = await _c.rpc('adbiz_bonus_unpay', params: {'p_user': userId});
        return r is num ? r.toDouble() : double.tryParse('$r') ?? 0;
      });

  /// The Baş admin's bonus (0151): set / change, take back an open one.
  Future<void> adminBonusSet(String userId, double amount) =>
      _run(() => _c.rpc('adbiz_admin_bonus_set', params: {'p_user': userId, 'p_amount': amount}));
  Future<void> adminBonusRemove(String userId) => _run(() => _c.rpc('adbiz_admin_bonus_remove', params: {'p_user': userId}));

  /// A worker's bonuses not paid yet; edit / delete one (0152, Baş admin only).
  Future<List<AdbizAdminBonus>> adminBonusList(String userId) => _run(() async {
        final r = await _c.rpc('adbiz_admin_bonus_list', params: {'p_user': userId});
        return [for (final e in (r as List? ?? const [])) AdbizAdminBonus.fromJson(Map<String, dynamic>.from(e as Map))];
      });
  Future<void> adminBonusEdit(String id, double amount) =>
      _run(() => _c.rpc('adbiz_admin_bonus_edit', params: {'p_id': id, 'p_amount': amount}));
  Future<void> adminBonusDelete(String id) => _run(() => _c.rpc('adbiz_admin_bonus_delete', params: {'p_id': id}));

  /// "Bonusu götür" (0151): the worker takes his bonus into the account; returns the amount.
  Future<double> adminBonusTake() => _run(() async {
        final r = await _c.rpc('adbiz_admin_bonus_take');
        return r is num ? r.toDouble() : double.tryParse('$r') ?? 0;
      });

  /// "Kassa bağlandı": the worker himself (null) or the Baş admin ([userId]).
  Future<void> kassaClose([String? userId]) => _run(() => _c.rpc('adbiz_kassa_close', params: {'p_user': userId}));

  /// "Kassanı aç" (0149): the Baş admin opens the worker's last close again.
  Future<void> kassaReopen(String closeId) => _run(() => _c.rpc('adbiz_kassa_reopen', params: {'p_close': closeId}));

  /// "Maaşı götürdüm" (0145): today's salary leaves the worker's kassa once.
  Future<void> salaryTake() => _run(() => _c.rpc('adbiz_salary_take'));

  /// The worker's own open kassa amount + today's salary state (0145).
  Future<AdbizMyKassa> myKassa() => _run(() async =>
      AdbizMyKassa.fromJson(Map<String, dynamic>.from(await _c.rpc('adbiz_my_kassa') as Map)));

  /// The owner's / Baş admin's Kassa page of one worker (0145).
  Future<AdbizKassaDetail> kassaDetail(String userId) => _run(() async => AdbizKassaDetail.fromJson(
      Map<String, dynamic>.from(await _c.rpc('adbiz_kassa_detail', params: {'p_user': userId}) as Map)));

  /// The worker's own month (0133): target, collected, Ümumi mənfi.
  Future<AdbizMonth> myMonth(String userId, DateTime date) => _run(() async {
        final r = await _c.rpc('adbiz_my_month', params: {'p_user': userId, 'p_date': _ymd(date)});
        return AdbizMonth.fromJson(Map<String, dynamic>.from(r as Map));
      });

  /// The company's current monthly target (0133); null = none set.
  Future<double?> monthTarget(String companyId, DateTime date) => _run(() async {
        final r = await _c
            .from('adbiz_month_targets')
            .select('amount')
            .eq('company_id', companyId)
            .lte('from_month', _ymd(DateTime(date.year, date.month, 1)))
            .order('from_month', ascending: false)
            .limit(1);
        final l = r as List;
        return l.isEmpty ? null : double.tryParse('${(l.first as Map)['amount']}');
      });

  /// The Baş admin sets the monthly target from a month on (audited).
  Future<void> setMonthTarget(String companyId, DateTime from, double amount) => _run(() =>
      _c.rpc('adbiz_month_target_set', params: {'p_company': companyId, 'p_from': _ymd(DateTime(from.year, from.month, 1)), 'p_amount': amount}));

  /// The worker's own price fix on his today's open day, with a note (0132).
  Future<void> workerFixEntry(String id, double amount, String note) => _run(
      () => _c.rpc('adbiz_entry_worker_fix', params: {'p_entry': id, 'p_amount': amount, 'p_note': note}));

  Future<void> deleteEntry(String id) => _run(() => _c.rpc('adbiz_delete_entry', params: {'p_entry': id}));

  Future<void> closeDay(String dayId) => _run(() => _c.rpc('adbiz_close_day', params: {'p_day': dayId}));

  Future<void> reopenDay(String dayId) => _run(() => _c.rpc('adbiz_reopen_day', params: {'p_day': dayId}));

  // ---- company: reports, expenses -----------------------------------------------
  Future<List<AdbizCompany>> companies() => _run(() async {
        final r = await _c.from('adbiz_companies').select().order('name');
        // A deleted company (0126) is off the list; its data stays.
        return [for (final x in r) if (x['deleted_at'] == null) AdbizCompany.fromJson(x)];
      });

  Future<AdbizReport> report(String companyId, DateTime from, DateTime to) => _run(() async {
        final r = await _c.rpc('adbiz_report', params: {'p_company': companyId, 'p_from': isoDate(from), 'p_to': isoDate(to)});
        return AdbizReport.fromJson(Map<String, dynamic>.from(r as Map));
      });

  Future<List<AdbizExpense>> expenses(String companyId, DateTime from, DateTime to) => _run(() async {
        final r = await _c
            .from('adbiz_expenses')
            .select()
            .eq('company_id', companyId)
            .gte('spent_on', isoDate(from))
            .lte('spent_on', isoDate(to))
            .order('spent_on', ascending: false);
        return [for (final x in r) AdbizExpense.fromJson(x)];
      });

  Future<String> expenseSave({String? id, String? companyId, required DateTime spentOn, required String title, required double amount, String? clientKey}) =>
      _run(() async => (await _c.rpc('adbiz_expense_save', params: {
            'p_id': id,
            'p_company': companyId,
            'p_spent_on': isoDate(spentOn),
            'p_title': title,
            'p_amount': amount,
            'p_client_key': clientKey,
          })) as String);

  Future<void> expenseDelete(String id) => _run(() => _c.rpc('adbiz_expense_delete', params: {'p_id': id}));

  /// The owner's words for the workers (0113): the caption instead of
  /// "Hədəfə qalan" and the task for every worker (empty = none).
  Future<void> companyTexts(String companyId, String? label, String? task) =>
      _run(() => _c.rpc('adbiz_company_texts_save', params: {'p_company': companyId, 'p_label': label, 'p_task': task}));

  /// The owner's day-result messages (0114): below / at the target; empty =
  /// the app's own words.
  Future<void> companyResultTexts(String companyId, String? miss, String? hit) => _run(
      () => _c.rpc('adbiz_company_result_texts_save', params: {'p_company': companyId, 'p_miss': miss, 'p_hit': hit}));

  /// The workers see the target or not (0113).
  Future<void> companyShowTarget(String companyId, bool on) =>
      _run(() => _c.rpc('adbiz_company_show_target', params: {'p_company': companyId, 'p_on': on}));

  /// A task for one worker (0113).
  Future<void> memberTask(String userId, String? task) =>
      _run(() => _c.rpc('adbiz_member_task_save', params: {'p_user': userId, 'p_task': task}));

  /// One member's task (the worker reads his own row, the owner his
  /// company's; null before 0113 or none).
  Future<String?> memberTaskOf(String userId) => _run(() async {
        final r = await _c.from('adbiz_members').select().eq('user_id', userId).maybeSingle();
        final t = '${r?['task_note'] ?? ''}'.trim();
        return t.isEmpty ? null : t;
      });

  // ---- Baş admin ------------------------------------------------------------------
  Future<String> companySave({String? id, required String name, required double dailyTarget, bool ownerManagesStaff = false}) =>
      _run(() async => (await _c.rpc('adbiz_admin_company_save', params: {
            'p_id': id,
            'p_name': name,
            'p_daily_target': dailyTarget,
            'p_owner_manages_staff': ownerManagesStaff,
          })) as String);

  /// The Baş admin deletes a company (0126): off the list, its people lose
  /// the module, its days / jobs / money stay in the database.
  Future<void> companyDelete(String id) => _run(() => _c.rpc('adbiz_admin_company_delete', params: {'p_id': id}));

  Future<void> companySetActive(String id, bool on) =>
      _run(() => _c.rpc('adbiz_admin_company_set_active', params: {'p_id': id, 'p_on': on}));

  Future<List<AdbizUserHit>> searchUsers(String q) => _run(() async {
        final r = await _c.rpc('adbiz_admin_search_users', params: {'p_q': q});
        return [for (final x in (r as List)) AdbizUserHit.fromJson(Map<String, dynamic>.from(x as Map))];
      });

  Future<void> memberSet(String userId, String companyId, String role) =>
      _run(() => _c.rpc('adbiz_admin_member_set', params: {'p_user': userId, 'p_company': companyId, 'p_role': role}));

  Future<void> memberSetActive(String userId, bool on) =>
      _run(() => _c.rpc('adbiz_member_set_active', params: {'p_user': userId, 'p_on': on}));

  Future<void> memberTarget(String userId, double? target) =>
      _run(() => _c.rpc('adbiz_admin_member_target', params: {'p_user': userId, 'p_target': target}));

  Future<String> ownerAddWorker(String email) =>
      _run(() async => (await _c.rpc('adbiz_owner_add_worker', params: {'p_email': email})) as String);
}

final adbizRepositoryProvider = Provider<AdbizRepository>((ref) => AdbizRepository());

/// Supabase's live table stream (supabase 2.16) appends every INSERT it hears
/// without looking at the rows it already has: when a just-saved job is in
/// the stream's first read AND its INSERT event arrives right after (the
/// notebook re-subscribes at once after a write, adbizResync), the same row
/// stood twice until the next plain read (owner, 03.12.2026: "1 iş iki dəfə
/// qeyd olunur, 5–10 saniyə sonra silinir"). One row per id; the later copy
/// (the newest data) wins, in the place of the first.
List<Map<String, dynamic>> adbizUniqueRows(List<Map<String, dynamic>> rows) {
  final at = <Object?, int>{};
  final out = <Map<String, dynamic>>[];
  for (final r in rows) {
    final id = r['id'];
    final i = id == null ? null : at[id];
    if (i == null) {
      if (id != null) at[id] = out.length;
      out.add(r);
    } else {
      out[i] = r;
    }
  }
  return out;
}
