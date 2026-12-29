import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The Baş admin's bonus on the worker's card — the owner's own design
/// (SVG, approved 05.12.2026): a coral gift with white lines, the green
/// "BONUS" pill, a dark box with a green frame running to the card's right
/// edge with the amount, and the small "Bonusu Götür" button under it.
/// The shapes are the SVG's own paths (drawn in code, no picture file); the
/// three texts are real text, so every language works.
class AdbizBonusRibbon extends StatelessWidget {
  /// The amount as shown, e.g. "100 AZN".
  final String amount;
  final String bonusWord, takeLabel;
  final VoidCallback? onTake;

  /// The width of the whole piece (the approved mockup: 157 pt).
  final double width;
  const AdbizBonusRibbon(
      {super.key, required this.amount, required this.bonusWord, required this.takeLabel, this.onTake, this.width = 157});

  /// The design's own size (SVG units).
  static const double kW = 7852, kH = 4200;

  @override
  Widget build(BuildContext context) {
    final s = width / kW;
    // A box of the design (SVG units, origin = the piece's top left).
    Widget at(double l, double t, double r, double b, Widget child) =>
        Positioned(left: l * s, top: t * s, width: (r - l) * s, height: (b - t) * s, child: child);
    // A text whose capitals are [cap] units tall (Arial: caps = 0.716 em).
    Widget text(String v, double cap, {Alignment align = Alignment.center}) => Align(
          alignment: align,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: align,
            child: Text(v,
                maxLines: 1,
                style: TextStyle(fontSize: cap / 0.716 * s, height: 1, fontWeight: FontWeight.w600, color: AppColors.adbBonusText)),
          ),
        );
    return SizedBox(
      key: const ValueKey('adb-my-bonus-ribbon'),
      width: width,
      height: kH * s,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CustomPaint(painter: _BonusPainter(s))),
        at(454, 2700, 2980, 3420, text(bonusWord, 537)),
        at(1736, 900, 7338, 2920, Padding(
          padding: EdgeInsets.only(left: 2300 * s),
          child: text(amount, 651, align: Alignment.centerRight),
        )),
        at(3543, 3403, 7382, 4193, Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('adb-my-bonus-take'),
            borderRadius: BorderRadius.circular(236 * s),
            onTap: onTake,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 300 * s),
              child: text(takeLabel, 332),
            ),
          ),
        )),
      ]),
    );
  }
}

class _BonusPainter extends CustomPainter {
  final double s;
  _BonusPainter(this.s);

  static final Map<String, Path> _paths = {
    for (final e in adbizBonusPaths.entries) e.key: adbizSvgPath(e.value, dx: -12640, dy: -8720),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(s);
    void fill(String name, Color c) => canvas.drawPath(_paths[name]!, Paint()..color = c..isAntiAlias = true);
    fill('frame', AppColors.adbBonusGreen);
    fill('inner', AppColors.adbBonusBox);
    fill('giftBody', AppColors.adbBonusGift);
    fill('giftLines', AppColors.adbBonusText);
    fill('pill', AppColors.adbBonusGreen);
    fill('buttonFrame', AppColors.adbBonusGreen);
    fill('buttonInner', AppColors.adbBonusBox);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BonusPainter old) => old.s != s;
}

/// A path from SVG path data (M m L l H h V v C c Z z — what the owner's
/// CorelDRAW file uses), moved by [dx] / [dy]; even-odd fill like the file.
Path adbizSvgPath(String d, {double dx = 0, double dy = 0}) {
  final path = Path()..fillType = PathFillType.evenOdd;
  final tokens = RegExp(r'[MmLlHhVvCcZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?').allMatches(d).map((m) => m.group(0)!).toList();
  var i = 0, cmd = 'M';
  double x = 0, y = 0, sx = 0, sy = 0;
  double n() => double.parse(tokens[i++]);
  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  while (i < tokens.length) {
    if (isCmd(tokens[i])) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    switch (cmd.toLowerCase()) {
      case 'm':
        final a = n(), b = n();
        x = rel ? x + a : a;
        y = rel ? y + b : b;
        sx = x;
        sy = y;
        path.moveTo(x + dx, y + dy);
        cmd = rel ? 'l' : 'L'; // later pairs are lines
      case 'l':
        final a = n(), b = n();
        x = rel ? x + a : a;
        y = rel ? y + b : b;
        path.lineTo(x + dx, y + dy);
      case 'h':
        final a = n();
        x = rel ? x + a : a;
        path.lineTo(x + dx, y + dy);
      case 'v':
        final b = n();
        y = rel ? y + b : b;
        path.lineTo(x + dx, y + dy);
      case 'c':
        final v = [n(), n(), n(), n(), n(), n()];
        final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
        path.cubicTo(v[0] + ox + dx, v[1] + oy + dy, v[2] + ox + dx, v[3] + oy + dy, v[4] + ox + dx, v[5] + oy + dy);
        x = v[4] + ox;
        y = v[5] + oy;
      case 'z':
        path.close();
        x = sx;
        y = sy;
        if (i < tokens.length && !isCmd(tokens[i])) cmd = 'L';
    }
  }
  return path;
}

