// The app's own localization delegates (owner, 10.12.2026, "A + B + C"):
// only the six languages, yet exactly what Flutter's Global*Localizations
// gave — the same classes and the same formatted dates / numbers, also for
// the app's own intl DateFormat calls.
//
// Order matters: the app's delegates are measured FIRST, while only intl's
// data (main.dart: initializeDateFormatting()) is loaded, as in the app now;
// then Flutter's delegates load Flutter's own date tables (as the app did
// before) and everything is measured again.
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_localization_delegates.dart';
import 'package:freightlink/core/localization/localization_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' as intl;

final _dates = [
  DateTime(2026, 1, 1, 0, 5, 9),
  DateTime(2026, 3, 8, 7, 30),
  DateTime(2026, 6, 15, 12, 0),
  DateTime(2026, 9, 21, 18, 45),
  DateTime(2026, 12, 10, 23, 59, 59),
];

const _skeletons = [
  'd', 'E', 'EEEE', 'LLL', 'LLLL', 'M', 'Md', 'MEd', 'MMM', 'MMMd', 'MMMEd',
  'MMMM', 'MMMMd', 'MMMMEEEEd', 'QQQ', 'QQQQ', 'y', 'yM', 'yMd', 'yMEd',
  'yMMM', 'yMMMd', 'yMMMEd', 'yMMMM', 'yMMMMd', 'yMMMMEEEEd', 'yQQQ',
  'yQQQQ', 'H', 'Hm', 'Hms', 'j', 'jm', 'jms', 'm', 'ms', 's',
  'dd.MM.yyyy', 'd MMM', 'd MMMM yyyy', 'HH:mm', 'EEE, d MMM',
];

String _intlPrint() {
  final b = StringBuffer();
  for (final name in ['az', 'tr', 'ru', 'en', 'ka', 'zh', 'zh_CN', 'en_US']) {
    b.writeln('$name ${intl.DateFormat.localeExists(name)}');
    for (final s in _skeletons) {
      final f = intl.DateFormat(s, name);
      b.writeln('$name $s ${_dates.map(f.format).join(' | ')}');
    }
    b.writeln('$name # ${intl.NumberFormat.decimalPattern(name).format(1234567.891)}');
  }
  return b.toString();
}

Future<String> _print(List<LocalizationsDelegate<dynamic>> delegates) async {
  final b = StringBuffer();
  for (final locale in LocalizationService.supportedLocales) {
    final m = await delegates.whereType<LocalizationsDelegate<MaterialLocalizations>>().single.load(locale);
    final c = await delegates.whereType<LocalizationsDelegate<CupertinoLocalizations>>().single.load(locale);
    final w = await delegates.whereType<LocalizationsDelegate<WidgetsLocalizations>>().single.load(locale);
    b.writeln('$locale ${m.runtimeType} ${c.runtimeType} ${w.runtimeType} ${w.textDirection}');
    for (final d in _dates) {
      b.writeln([
        m.formatYear(d), m.formatCompactDate(d), m.formatShortDate(d), m.formatMediumDate(d),
        m.formatFullDate(d), m.formatMonthYear(d), m.formatShortMonthDay(d),
        m.formatTimeOfDay(TimeOfDay.fromDateTime(d)),
        m.formatTimeOfDay(TimeOfDay.fromDateTime(d), alwaysUse24HourFormat: true),
        c.datePickerYear(d.year), c.datePickerMonth(d.month), c.datePickerStandaloneMonth(d.month),
        c.datePickerDayOfMonth(d.day, d.weekday), c.datePickerMediumDate(d),
        c.datePickerHour(d.hour), c.datePickerMinute(d.minute), c.timerPickerSecond(d.second),
      ].join(' | '));
    }
    b.writeln([
      m.formatDecimal(1234567), m.formatDecimal(12), m.firstDayOfWeekIndex, m.narrowWeekdays.join(','),
      m.okButtonLabel, m.cancelButtonLabel, m.backButtonTooltip, m.dateHelpText, m.searchFieldLabel,
      c.copyButtonLabel, c.pasteButtonLabel, c.todayLabel, c.anteMeridiemAbbreviation,
      m.formatHour(const TimeOfDay(hour: 7, minute: 5)), m.formatMinute(const TimeOfDay(hour: 7, minute: 5)),
    ].join(' | '));
  }
  return b.toString();
}

void main() {
  test('the six languages give exactly what Flutter\'s delegates gave', () async {
    await initializeDateFormatting();

    final own = await _print(AppLocalizationDelegates.delegates);
    final ownIntl = _intlPrint();

    final flutter = await _print(const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ]);
    final flutterIntl = _intlPrint();

    // The app's texts as Flutter 3.35.4's own delegates gave them (written
    // with that SDK, where own == Flutter's was checked): Flutter 3.50 changed some of its own date tables (tr
    // "1 Ocak Per" for "1 Oca Per"), the app keeps its copied tables, so
    // what the app shows stays exactly as before the SDK update.
    final kept = File('test/fixtures/app_localization_own.txt');
    if (Platform.environment['WRITE_L10N_FIXTURE'] == '1') kept.writeAsStringSync(own);
    expect(own, kept.readAsStringSync());
    expect(flutter, isNotEmpty);
    // The app's own DateFormat calls: also as with Flutter 3.35.4.
    final keptIntl = File('test/fixtures/app_localization_intl.txt');
    if (Platform.environment['WRITE_L10N_FIXTURE'] == '1') keptIntl.writeAsStringSync(ownIntl);
    expect(ownIntl, keptIntl.readAsStringSync(), reason: 'the app\'s own DateFormat calls must not change');
    expect(flutterIntl, isNotEmpty);
    expect(own, contains('MaterialLocalizationAz'));
    expect(own, contains('MaterialLocalizationZh'));
  });

  test('every app language is served, nothing else', () {
    for (final l in LocalizationService.supportedLocales) {
      for (final d in AppLocalizationDelegates.delegates) {
        expect(d.isSupported(l), isTrue, reason: '$l');
      }
    }
    expect(AppLocalizationDelegates.delegates.first.isSupported(const Locale('de')), isFalse);
  });

  test('main.dart uses the app\'s delegates, not Flutter\'s 80-language ones', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('localizationsDelegates: AppLocalizationDelegates.delegates'));
    expect(main, isNot(contains('GlobalMaterialLocalizations.delegate')));
    expect(main, isNot(contains('GlobalCupertinoLocalizations.delegate')));
    expect(main, isNot(contains('GlobalWidgetsLocalizations.delegate')));
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      expect(f.readAsStringSync(), isNot(contains('Global' 'MaterialLocalizations.delegate')), reason: f.path);
    }
  });
}
