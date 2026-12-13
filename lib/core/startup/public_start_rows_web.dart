import 'dart:convert';
import 'dart:js_interop';

import '../config/env.dart';

@JS('flTakePublicStartRows')
external JSString? _take(JSString table, JSString origin);

/// Only the public settings fetched by this document, never a previous
/// session or another backend. An older index.html falls back to the SDK.
List<Map<String, dynamic>>? takePublicStartRows(String table) {
  try {
    final json = _take(table.toJS, Env.supabaseUrl.toJS)?.toDart;
    if (json == null) return null;
    final rows = jsonDecode(json) as List;
    return [for (final row in rows) row as Map<String, dynamic>];
  } catch (_) {
    return null;
  }
}
