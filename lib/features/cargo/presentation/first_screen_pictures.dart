import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/brand/site_logos.dart';
import '../../../core/perf/startup_timing_stub.dart'
    if (dart.library.js_interop) '../../../core/perf/startup_timing_web.dart' as timing;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/light_image.dart';
import '../../../core/widgets/tirlink_wordmark.dart';
import '../domain/cargo_categories.dart';
import 'cargo_marketplace_screen.dart' show HomeRoadScene;

/// The soft opening (owner, 22.12.2026, choice A, tap.az as the sample:
/// "yumşaq açılış ver … kəskin keçid olmasın"): opened on Yüklər on a phone,
/// the start-up logo stays over the page until the page's own pictures — the
/// road, the header logo, İş Mərkəzi and the load-type icons — are drawn;
/// then it melts away (index.html, html.fl-soft-open). Nothing new is asked:
/// these are the pictures the page draws anyway, from the same image cache.
class FirstScreenPictures {
  FirstScreenPictures._();

  /// Fast opening (owner, 22.12.2026: "1.5 saniyəni keçməsin"): the logo
  /// starts to melt at the latest this long after the site began to open, so
  /// with the 450 ms fade the page stands at 1.5 s. A phone that needs longer
  /// for the page itself opens it as soon as it is drawn.
  static const leaveBy = Duration(milliseconds: 1050);

  /// What is left of [leaveBy] when the page has been open for [openMs].
  static Duration timeLeft(double openMs) {
    if (openMs < 0) return Duration.zero;
    final left = leaveBy - Duration(milliseconds: openMs.round());
    return left.isNegative ? Duration.zero : left;
  }

  static List<ImageProvider> _own() {
    final day = AppColors.isDay;
    return [
      AssetImage(HomeRoadScene.assetFor(day: day)),
      AssetImage('assets/images/jobs/job_center_${day ? 'day' : 'night'}.png'),
      for (final code in {...kCategoryTruckTypes, 'groupage'}) AssetImage(categoryIconAsset(code, night: !day)),
    ];
  }

  /// Done when the pictures are on the page (or failed), at most [timeLeft].
  /// [logos] = the Baş admin's logos being read.
  static Future<void> ready({required Future<void> logos}) => settled([
        for (final p in _own()) loaded(p),
        logos.then((_) {
          final url = SiteLogos.homeLogo.value;
          return loaded(url == null ? AssetImage(TirLinkWordmark.themedLogoAsset) as ImageProvider : LightNetworkImage(url, 256));
        }),
      ], atMost: timeLeft(timing.startupNow().toDouble()));

  /// All of [parts], never waited for longer than [atMost], never an error;
  /// then one more drawn frame, so the page is really on the screen before the
  /// logo starts to melt.
  static Future<void> settled(List<Future<void>> parts, {required Duration atMost}) async {
    try {
      if (atMost > Duration.zero) await Future.wait(parts).timeout(atMost);
    } catch (_) {}
    await SchedulerBinding.instance.endOfFrame;
  }

  /// Done when [picture] is decoded or could not be loaded.
  static Future<void> loaded(ImageProvider picture) {
    final done = Completer<void>();
    final stream = picture.resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    void end() {
      if (done.isCompleted) return;
      done.complete();
      // Not inside the stream's own call (it may answer at once).
      scheduleMicrotask(() => stream.removeListener(l));
    }

    l = ImageStreamListener((image, _) {
      image.dispose();
      end();
    }, onError: (_, __) => end());
    stream.addListener(l);
    return done.future;
  }
}
