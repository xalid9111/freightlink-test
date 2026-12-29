import 'package:flutter/widgets.dart' show TextEditingController, VoidCallback;
import 'package:flutter/services.dart' show TextInputFormatter;

/// A real text field of the page (`<input data-in="name">`): what is typed goes
/// to the classic page's own controller, through its own formatters.
class PageField {
  final TextEditingController text;
  final List<TextInputFormatter> formats;

  /// Enter: on to this field, or [onSubmit].
  final String? next;
  final VoidCallback? onSubmit;
  const PageField(this.text, {this.formats = const [], this.next, this.onSubmit});
}
