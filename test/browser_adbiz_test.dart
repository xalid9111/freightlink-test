// UTEP Reklam on pages the phone's own browser scrolls (owner, 28.12.2026): an
// admin's trial behind the same switch as Yüklər. The numbers and the actions
// come from the classic screens; here only what is shown of them.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/router/floating_nav.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/browser_work/adbiz_data.dart';
import 'package:freightlink/features/browser_work/adbiz_page.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
const bad = '<img src=x onerror=alert(1)>"\'';
void no() {}
void none(Object? _) {}
Future<void> noWait() async {}

Future<BrowserPageView> show(WidgetTester t, Widget page) async {
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(home: Scaffold(body: page)));
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

String html(BrowserPageView v) => v.blocks.map((b) => b.html).join('\n');

AdbDebtsView debts({bool busy = false}) => AdbDebtsView(
      debts: [
        AdbizDebt.fromJson(const {'id': 'b1', 'company_id': 'c1', 'user_id': 'u1', 'title': 'Borc $bad', 'amount': 120, 'created_at': '2026-12-20T10:00:00Z', 'phone': '+994501234567'}),
      ],
      names: const {'u1': 'Əli $bad'},
      workers: const [],
      worker: null,
      error: null,
      busy: busy,
      title: TextEditingController(),
      amount: TextEditingController(),
      phone: TextEditingController(),
      add: no,
      delete: none,
      call: none,
      chat: none,
      pick: none,
    );

AdbDayView day({bool open = true, bool manager = false, List<String>? did, TextEditingController? title}) {
  final d = AdbizDay.fromJson({'id': 'd1', 'company_id': 'c1', 'user_id': 'u1', 'work_date': '2026-12-28', 'status': open ? 'open' : 'closed', 'target': 235, 'opened_at': '2026-12-28T05:00:00Z'});
  return AdbDayView(
    day: d,
    isToday: true,
    open: open,
    manager: manager,
    masked: !manager,
    showTarget: true,
    v113: true,
    canAdd: open,
    canFix: manager,
    canWorkerFix: open && !manager,
    workerReopen: false,
    p: const DayProgress(100, 235, 20),
    company: null,
    tasks: const ['Tapşırıq $bad'],
    month: AdbizMonth(month: DateTime(2026, 12), target: 6110, collected: 3900, days: 17),
    debt: 120,
    card: 0,
    entries: [
      AdbizEntry.fromJson(const {'id': 'e1', 'day_id': 'd1', 'title': 'İş $bad', 'amount': 100, 'created_at': '2026-12-28T08:00:00Z', 'fixed_from': 120, 'fix_note': bad}),
    ],
    expenses: [
      AdbizExpense.fromJson(const {'id': 'x1', 'title': 'Benzin $bad', 'amount': 20, 'spent_on': '2026-12-28', 'day_id': 'd1', 'user_id': 'u1', 'created_at': '2026-12-28T09:00:00Z'}),
    ],
    title: title ?? TextEditingController(),
    amount: TextEditingController(),
    xTitle: TextEditingController(),
    xAmount: TextEditingController(),
    ticked: false,
    busy: false,
    xBusy: false,
    xShown: true,
    error: null,
    xError: null,
    focus: null,
    add: () => did?.add('add'),
    addExpense: no,
    showExpenses: no,
    close: no,
    reopen: no,
    deleteDay: no,
    tick: none,
    edit: (e) => did?.add('edit ${e.id}'),
    workerFix: (e) => did?.add('fix ${e.id}'),
    delete: (e) => did?.add('delete ${e.id}'),
    setCard: (e, on) => did?.add('card ${e.id} $on'),
    editExpense: none,
    deleteExpense: none,
  );
}

Widget notebook(AdbDayView v, {bool manager = false, AdbDebtsView? d}) => BrowserAdbizNotebook(
      data: AdbNotebookData(s: az, lang: 'az', today: DateTime(2026, 12, 28), busy: false, manager: manager, history: const [], open: no, otherDate: no, pick: none),
      day: (view: v, kassa: null, account: null, debts: d ?? debts()),
    );

