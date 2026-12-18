import 'dart:js_interop';

@JS('flTopDiag')
external JSString? _diag();

/// The browser's own numbers for the top / height check (index.html
/// window.flTopDiag): one line, or '' off the web / before it exists.
String browserTopDiag() {
  try {
    return _diag()?.toDart ?? '';
  } catch (_) {
    return '';
  }
}
