import 'package:flutter/material.dart';
import '../router/browser_nav.dart';
import 'flag_font.dart';
import 'page_ground_stub.dart' if (dart.library.js_interop) 'page_ground_web.dart' as page_ground;

/// One set of app colours. [dark] is the approved "night map" design
/// (dark navy ground, orange accent, teal route colour) and must never
/// change; [light] is the day mode (white ground) chosen in Settings.
class AppPalette {
  final Brightness brightness;
  final Color background, hero, card, cardAlt, line, lineSoft, text, textSoft;
  final Color accent, accentFill, myBubble, route, routeSoft, blue, online, danger;
  final Color urgentBg, urgentFg, newBg, newFg;

  /// Night colours chosen by the admin (night_theme.dart, 0076): accent
  /// tint of the bars (0…1), soft glow under cards / buttons (0…1), and
  /// whether this is such a palette (then the navy-only colours below
  /// follow it). All three are 0 / false for the classic night and day.
  final double gradient, glow;
  final bool custom;

  /// The "Neumorf" look (owner, 24.11.2026, SQL 0137): soft grey raised
  /// cards, pressed-in fields and an orange accent, at night and by day.
  /// Switched on / off by the admin (Dizayn və Rənglər); off = as before.
  final bool neumorph;
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.hero,
    required this.card,
    required this.cardAlt,
    required this.line,
    required this.lineSoft,
    required this.text,
    required this.textSoft,
    required this.accent,
    required this.accentFill,
    required this.myBubble,
    required this.route,
    required this.routeSoft,
    required this.blue,
    required this.online,
    required this.danger,
    required this.urgentBg,
    required this.urgentFg,
    required this.newBg,
    required this.newFg,
    this.gradient = 0,
    this.glow = 0,
    this.custom = false,
    this.neumorph = false,
  });

  /// Night (the existing look, unchanged).
  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF02050C), // page ground = sea of the live map
    hero: Color(0xFF02050C), // map panel, bars, inputs (same tone as the page)
    card: Color(0xFF0C1322),
    cardAlt: Color(0xFF131B2B),
    line: Color(0xFF1C2638),
    lineSoft: Color(0xFF161F30),
    text: Color(0xFFF2F4F7),
    textSoft: Color(0xFF9AA4B5),
    accent: Color(0xFFFF6B33), // orange on dark (text/icons)
    accentFill: Color(0xFFD4420E), // orange fills with white text
    myBubble: Color(0xFFC93D0C),
    route: Color(0xFF2BB3A9), // teal: route lines, done steps
    routeSoft: Color(0xFF0F2B2A),
    blue: Color(0xFF3BA3FF),
    online: Color(0xFF4ADE80),
    danger: Color(0xFFFF6B6B),
    // Badge tints (background, foreground) — readable on dark cards.
    urgentBg: Color(0xFF3A1A10),
    urgentFg: Color(0xFFFF8A5C),
    newBg: Color(0xFF0F2B2A),
    newFg: Color(0xFF5FD4C9),
  );

  /// Day: white ground, light cards with soft borders, same orange / teal.
  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    hero: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFF2F5F9),
    line: Color(0xFFE2E7EE),
    lineSoft: Color(0xFFEDF1F5),
    text: Color(0xFF0F1B2D),
    textSoft: Color(0xFF5B6676),
    accent: Color(0xFFE8521A),
    accentFill: Color(0xFFE8521A),
    myBubble: Color(0xFFE8521A),
    route: Color(0xFF12998F),
    routeSoft: Color(0xFFE1F5F2),
    blue: Color(0xFF1F7FE0),
    online: Color(0xFF16A34A),
    danger: Color(0xFFDC2626),
    urgentBg: Color(0xFFFFEADF),
    urgentFg: Color(0xFFC2410C),
    newBg: Color(0xFFE1F5F2),
    newFg: Color(0xFF0F766E),
  );

  /// Neumorf at night (owner's approved picture, 24.11.2026): graphite
  /// ground, raised graphite cards, orange accent.
  static const neuDark = AppPalette(
    brightness: Brightness.dark,
    // Livelier night (owner's picture, 24.11.2026: "daha canlı və daha
    // gözəldir"): a blue-tinted graphite, a hotter orange, bluish soft text.
    // The owner's ground (30.11.2026: his picture, #1C2029 — "yarımçıq
    // olan arxa fonu sil və əvəzinə bunu qoy").
    background: Color(0xFF1C2029),
    hero: Color(0xFF1C222A),
    card: Color(0xFF242A33),
    // Pressed-in parts a little darker (owner, 30.11.2026: "batıq olan və
    // dərinlik görünən hissələri bir az tündləşdir").
    cardAlt: Color(0xFF15191F),
    line: Color(0xFF323A46),
    lineSoft: Color(0xFF2A313B),
    text: Color(0xFFF2F5FA),
    textSoft: Color(0xFF96A6BE),
    accent: Color(0xFFFF5A12),
    accentFill: Color(0xFFFF3A00),
    myBubble: Color(0xFFD93A06),
    route: Color(0xFF2BB3A9),
    routeSoft: Color(0xFF1E3438),
    blue: Color(0xFF4C9BFF),
    online: Color(0xFF14E86E),
    danger: Color(0xFFFF6B6B),
    urgentBg: Color(0xFF3A241C),
    urgentFg: Color(0xFFFF8A5C),
    newBg: Color(0xFF1E3438),
    newFg: Color(0xFF5FD4C9),
    custom: true,
    neumorph: true,
  );

  /// Neumorf by day (owner's approved picture, 24.11.2026): light grey
  /// ground, raised light cards with white light and grey shade.
  static const neuLight = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFE8EBF0),
    hero: Color(0xFFE8EBF0),
    card: Color(0xFFEDF0F4),
    cardAlt: Color(0xFFDFE3E9),
    line: Color(0xFFD3D8DF),
    lineSoft: Color(0xFFDDE2E8),
    text: Color(0xFF262A31),
    textSoft: Color(0xFF656C77),
    accent: Color(0xFFE8521A),
    accentFill: Color(0xFFE8521A),
    myBubble: Color(0xFFE8521A),
    route: Color(0xFF12998F),
    routeSoft: Color(0xFFD9EEEB),
    blue: Color(0xFF1F7FE0),
    online: Color(0xFF16A34A),
    danger: Color(0xFFDC2626),
    urgentBg: Color(0xFFFFE2D3),
    urgentFg: Color(0xFFC2410C),
    newBg: Color(0xFFD9EEEB),
    newFg: Color(0xFF0F766E),
    neumorph: true,
  );

  bool get isDay => brightness == Brightness.light;
}

