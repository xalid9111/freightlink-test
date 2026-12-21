// Yüklər's background picture is fetched by index.html before the app starts
// (owner, 21.12.2026): only on Yüklər, only on a phone, only the chosen
// mode's picture, at low priority (never in front of main.dart.js).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart' show HomeRoadScene;

void main() {
  final html = File('web/index.html').readAsStringSync();
  final start = html.indexOf('<script id="home-road-preload">');
  final block = html.substring(start, html.indexOf('</script>', start));

  test('present, low priority, one picture', () {
    expect(start, greaterThan(0));
    expect(block, contains("l.setAttribute('fetchpriority', 'low')"));
    expect(block, contains("l.as = 'fetch'"));
    expect(block, contains("l.crossOrigin = 'anonymous'"));
    expect(block, contains("'assets/assets/images/home_road_' + (day ? 'day' : 'night') + '.jpg'"));
  });

  test('only Yüklər, only a phone, the saved mode', () {
    expect(block, contains("h === '' || h === '/' || h === '/cargo'"));
    expect(block, contains('window.innerWidth >= 1100'));
    expect(block, contains("localStorage.getItem('flutter.app_theme_mode') === '\"day\"'"));
  });

  test('the same files the page draws', () {
    expect('assets/${HomeRoadScene.assetFor(day: true)}', 'assets/assets/images/home_road_day.jpg');
    expect('assets/${HomeRoadScene.assetFor(day: false)}', 'assets/assets/images/home_road_night.jpg');
  });

  test('after main.dart.js and the fonts', () {
    expect(html.indexOf('rel="preload" href="main.dart.js"'), lessThan(start));
    expect(html.indexOf('KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2'), lessThan(start));
  });
}