void main() {
  testWidgets('the notebook: typed words never become HTML; the numbers are the ones handed over', (t) async {
    final h = html(await show(t, notebook(day())));
    expect(h, isNot(contains('<img src=x')));
    expect(h, contains('&lt;img src=x'));
    expect(h, contains('80/235'));
    expect(h, contains('155 AZN')); // 235 − (100 − 20)
  });

  testWidgets('a worker: no monthly target, no Toplanan, no deleting; the owner has them', (t) async {
    final target = az.t('adb_month_target'), collected = az.t('adb_month_collected');
    var h = html(await show(t, notebook(day())));
    expect(h, isNot(contains(target)));
    expect(h, isNot(contains(collected)));
    expect(h, isNot(contains('data-a="job-del')));
    h = html(await show(t, notebook(day(manager: true), manager: true)));
    expect(h, contains(target));
    expect(h, contains(collected));
    expect(h, contains('data-a="job-del'));
  });

  testWidgets('a closed day has no fields for jobs; an open one writes into the classic controllers', (t) async {
    var v = await show(t, notebook(day(open: false)));
    expect(html(v), isNot(contains('data-in="job-title"')));
    final did = <String>[], title = TextEditingController();
    v = await show(t, notebook(day(did: did, title: title)));
    expect(html(v), contains('data-in="job-title"'));
    expect(v.fields['job-title']!.text, same(title));
    expect(v.fields['job-title']!.next, 'job-amount'); // Enter: on to the amount
    v.fields['job-amount']!.onSubmit!(); // Enter there: saved
    v.onTap('job-add', '');
    v.onTap('job-edit-e1', '');
    v.onTap('card-e1', '');
    expect(did, ['add', 'add', 'fix e1', 'card e1 true']);
  });

  testWidgets('a debt being saved: its button is off without the HTML being written again (the caret stays)', (t) async {
    final a = await show(t, notebook(day())), b = await show(t, notebook(day(), d: debts(busy: true)));
    expect(a.off, isNot(contains('debt-add')));
    expect(b.off, contains('debt-add'));
    expect(html(b), html(a));
  });

  testWidgets('the floating bar steps aside while a field is written in', (t) async {
    final v = await show(t, notebook(day())), was = ShellOverlayObserver.open.value;
    v.onWriting!(true);
    expect(ShellOverlayObserver.open.value, was + 1);
    v.onWriting!(false);
    expect(ShellOverlayObserver.open.value, was);
  });

  testWidgets('"Mənim hesabım": the month card asks for a correction only where it was handed over', (t) async {
    final m = AdbizMonthTaken.fromJson(const {
      'year': 2026,
      'month': 12,
      'total': 675.5,
      'items': [
        {'kind': 'adjust', 'id': 'a1', 'date': '2026-12-20', 'amount': 50, 'method': 'cash', 'note': bad, 'type': 'bonus'},
      ],
    });
    AdbMyAccountData data(VoidCallback? add) => AdbMyAccountData(
          s: az,
          b: AdbizBonus.fromJson(const {'balance': 120.5, 'weekday': 35, 'sunday': 45, 'extra': 5, 'salary_today': 35}),
          other: false,
          taken: AdbTakenView(title: 'Dekabr 2026', atNow: true, m: m, step: none, add: add, delete: none),
          onRefresh: noWait,
        );
    var h = html(await show(t, BrowserAdbizAccount(data: data(null))));
    expect(h, contains('675.50 AZN'));
    expect(h, contains('120.50 AZN'));
    expect(h, isNot(contains('<img src=x')));
    expect(h, isNot(contains('data-a="taken-add"')));
    h = html(await show(t, BrowserAdbizAccount(data: data(no))));
    expect(h, contains('data-a="taken-add"'));
  });

  group('source', () {
    const at = 'lib/features/browser_work/';
    test('only the trial switch on a phone; one file brings the part; the classic pages stay', () {
      expect(src('${at}adbiz_part.dart'), contains('browserPagesOn(context, ref) && MediaQuery.sizeOf(context).width < 900'));
      final importers = [
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart') && RegExp(r"import '[^']*adbiz_page\.dart'").hasMatch(f.readAsStringSync())) f.path,
      ];
      expect(importers, ['${at}adbiz_part.dart']);
      for (final f in ['admin_screen', 'company_screen', 'notebook_screen', 'kassa', 'salary']) {
        final s = src('lib/features/adbiz/presentation/adbiz_$f.dart');
        expect(s, contains('browserAdbizOn(context, ref)'), reason: f);
        expect(s, contains(RegExp('ListView|SingleChildScrollView')), reason: f);
      }
    });

    test('the pages read and write nothing themselves', () {
      for (final f in ['adbiz_page.dart', 'adbiz_html.dart', 'adbiz_data.dart']) {
        expect(src('$at$f'), isNot(contains(RegExp(r'adbizRepositoryProvider|supabase|\.rpc\('))), reason: f);
      }
    });
  });
}