/// The app's colours for the current mode (night unless the user chose day
/// in Settings; set once at start-up in main.dart, a change reloads the
/// app). Keep this the only place colours are defined so screens stay
/// visually consistent.
class AppColors {
  AppColors._();
  static AppPalette _p = AppPalette.dark;
  static AppPalette get palette => _p;
  static bool get isDay => _p.isDay;
  static void use(AppPalette p) {
    _p = p;
    // The browser's own ground follows (Safari 26 tints its bars with it).
    final c = p.background.toARGB32() & 0xFFFFFF;
    page_ground.applyPageGround('#${c.toRadixString(16).padLeft(6, '0').toUpperCase()}',
        neumorph: p.neumorph, day: p.isDay);
  }

  /// The "Neumorf" look is on (0137).
  static bool get neumorph => _p.neumorph;
  /// Neumorf: the shade (lower right) and the light (upper left) of a
  /// raised card.
  // Night: the same distance from the owner's ground (#1C2029, 30.11.2026)
  // as from the old one, so raised edges stay as soft as approved.
  static Color get neuShade => isDay ? const Color(0xFFC3C9D3) : const Color(0xFF0E1217);
  static Color get neuLight => isDay ? const Color(0xFFFFFFFF) : const Color(0xFF2A2F39);
  /// The deepest corner of a pressed-in part (upper left); by day the shade.
  static Color get neuInsetShade => isDay ? neuShade : const Color(0xFF0B0E13);
  /// A raised neumorf surface's two shadows (Neumorf only; empty otherwise).
  ///
  /// At night the owner's chosen "Qabarıq yastıq" (30.11.2026, variant 1):
  /// one light from the upper left — a deep soft shadow cast lower right
  /// (CSS 7 px / 16 px, black 55 %) and a faint light upper left (CSS −5 px /
  /// 13 px, white 3.5 %); Flutter's blurRadius = (CSS blur / 2 − 0.5) / 0.577.
  /// By day as approved.
  static List<BoxShadow> neuRaised({double depth = 1}) => !neumorph
      ? const []
      : isDay
          ? [
              BoxShadow(color: neuShade, offset: Offset(5 * depth, 5 * depth), blurRadius: 12 * depth),
              BoxShadow(color: neuLight, offset: Offset(-4 * depth, -4 * depth), blurRadius: 10 * depth),
            ]
          : [
              BoxShadow(color: const Color(0x8C000000), offset: Offset(7 * depth, 7 * depth), blurRadius: 13 * depth),
              BoxShadow(color: const Color(0x09FFFFFF), offset: Offset(-5 * depth, -5 * depth), blurRadius: 10.4 * depth),
            ];

