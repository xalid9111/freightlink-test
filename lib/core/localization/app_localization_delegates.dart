import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_custom.dart' as date_custom;
import 'package:intl/intl.dart' as intl;

import 'app_date_tables.dart';

/// Material / Cupertino / Widgets texts for ONLY the app's six languages
/// (owner, 10.12.2026, "A + B + C": smaller app file, nothing changes on
/// screen).
///
/// Flutter's GlobalMaterialLocalizations delegate (and the Cupertino / Widgets ones)
/// pick a class out of a switch over ~80 languages and load Flutter's date
/// tables of every language, so all of that ends up in main.dart.js
/// (~440 KB) although the app only ever resolves to az · tr · ru · en ·
/// ka · zh_CN (LocalizationService.supportedLocales). These delegates build
/// the very same classes Flutter's switch returns for those languages, with
/// the same date / number formats, and load Flutter's own date tables of
/// those six languages into intl first (app_date_tables.dart, copied from
/// Flutter), exactly as Flutter's delegates did for all of theirs
/// (test/app_localization_delegates_test.dart compares both).
class AppLocalizationDelegates {
  AppLocalizationDelegates._();

  static const List<LocalizationsDelegate<dynamic>> delegates = [
    _MaterialDelegate(),
    _WidgetsDelegate(),
    _CupertinoDelegate(),
  ];

  /// The language codes these delegates serve (the app's languages).
  static const Set<String> languages = {'az', 'tr', 'ru', 'en', 'ka', 'zh'};
}

bool _dateTablesLoaded = false;

/// Flutter's loadDateIntlDataIfNotLoaded(), for the six languages only.
void _loadDateTables() {
  if (_dateTablesLoaded) return;
  appDateSymbols.forEach((locale, symbols) {
    date_custom.initializeDateFormattingCustom(
        locale: locale, symbols: symbols, patterns: appDatePatterns[locale]);
  });
  _dateTablesLoaded = true;
}

bool _supported(Locale l) => AppLocalizationDelegates.languages.contains(l.languageCode);

/// Same fallback as Flutter's delegates: the full locale name, then the
/// language code, then intl's default.
String? _formatLocale(Locale locale) {
  final name = intl.Intl.canonicalizedLocale(locale.toString());
  if (intl.DateFormat.localeExists(name)) return name;
  if (intl.DateFormat.localeExists(locale.languageCode)) return locale.languageCode;
  return null;
}

String? _numberLocale(Locale locale) {
  final name = intl.Intl.canonicalizedLocale(locale.toString());
  if (intl.NumberFormat.localeExists(name)) return name;
  if (intl.NumberFormat.localeExists(locale.languageCode)) return locale.languageCode;
  return null;
}

class _MaterialDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialDelegate();

  static final Map<Locale, Future<MaterialLocalizations>> _loaded = {};

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    return _loaded.putIfAbsent(locale, () {
      _loadDateTables();
      final d = _formatLocale(locale);
      final n = _numberLocale(locale);
      final fullYearFormat = intl.DateFormat.y(d);
      final compactDateFormat = intl.DateFormat.yMd(d);
      final shortDateFormat = intl.DateFormat.yMMMd(d);
      final mediumDateFormat = intl.DateFormat.MMMEd(d);
      final longDateFormat = intl.DateFormat.yMMMMEEEEd(d);
      final yearMonthFormat = intl.DateFormat.yMMMM(d);
      final shortMonthDayFormat = intl.DateFormat.MMMd(d);
      final decimalFormat = intl.NumberFormat.decimalPattern(n);
      final twoDigitZeroPaddedFormat = intl.NumberFormat('00', n);
      final GlobalMaterialLocalizations m;
      switch (locale.languageCode) {
        case 'az':
          m = MaterialLocalizationAz(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
        case 'tr':
          m = MaterialLocalizationTr(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
        case 'ru':
          m = MaterialLocalizationRu(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
        case 'ka':
          m = MaterialLocalizationKa(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
        case 'zh':
          // Flutter: zh with no script and no HK / TW country = Zh (zh_CN).
          m = MaterialLocalizationZh(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
        default:
          // Flutter: en with no country = En.
          m = MaterialLocalizationEn(
              fullYearFormat: fullYearFormat,
              compactDateFormat: compactDateFormat,
              shortDateFormat: shortDateFormat,
              mediumDateFormat: mediumDateFormat,
              longDateFormat: longDateFormat,
              yearMonthFormat: yearMonthFormat,
              shortMonthDayFormat: shortMonthDayFormat,
              decimalFormat: decimalFormat,
              twoDigitZeroPaddedFormat: twoDigitZeroPaddedFormat);
      }
      return SynchronousFuture<MaterialLocalizations>(m);
    });
  }

  @override
  bool shouldReload(_MaterialDelegate old) => false;
}

class _CupertinoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoDelegate();

  static final Map<Locale, Future<CupertinoLocalizations>> _loaded = {};

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    return _loaded.putIfAbsent(locale, () {
      _loadDateTables();
      final d = _formatLocale(locale);
      // Flutter's Cupertino delegate takes the number format from the same
      // locale as the dates.
      final fullYearFormat = intl.DateFormat.y(d);
      final dayFormat = intl.DateFormat.d(d);
      final weekdayFormat = intl.DateFormat.E(d);
      final mediumDateFormat = intl.DateFormat.MMMEd(d);
      final singleDigitHourFormat = intl.DateFormat('HH', d);
      final singleDigitMinuteFormat = intl.DateFormat.m(d);
      final doubleDigitMinuteFormat = intl.DateFormat('mm', d);
      final singleDigitSecondFormat = intl.DateFormat.s(d);
      final decimalFormat = intl.NumberFormat.decimalPattern(d);
      final GlobalCupertinoLocalizations c;
      switch (locale.languageCode) {
        case 'az':
          c = CupertinoLocalizationAz(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
        case 'tr':
          c = CupertinoLocalizationTr(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
        case 'ru':
          c = CupertinoLocalizationRu(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
        case 'ka':
          c = CupertinoLocalizationKa(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
        case 'zh':
          c = CupertinoLocalizationZh(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
        default:
          c = CupertinoLocalizationEn(
              fullYearFormat: fullYearFormat,
              dayFormat: dayFormat,
              weekdayFormat: weekdayFormat,
              mediumDateFormat: mediumDateFormat,
              singleDigitHourFormat: singleDigitHourFormat,
              singleDigitMinuteFormat: singleDigitMinuteFormat,
              doubleDigitMinuteFormat: doubleDigitMinuteFormat,
              singleDigitSecondFormat: singleDigitSecondFormat,
              decimalFormat: decimalFormat);
      }
      return SynchronousFuture<CupertinoLocalizations>(c);
    });
  }

  @override
  bool shouldReload(_CupertinoDelegate old) => false;
}

class _WidgetsDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _WidgetsDelegate();

  @override
  bool isSupported(Locale locale) => _supported(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) {
    final WidgetsLocalizations w = switch (locale.languageCode) {
      'az' => const WidgetsLocalizationAz(),
      'tr' => const WidgetsLocalizationTr(),
      'ru' => const WidgetsLocalizationRu(),
      'ka' => const WidgetsLocalizationKa(),
      'zh' => const WidgetsLocalizationZh(),
      _ => const WidgetsLocalizationEn(),
    };
    return SynchronousFuture<WidgetsLocalizations>(w);
  }

  @override
  bool shouldReload(_WidgetsDelegate old) => false;
}
