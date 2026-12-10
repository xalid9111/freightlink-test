// Smaller app file (owner, 10.12.2026, "A + B + C"): Admin panel, UTEP
// Reklam, İş Mərkəzi, Maşınlarım's truck page and TIR Park management /
// work pages are separate part files (`deferred as` + DeferredPage, like
// the TIR Bazarı module): downloaded the first time the page opens, so
// they are not in main.dart.js. Keeps them from slipping back in.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final router = File('lib/core/router/app_router.dart').readAsStringSync();

  const deferred = {
    'features/admin/presentation/admin_shell.dart': 'adm',
    'features/adbiz/presentation/adbiz_admin_screen.dart': 'ab_admin_screen',
    'features/adbiz/presentation/adbiz_company_screen.dart': 'ab_company_screen',
    'features/adbiz/presentation/adbiz_notebook_screen.dart': 'ab_notebook_screen',
    'features/adbiz/presentation/adbiz_kassa.dart': 'ab_kassa',
    'features/adbiz/presentation/adbiz_salary.dart': 'ab_salary',
    'features/jobs/presentation/job_applications_screen.dart': 'jb_apps',
    'features/jobs/presentation/job_center_screen.dart': 'jb_center',
    'features/jobs/presentation/job_item_screen.dart': 'jb_item',
    'features/jobs/presentation/job_results_screen.dart': 'jb_results',
    'features/jobs/presentation/job_seeker_form.dart': 'jb_seeker',
    'features/jobs/presentation/job_vacancy_form.dart': 'jb_vacancy',
    'features/tirpark/presentation/tir_park_manage.dart': 'tp_manage',
    'features/tirpark/presentation/tir_park_work.dart': 'tp_work',
    'features/fleet/presentation/fleet_truck_screen.dart': 'fl_truck',
  };

  test('these sections are imported deferred and opened through DeferredPage', () {
    deferred.forEach((path, prefix) {
      expect(router, contains("import '../../$path' deferred as $prefix"), reason: path);
      expect(router, contains('DeferredPage(load: $prefix.loadLibrary'), reason: path);
      expect(RegExp("import '../../${RegExp.escape(path)}';").hasMatch(router), isFalse,
          reason: '$path must not also be imported directly');
    });
  });

  test('no other file imports these pages directly (that would pull them back in)', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final p = f.path.replaceAll('\\', '/');
      if (p.endsWith('core/router/app_router.dart')) continue;
      final s = f.readAsStringSync();
      for (final path in deferred.keys) {
        final name = path.split('/').last;
        final own = path.substring(0, path.lastIndexOf('/'));
        // Files of the same feature folder may use each other (they go into
        // the same part); everything else must not.
        if (p.contains(own)) continue;
        expect(RegExp("^import '[^']*/${RegExp.escape(name)}';", multiLine: true).hasMatch(s), isFalse,
            reason: '$p imports $name (use `show` for a single helper)');
      }
    }
  });
}