  /// The raised surface itself at night ("Qabarıq yastıq"): lit upper left,
  /// darker lower right; null by day / in the classic look (plain card).
  static Gradient? get neuSurfaceGradient => !neumorph || isDay
      ? null
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A303A), Color(0xFF242A33), Color(0xFF1F242C)],
          stops: [0, 0.45, 1],
        );

  /// Load-type tiles on the Loads page and the load form (owner,
  /// 21.10.2026). Day: a white tile, dark navy picture and text, a thin
  /// light grey border. Night: a dark navy tile, white picture and text, a
  /// thin blue-grey border. Selected: orange.
  /// An admin's night palette (0076) uses its own card / line colours.
  static Color get tileBg => isDay ? const Color(0xFFFFFFFF) : (_p.custom ? _p.card : const Color(0xFF0E1A2E));
  static Color get tileFg => isDay ? const Color(0xFF16243A) : const Color(0xFFFFFFFF);
  static Color get tileLine => isDay ? const Color(0xFFE2E7EE) : (_p.custom ? _p.line : const Color(0xFF2A3B57));
  /// Plate behind a brand logo: white in day and night, so dark logos stay
  /// readable (owner, 25.10.2026); letters on it are dark.
  static Color get logoPlate => const Color(0xFFFFFFFF);
  static Color get logoPlateText => const Color(0xFF16243A);
  static Color get tileSelectedBg =>
      isDay ? const Color(0xFFFFEADF) : (_p.custom ? Color.lerp(_p.card, _p.accent, 0.14)! : const Color(0xFF1A1410));

  /// Accent tint of the top / bottom bars (0 = none, the classic look).
  static double get gradient => _p.gradient;
  /// Soft glow level under cards and buttons (0 = none, the classic look).
  static double get glow => _p.glow;

  /// Ground of a big / small card without a picture (both modes).
  static const Color sizeCardBg = Color(0xFF16243A);
  /// WhatsApp brand green (call sheet).
  static const Color whatsapp = Color(0xFF25D366);
  /// Azerbaijani number plate (TIRPark exit sheet, owner 03.11.2026): a real
  /// plate looks the same by day and night — white plate, black letters,
  /// the flag's blue / red / green.
  static const Color plateWhite = Color(0xFFFFFFFF);
  static const Color plateInk = Color(0xFF111418);
  static const Color plateFlagBlue = Color(0xFF00B5E2);
  static const Color plateFlagRed = Color(0xFFEF3340);
  static const Color plateFlagGreen = Color(0xFF509E2F);
  // İş Mərkəzi form banners (owner's pictures, 28.10.2026): the same
  // dusk photo in day and night, so the same colours.
  static const Color jobBannerBg = Color(0xFF0B1422);
  static const Color jobBannerAccent = Color(0xFF29B6F6);
  /// VIP gold (TIR Bazarı and VIP loads, owner 23.10.2026).
  /// İrəli çək / VIP / Premium (owner's icons, 25.10.2026): green, orange,
  /// gold — a little deeper by day so the text stays readable.
  static Color get promoBump => isDay ? const Color(0xFF16A34A) : const Color(0xFF34D46A);
  static Color get promoVip => isDay ? const Color(0xFFE2620A) : const Color(0xFFFF9124);
  static Color get promoPremium => isDay ? const Color(0xFFB98600) : const Color(0xFFFFC83D);
  /// UTEP Reklam owner panel (owner's picture, 10.11.2026): dark teal glass
  /// at night, a light version by day — only inside the UTEP module. In
  /// Neumorf (owner, 30.11.2026: "Neuro reklam bölməsinə tətbiq olunmayıb")
  /// the ground, panels, lines, texts and the chosen colour follow the
  /// Neumorf palette (orange accent); the money colours stay.
  static Color get adbBg => neumorph ? background : isDay ? const Color(0xFFF2F7F7) : const Color(0xFF061416);
  static Color get adbBgGlow => neumorph ? background : isDay ? const Color(0xFFDDEFEE) : const Color(0xFF0C2E30);
  static Color get adbPanel => neumorph ? card : isDay ? const Color(0xFFFFFFFF) : const Color(0xFF0C2225);
  static Color get adbPanelHi => neumorph ? card : isDay ? const Color(0xFFE6F4F2) : const Color(0xFF0F3634);
  static Color get adbLine => neumorph ? lineSoft : isDay ? const Color(0xFFCFE3E1) : const Color(0xFF1C4447);
  static Color get adbTeal => neumorph ? accent : isDay ? const Color(0xFF0E8C80) : const Color(0xFF1FC7B4);
  static Color get adbText => neumorph ? text : isDay ? const Color(0xFF10262A) : const Color(0xFFFFFFFF);
  static Color get adbTextSoft => neumorph ? textSoft : isDay ? const Color(0xFF5B7276) : const Color(0xFFB4C6C8);
  static Color get adbIncome => isDay ? const Color(0xFF16A34A) : const Color(0xFF4ADE80);
  static Color get adbSpend => isDay ? const Color(0xFFDC2626) : const Color(0xFFFF6B6B);
  static Color get adbNet => isDay ? const Color(0xFF2563EB) : const Color(0xFF3BA2FF);
  /// Xalis gəlir on the four-part card (owner's design, 21.11.2026).
  static Color get adbGold => isDay ? const Color(0xFFB7791F) : const Color(0xFFFFD166);
  /// The month / year cards (owner's picture, 10.11.2026): dark green top =
  /// net income, red bottom = the days' minus / plus; the same by day and night.
  static const Color adbTileNet = Color(0xFF2E6B63);
  static const Color adbTileGap = Color(0xFFA52A1A);
  static const Color adbTileText = Color(0xFFFFFFFF);
  /// The worker's neon bar (owner's picture, 10.11.2026, "daha canlı"):
  /// a neon green line in a thin outlined capsule; by day a deeper green so
  /// it reads on white. The star at the end has the same green (night too).
  static Color get adbStar => isDay ? const Color(0xFF16A34A) : const Color(0xFF3DFF6E);
  static Color get adbNeon => isDay ? const Color(0xFF16A34A) : const Color(0xFF3DFF6E);
  static Color get adbNeonCore => isDay ? const Color(0xFF0B6B2C) : const Color(0xFFF2FFF4);
  static Color get adbTrack => isDay ? const Color(0xFFEAF6EE) : const Color(0xFF05090A);
  /// The bar's fill (owner's picture, 10.11.2026): dark red at the start,
  /// then red, orange, yellow and green at the target; day and night.
  static const List<Color> adbHeat = [Color(0xFF7A0A0A), Color(0xFFD7261E), Color(0xFFFF7A00), Color(0xFFFFE81A), Color(0xFF3DFF6E)];
  static Color get adbStarIcon => isDay ? const Color(0xFF0B6B2C) : const Color(0xFFFFFFFF);
  static const Color vipGold = Color(0xFFFFC83D);
  /// VIP medal: gold rim shade and the dark centre / ribbons.
  static const Color vipGoldDark = Color(0xFF7A5200);
  static const Color vipInk = Color(0xFF1A1206);
  /// VIP picture frame (owner, 24.10.2026): light gold of the metal shine
  /// and the white of the small sparkles.
  static const Color vipGoldLight = Color(0xFFFFF0B3);
  static const Color vipSpark = Color(0xFFFFFDF2);

  static Color get background => _p.background;
  static Color get hero => _p.hero;
  static Color get card => _p.card;
  static Color get cardAlt => _p.cardAlt;
  static Color get line => _p.line;
  static Color get lineSoft => _p.lineSoft;
  static Color get text => _p.text;
  static Color get textSoft => _p.textSoft;
  static Color get accent => _p.accent;
  static Color get accentFill => _p.accentFill;
  static Color get myBubble => _p.myBubble;
  static Color get route => _p.route;
  static Color get routeSoft => _p.routeSoft;
  static Color get blue => _p.blue;
  static Color get online => _p.online;
  static Color get danger => _p.danger;
  static Color get urgentBg => _p.urgentBg;
  static Color get urgentFg => _p.urgentFg;
  static Color get newBg => _p.newBg;
  static Color get newFg => _p.newFg;
}

