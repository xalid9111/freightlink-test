import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization/app_strings.dart';
import '../theme/app_theme.dart';

/// The public legal pages (web/terms.html, web/privacy.html,
/// web/delete-account.html), each in the app's six languages. A full
/// address, so the same link works in the site and in a phone app.
enum LegalPage {
  terms('terms.html'),
  privacy('privacy.html');

  final String file;
  const LegalPage(this.file);

  Uri uri(String languageCode) => Uri.parse('https://tirlink.app/$file#$languageCode');
}

Future<void> openLegalPage(LegalPage page, String languageCode) async {
  try {
    await launchUrl(page.uri(languageCode), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// A sentence whose {terms} and {privacy} are links ("… və … ilə tanış
/// oldum"): registration and under the Google / Apple buttons.
class LegalText extends StatefulWidget {
  final AppStrings strings;
  final String languageCode;
  final String textKey; // legal_agree | legal_continue
  final TextAlign textAlign;
  final double fontSize;
  const LegalText({
    super.key,
    required this.strings,
    required this.languageCode,
    required this.textKey,
    this.textAlign = TextAlign.start,
    this.fontSize = 13.5,
  });

  @override
  State<LegalText> createState() => _LegalTextState();
}

class _LegalTextState extends State<LegalText> {
  late final _taps = {
    for (final p in LegalPage.values) p: TapGestureRecognizer()..onTap = () => openLegalPage(p, widget.languageCode),
  };

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final link = TextStyle(color: AppColors.accent, decoration: TextDecoration.underline, decorationColor: AppColors.accent);
    final spans = <InlineSpan>[];
    s.t(widget.textKey).splitMapJoin(RegExp(r'\{(terms|privacy)\}'), onMatch: (m) {
      final page = m.group(1) == 'terms' ? LegalPage.terms : LegalPage.privacy;
      spans.add(TextSpan(
        text: s.t(page == LegalPage.terms ? 'settings_terms' : 'settings_privacy_policy'),
        style: link,
        recognizer: _taps[page],
      ));
      return '';
    }, onNonMatch: (t) {
      if (t.isNotEmpty) spans.add(TextSpan(text: t));
      return '';
    });
    return Text.rich(
      TextSpan(children: spans),
      textAlign: widget.textAlign,
      style: TextStyle(fontSize: widget.fontSize, height: 1.4, color: AppColors.textSoft),
    );
  }
}