/// The owner's SVG paths (CorelDRAW units), unchanged.
const Map<String, String> adbizBonusPaths = {
  'frame': 'M20491.95 9402.21l-5784.31 0c-302.09,0 -549.29,248.68 -549.29,552.58l0 1350.76c0,303.9 247.18,552.58 549.29,552.58l5784.31 0 0 -2455.92z',
  'inner': 'M20240.99 9620.2l-5535.46 0c-181.9,0 -329.19,152.34 -329.19,334.59l0 1350.76c0,182.25 147.28,334.59 329.19,334.59l5535.46 0 0 -2019.94z',
  'giftBody': 'M12843.59 10288.36c-189.43,-136.07 -254.05,-364.52 -136.96,-573.93 83.22,-148.85 222.54,-226.65 389.69,-236.52 129.79,-7.67 265.65,25.72 385.6,73.36 21.19,8.43 44.31,18.2 68.58,29.09 -19.7,-109.87 -24.67,-221.07 -14.94,-319.68 28.77,-291.48 192.16,-537.61 512.41,-533.19 238.96,3.3 404.12,172.15 428.29,402.82 17.73,68.08 19.97,136.41 13.11,204.32l123.32 -69.99c134.08,-76.1 303.37,-48.56 402.43,70.96 81.36,98.16 218.57,342 247.92,464.32 22.5,93.76 0.73,188.13 -53.52,261.43l442.47 811.41c41.53,76.15 49.09,160.67 22.95,243.31 -25.73,81.36 -80.03,146.38 -154.96,187.1 -226.1,122.84 -452.01,246.23 -674.87,374.89 -222.86,128.67 -442.67,262.63 -662.11,397.01 -72.73,44.54 -156.19,59.05 -239.51,40.66 -84.64,-18.68 -154.05,-67.5 -199.24,-141.54l-481.46 -788.89c-90.61,10.34 -183.22,-18 -253.18,-84.37 -91.25,-86.58 -233.82,-327.33 -278.15,-446.87 -50.09,-135.09 -1.04,-282.38 112.13,-365.7z',
  'giftLines': 'M13151.68 10269.16c-75.95,-18.01 -155.84,-50.03 -217.41,-92.28 -133.45,-91.58 -187.41,-241.44 -102.77,-392.82 126.02,-225.41 403.13,-177.1 597.39,-99.93 107.67,42.77 304.72,141.69 385.3,223.01 10.1,10.18 18.64,21.16 25.61,32.77l2.31 0.91 0.37 -2.46c-6.58,-11.83 -11.81,-24.72 -15.58,-38.56 -213.29,-288.48 -256.9,-1035.92 218.95,-1029.35 173.42,2.39 276.22,124.05 288.8,285.41 47.78,162.72 -39.17,391.07 -61.56,465.85l410.14 -232.76c75.91,-42.39 168.05,-26.66 221.47,37.79 65.28,78.76 195.51,308.79 218.92,406.34 18.34,76.44 -17.02,154.42 -88.09,194.27l-5.9 3.3 496.46 910.42c22.61,41.47 26.68,85.58 12.14,131.55 -14.54,45.98 -43.65,80.99 -86.78,104.43 -579.73,314.98 -780.75,431.04 -1343.4,775.62 -41.87,25.63 -86.75,33.33 -133.84,22.94 -47.08,-10.4 -83.24,-35.98 -107.85,-76.29l-540.21 -885.16 -5.81 3.45c-70.05,41.63 -155.26,33.27 -212.29,-20.84 -72.77,-69.05 -206.88,-296.85 -242.44,-392.76 -29.11,-78.49 3.35,-166.15 78,-210.7l208.07 -124.15zm2218.39 757.37l-559.75 304.12 -521.44 -903.16c92.4,-60.95 542.33,-309.19 580.34,-319.44l500.85 918.48zm-603.6 -1488.08c52.87,63.78 170.81,278.18 185.53,339.55l-740.65 415.2 -194.21 -336.38 749.33 -418.37zm-769.23 311.48c-21.96,-80.52 -202.93,-810.02 40.21,-806.67 244.37,3.37 36.27,755.09 -40.21,806.67zm21.14 1957l543.25 -332.7 -521.44 -903.16c-98.98,49.55 -538.93,315.07 -566.81,342.86l545 893zm-986.92 -1266.77c28.81,77.67 155.51,287.01 201.3,330.45l729.9 -433.83 -194.21 -336.38 -736.99 439.76zm654.37 -510.44c-58.76,-59.28 -581.8,-378.77 -700.47,-166.53 -83.19,148.79 145.45,226.08 238.47,243.25 148.61,27.42 306.24,-0.74 462,-76.72z',
  'pill': 'M15212.8 11415.71c11.28,-6.64 23.07,-12.59 35.31,-17.84 50.15,-21.52 104.29,-29.79 158.61,-29.79 87.42,0 174.52,20.07 241.64,79.16 64.35,56.64 97.49,133.19 100.48,218.55 0.99,28.22 -6.27,54.88 -19.61,77.64 24.4,44.8 34.91,94.68 34.91,145.82 0,57.65 -16.34,112.37 -47.33,161 -32.85,51.55 -79.61,89.78 -135.98,113.34 -53.15,22.22 -111.16,30.11 -168.45,30.11 -88.86,0 -176.34,-21.16 -245.02,-80.29 -1.74,-1.49 -3.45,-3 -5.14,-4.52 -26.88,24.78 -58.23,43.96 -92.36,58.07 -48.71,20.13 -102.13,26.74 -154.5,26.74 -57.45,0 -118.53,-6.03 -171.44,-29.85 -16.19,-7.29 -31.71,-15.71 -46.39,-25.32 -26.34,28.13 -63.78,45.75 -105.2,45.75l-104.86 0c-41.56,0 -78.4,-16.09 -105.27,-45.34 -26.32,27.9 -63.6,45.34 -104.82,45.34l-97.01 0c-44.51,0 -84.42,-20.34 -110.9,-52.2 -64.97,42.16 -140.88,61.62 -221.67,61.62 -98.55,0 -190.25,-28.36 -263.61,-91.87 -10.49,10.21 -21.84,19.63 -34.03,28.18 -40.86,28.67 -87.97,44.51 -137.38,49.92 -45.31,4.95 -96.29,4.35 -141.89,4.35l-176.54 0c-79.42,0 -144.2,-64.77 -144.2,-144.2l0 -518.39c0,-79.42 64.78,-144.2 144.2,-144.2l207.31 0c37.94,0 78.58,0.74 116.01,7.11 39.87,6.78 77.45,21.47 110.93,44.17 17.02,11.54 32.44,24.87 46.24,39.72 30.27,-28.8 64.87,-52.21 103.56,-68.54 53.25,-22.48 110.35,-31.87 167.95,-31.87 81.25,0 157.5,19.56 222.81,61.98 26.49,-32.07 66.53,-52.57 111.21,-52.57l101.6 0c42.39,0 79.88,16.75 106.87,47.11 26.4,-28.92 64.38,-47.11 106.47,-47.11l97.02 0c19.63,0 38.36,3.95 55.45,11.11 17.07,-7.16 35.81,-11.11 55.44,-11.11l104.98 0c39.27,0 74.95,15.83 101,41.44 26.05,-25.61 61.73,-41.44 101,-41.44l104.98 0c37.59,0 71.9,14.51 97.62,38.22z',
  'buttonFrame': 'M16419.1 12122.66c-129.72,0 -236.04,106.33 -236.04,236.04l0 318.17c0,129.72 106.32,236.05 236.04,236.05l3367.36 0c129.72,0 236.05,-106.33 236.05,-236.05l0 -318.17c0,-129.71 -106.33,-236.04 -236.05,-236.04l-3367.36 0z',
  'buttonInner': 'M16419.11 12160.48c-108.84,0 -198.23,89.39 -198.23,198.23l0 318.16c0,108.84 89.39,198.22 198.23,198.22l3367.35 0c108.84,0 198.22,-89.38 198.22,-198.22l0 -318.16c0,-108.84 -89.38,-198.23 -198.22,-198.23l-3367.35 0z',
};