/// WhatsApp-like chat palette, so chats feel familiar.
class ChatPalette {
  final Color background, dots, mine, theirs, meta, readTick, dateChip, text;
  const ChatPalette({
    required this.text,
    required this.background,
    required this.dots,
    required this.mine,
    required this.theirs,
    required this.meta,
    required this.readTick,
    required this.dateChip,
  });

  static const dark = ChatPalette(
    text: Color(0xFFFFFFFF), // message text on both bubbles
    background: Color(0xFF0B141A),
    dots: Color(0xFF13212A),
    mine: Color(0xFF005C4B),
    theirs: Color(0xFF1F2C34),
    meta: Color(0xFF8696A0),
    readTick: Color(0xFF53BDEB),
    dateChip: Color(0xFF182229),
  );

  static const light = ChatPalette(
    text: Color(0xFF111B21),
    background: Color(0xFFEFEAE2),
    dots: Color(0xFFE2DBD0),
    mine: Color(0xFFD9FDD3),
    theirs: Color(0xFFFFFFFF),
    meta: Color(0xFF667781),
    readTick: Color(0xFF34A6E0),
    dateChip: Color(0xFFFFFFFF),
  );
}

class ChatColors {
  ChatColors._();
  static ChatPalette get _p => AppColors.isDay
      ? ChatPalette.light
      : (AppColors.palette.custom ? _custom(AppColors.palette) : ChatPalette.dark);

