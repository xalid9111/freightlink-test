import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../models/message_model.dart';
import '../../../cargo/presentation/browser_loads/browser_part.dart';
import 'browser_thread_page.dart' deferred as browser;

/// One row of the timeline, oldest first (worked out by the classic screens).
sealed class ThreadRow {
  const ThreadRow();
}

class ThreadDay extends ThreadRow {
  final DateTime day;
  const ThreadDay(this.day);
}

class ThreadTopic extends ThreadRow {
  final String id, label;
  final bool isLoad, selected;
  const ThreadTopic({required this.id, required this.label, required this.isLoad, required this.selected});
}

class ThreadMessage extends ThreadRow {
  final MessageModel message;
  final bool mine, deleted;

  /// A group: the sender's name over his first message in a row.
  final bool showSender;
  const ThreadMessage(this.message, {required this.mine, required this.deleted, this.showSender = false});
}

/// Read ahead from Mesajlar.
void warmBrowserThreadPage() => BrowserPart.warm('thread', browser.loadLibrary);

/// The browser-scrolled messages of a person's or a group's chat, in their own
/// part of the app's file.
class BrowserThread extends StatelessWidget {
  final AppStrings strings;
  final List<ThreadRow> rows;
  final bool group, loading, hasOlder;
  final VoidCallback onOlder;
  final List<String> incoming;
  final ValueChanged<String>? onTopic;
  final ValueChanged<ThreadMessage> onHold;
  const BrowserThread({
    super.key,
    required this.strings,
    required this.rows,
    this.group = false,
    this.loading = false,
    required this.hasOlder,
    required this.onOlder,
    required this.incoming,
    this.onTopic,
    required this.onHold,
  });

  @override
  Widget build(BuildContext context) => BrowserPart(
        name: 'thread',
        load: browser.loadLibrary,
        builder: (_) => browser.BrowserThreadPage(
          strings: strings,
          rows: rows,
          group: group,
          loading: loading,
          hasOlder: hasOlder,
          onOlder: onOlder,
          incoming: incoming,
          onTopic: onTopic,
          onHold: onHold,
        ),
      );
}
