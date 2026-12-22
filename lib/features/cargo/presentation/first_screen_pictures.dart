import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/brand/site_logos.dart';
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

  /// Never longer than this: then the page opens with what has come.
  static const longest = Duration(milliseconds: 1500);

  static List<ImageProvider> _own() {
    final day = AppColors.isDay;
    return [
      AssetImage(HomeRoadScene.assetFor(day: day)),
      AssetImage('assets/images/jobs/job_center_${day ? 'day' : 'night'}.png'),
      for (final code in {...kCategoryTruckTypes, 'groupage'}) AssetImage(categoryIconAsset(code, night: !day)),
    ];
  }

  /// Done when the pictures are on the page (or failed), at most [longest].
  /// [logos] = the Baş admin's logos being read.
  static Future<void> ready({required Future<void> logos}) => settled([
        for (final p in _own()) loaded(p),
        logos.then((_) {
          final url = SiteLogos.homeLogo.value;
          return loaded(url == null ? AssetImage(TirLinkWordmark.themedLogoAsset) as ImageProvider : LightNetworkImage(url, 256));
        }),
      ]);

  /// All of [parts] and then two drawn frames (the pictures really on the
  /// screen); never longer than [atMost], never an error.
  static Future<void> settled(List<Future<void>> parts, {Duration atMost = longest}) async {
    Future<void> all() async {
      await Future.wait(parts);
      await SchedulerBinding.instance.endOfFrame;
      await SchedulerBinding.instance.endOfFrame;
    }

    try {
      await all().timeout(atMost);
    } catch (_) {}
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