  /// Chats in an admin's night palette (0076): page, cards and buttons of
  /// that palette; the read tick keeps its blue.
  static ChatPalette _custom(AppPalette p) => ChatPalette(
        text: p.text,
        background: p.background,
        dots: Color.lerp(p.background, p.line, 0.35)!,
        mine: Color.lerp(p.accentFill, p.background, 0.25)!,
        theirs: p.card,
        meta: p.textSoft,
        readTick: ChatPalette.dark.readTick,
        dateChip: p.card,
      );
  static Color get background => _p.background;
  static Color get dots => _p.dots;
  static Color get mine => _p.mine;
  static Color get theirs => _p.theirs;
  static Color get meta => _p.meta;
  static Color get readTick => _p.readTick;
  static Color get dateChip => _p.dateChip;
  static Color get text => _p.text;
}

/// The whole app uses ONE font: Arial (bundled; see pubspec.yaml).
/// `display` (headings, prices) and `mono` (ids, small caps labels) only
/// change size / weight / spacing — never the font.
class AppFonts {
  AppFonts._();

  static const family = 'Arial';

  /// Characters Arial does not have: country flags (see flag_font.dart),
  /// the ₺ ₼ ₽ ₾ and ✓ signs (assets/fonts/signs, stage 3 — no 195 KB font
  /// from Google for them any more).
  static const fallback = [kFlagFontFamily, 'TirLinkSigns', 'TirLinkCheck'];

  static TextStyle display({double size = 22, Color? color, FontWeight weight = FontWeight.w600, double? height}) =>
      TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontSize: size, color: color, fontWeight: weight, height: height, letterSpacing: 0.2);

  static TextStyle mono({double size = 11, Color? color, FontWeight weight = FontWeight.w500, double letterSpacing = 0.6}) =>
      TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontSize: size, color: color, fontWeight: weight, letterSpacing: letterSpacing);
}

class AppTheme {
  AppTheme._();

  /// Theme of the current mode (AppColors.palette): night = the approved
  /// dark design, day = the same layout on white.
  static ThemeData get current {
    final brightness = AppColors.palette.brightness;
    final base = ThemeData(useMaterial3: true, brightness: brightness, fontFamily: AppFonts.family, fontFamilyFallback: AppFonts.fallback);
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accentFill,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.accentFill,
      onPrimary: Colors.white,
      secondary: AppColors.route,
      onSecondary: AppColors.background,
      surface: AppColors.card,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSoft,
      surfaceContainerHighest: AppColors.cardAlt,
      outline: AppColors.line,
      outlineVariant: AppColors.lineSoft,
      error: AppColors.danger,
    );

    final textTheme = base.textTheme.apply(fontFamily: AppFonts.family, bodyColor: AppColors.text, displayColor: AppColors.text);
    // An admin's night palette (0076): bars tinted with the accent, a soft
    // glow under cards / buttons. Both 0 for the classic night and day.
    final bars = AppColors.gradient > 0 ? Color.lerp(AppColors.hero, AppColors.accentFill, AppColors.gradient * 0.22)! : AppColors.hero;
    final glow = AppColors.glow;

    final neu = AppColors.neumorph;
    final themed = base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      // One short, single page transition (fade + small rise) on every
      // platform. The default iOS transition also slides the previous page
      // and, in Safari, adds the browser's own animation — together they
      // looked like the page changed twice.
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.iOS: _SoftPageTransitionsBuilder(),
        TargetPlatform.android: _SoftPageTransitionsBuilder(),
        TargetPlatform.macOS: _SoftPageTransitionsBuilder(),
        TargetPlatform.windows: _SoftPageTransitionsBuilder(),
        TargetPlatform.linux: _SoftPageTransitionsBuilder(),
        TargetPlatform.fuchsia: _SoftPageTransitionsBuilder(),
      }),
      cardTheme: CardThemeData(
        elevation: glow > 0 ? glow * 8 : 0,
        shadowColor: glow > 0 ? AppColors.accentFill.withValues(alpha: 0.6) : null,
        color: AppColors.card,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.line),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bars,
        foregroundColor: AppColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: AppFonts.display(size: 22, color: AppColors.text),
        shape: Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bars,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.accent.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? AppColors.accent : AppColors.textSoft,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 10.5,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.w500 : FontWeight.w400,
              color: states.contains(WidgetState.selected) ? AppColors.accent : AppColors.textSoft,
            )),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.hero,
        labelStyle: TextStyle(color: AppColors.textSoft),
        hintStyle: TextStyle(color: AppColors.textSoft),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.accent, width: 1.5)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accentFill,
          foregroundColor: Colors.white,
          elevation: glow > 0 ? glow * 8 : null,
          shadowColor: glow > 0 ? AppColors.accentFill.withValues(alpha: 0.7) : null,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          side: BorderSide(color: AppColors.line),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accentFill,
        foregroundColor: Colors.white,
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.cardAlt,
        side: BorderSide(color: AppColors.line),
        // Chips do not take the text theme's font list → flags fallback here too.
        labelStyle: TextStyle(color: AppColors.text, fontWeight: FontWeight.w400, fontFamilyFallback: AppFonts.fallback),
      ),
      dividerTheme: DividerThemeData(color: AppColors.line),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: AppColors.card, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(backgroundColor: AppColors.card, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(backgroundColor: AppColors.cardAlt, contentTextStyle: TextStyle(color: AppColors.text)),
    );
    return neu ? _neumorph(themed) : themed;
  }

  /// The "Neumorf" look (0137) over the same theme: raised cards without
  /// a hard border, pressed-in fields, round soft buttons with the orange
  /// accent. Only the look changes — every widget, route and action stays.
  static ThemeData _neumorph(ThemeData t) {
    final radius = BorderRadius.circular(20);
    final noLine = OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none);
    return t.copyWith(
      cardTheme: CardThemeData(
        elevation: 5,
        shadowColor: AppColors.neuShade,
        surfaceTintColor: Colors.transparent,
        color: AppColors.card,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: AppColors.neuLight.withValues(alpha: 0.35), width: 0.6)),
      ),
      appBarTheme: t.appBarTheme.copyWith(backgroundColor: AppColors.background, shape: const Border()),
      inputDecorationTheme: t.inputDecorationTheme.copyWith(
        fillColor: AppColors.cardAlt,
        border: noLine,
        enabledBorder: noLine,
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.accent, width: 1.2)),
      ),
      // The same buttons (text, size), only rounder with a soft shadow.
      filledButtonTheme: FilledButtonThemeData(
        style: t.filledButtonTheme.style?.copyWith(
          elevation: const WidgetStatePropertyAll(6),
          shadowColor: WidgetStatePropertyAll(AppColors.accent.withValues(alpha: 0.55)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: t.outlinedButtonTheme.style?.copyWith(
          backgroundColor: WidgetStatePropertyAll(AppColors.card),
          elevation: const WidgetStatePropertyAll(4),
          shadowColor: WidgetStatePropertyAll(AppColors.neuShade),
          side: WidgetStatePropertyAll(BorderSide(color: AppColors.neuLight.withValues(alpha: 0.4), width: 0.6)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accentFill,
        foregroundColor: Colors.white,
        elevation: 8,
        // A stadium, not a circle (owner, 27.11.2026: "Yeni şirkət" was cut):
        // a plain FAB is still round, an extended one keeps its label inside.
        shape: const StadiumBorder(),
      ),
      chipTheme: t.chipTheme.copyWith(
        backgroundColor: AppColors.card,
        side: BorderSide.none,
        elevation: 3,
        shadowColor: AppColors.neuShade,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: AppColors.lineSoft),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }

  /// Night theme (also what [current] gives in night mode).
  static ThemeData get dark => current;
}

/// New page fades in and rises 2 %; the page underneath does not move.
class _SoftPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Back / forward done by the browser itself (Safari swipe, back
    // button): Safari has already animated it — animating again here was
    // the "double transition". The leaving page disappears at once and the
    // arriving one is shown as is. Taps inside the app keep the animation.
    if (recentBrowserNavigation()) {
      return animation.status == AnimationStatus.reverse ? const SizedBox.shrink() : child;
    }
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}
