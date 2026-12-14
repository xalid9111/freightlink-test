import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/design_face.dart';
import 'floating_nav.dart' show FloatingNavItem;

/// The phone's left orange rail (owner's design, 14.12.2026 — replaces the
/// floating capsule on the phone; the computer keeps its sidebar): an
/// orange tab hugging the left edge in the middle of the screen, its top
/// and bottom ends curving into the edge; the sections one under another
/// (icon + one-line name); the open one stands in a round button that
/// reaches a little past the rail. Pages of the tabs sit to its right
/// ([SideRail.room]); a sheet / dialog / menu opened in a tab makes it step
/// aside, as the capsule did.
class SideRail {
  SideRail._();

  /// The orange tab's width.
  static const double width = 54;

  /// The open section's round button.
  static const double knob = 58;

  /// Room the pages leave on the left (the rail + the part of the round
  /// button past it + a small gap).
  static const double room = 64;

  /// One section's height.
  static const double slot = 70;

  /// The curved ends above and below the sections.
  static const double end = 46;

  static double height(int items) => items * slot + 2 * end;
}

class SideRailNav extends StatelessWidget {
  final List<FloatingNavItem> items;
  final int current;
  final ValueChanged<int> onTap;

  /// Stepped aside (a sheet / dialog is open): slides left and fades out.
  final bool hidden;
  const SideRailNav({super.key, required this.items, required this.current, required this.onTap, this.hidden = false});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: hidden,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        offset: hidden ? const Offset(-1.2, 0) : Offset.zero,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: hidden ? 0 : 1,
          child: SizedBox(
            key: const ValueKey('side-rail'),
            width: SideRail.room,
            height: SideRail.height(items.length),
            child: CustomPaint(
              painter: _RailPainter(AppColors.designAccent, AppColors.isDay),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: SideRail.end),
                child: Column(children: [
                  for (final it in items)
                    SizedBox(height: SideRail.slot, child: _slot(it, it.branch == current)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slot(FloatingNavItem it, bool selected) {
    final day = AppColors.isDay;
    // On the orange: dark marks at night, white ones by day (the design).
    final onRail = day ? Colors.white : Colors.black;
    final color = selected ? AppColors.designAccent : onRail;
    Widget icon = Icon(selected ? it.selectedIcon : it.icon, color: color, size: selected ? 24 : 27);
    if (it.badge > 0) {
      icon = Badge(label: Text(it.badge > 99 ? '99+' : '${it.badge}'), child: icon);
    }
    final label = SizedBox(
      width: selected ? SideRail.knob - 8 : SideRail.width - 4,
      height: 14,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(it.label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(fontSize: selected ? 9.5 : 11, fontWeight: selected ? FontWeight.w500 : FontWeight.w400, color: color)),
      ),
    );
    final mark = Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 2), label]);
    return Semantics(
      button: true,
      selected: selected,
      label: it.label,
      child: GestureDetector(
        key: ValueKey('nav-${it.branch}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(it.branch),
        child: Align(
          alignment: Alignment.centerLeft,
          child: selected
              ? Padding(
                  padding: const EdgeInsets.only(left: 2),
                  // The design's round button (owner's pictures, 14.12.2026):
                  // a rim and a face with opposite colour runs; by day an
                  // orange ring inside it.
                  child: SizedBox(
                    width: SideRail.knob,
                    height: SideRail.knob,
                    child: DesignFace(
                      on: false,
                      circle: true,
                      rim: 5,
                      child: Container(
                        margin: const EdgeInsets.all(2),
                        decoration: day
                            ? BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.designAccent, width: 2))
                            : null,
                        alignment: Alignment.center,
                        child: mark,
                      ),
                    ),
                  ),
                )
              : SizedBox(width: SideRail.width, child: Center(child: mark)),
        ),
      ),
    );
  }
}

/// The orange tab: straight on the left edge, its top and bottom ends
/// curving smoothly into the edge (the design's wave).
class _RailPainter extends CustomPainter {
  final Color color;
  final bool day;
  const _RailPainter(this.color, this.day);

  @override
  void paint(Canvas canvas, Size size) {
    const w = SideRail.width;
    const e = SideRail.end;
    final h = size.height;
    final p = Path()
      ..moveTo(0, 0)
      ..cubicTo(0, e * 0.45, w, e * 0.35, w, e)
      ..lineTo(w, h - e)
      ..cubicTo(w, h - e * 0.35, 0, h - e * 0.45, 0, h)
      ..close();
    canvas.drawShadow(p, Colors.black, day ? 2 : 4, false);
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.color != color || old.day != day;
}

/// The room a tab page leaves on the left for the rail (owner's pictures,
/// 14.12.2026): the rail stands over the page; a page drawn to the design
/// keeps its header and top controls full width and moves only the part
/// under them (tiles, lists, cards) this far right. 0 on the computer, in
/// tests and on pages the shell already moves as a whole.
class SideRailRoom extends InheritedWidget {
  final double left;
  const SideRailRoom({super.key, required this.left, required super.child});

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SideRailRoom>()?.left ?? 0;

  @override
  bool updateShouldNotify(SideRailRoom old) => old.left != left;
}

/// The phone with the left rail (owner's design, 14.12.2026): pages whose
/// buttons are drawn to the design ask it, whether or not their tab is in
/// [kRailDesignedPaths] (the computer has none, so it stays unchanged).
class RailDesign extends InheritedWidget {
  const RailDesign({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RailDesign>() != null;

  @override
  bool updateShouldNotify(RailDesign old) => false;
}

/// The tabs already drawn to the design as a whole (they read
/// [SideRailRoom] and keep the whole width, the rail over them). 0 = Yüklər,
/// 6 = TIR Bazarı (owner's picture, 14.12.2026).
const Set<int> kRailDesignedTabs = {0, 6};

/// Pages drawn to the design inside a tab that holds other pages too (the
/// Xəritə tab: Parklar, Servislər / Mağazalar — owner's pictures,
/// 14.12.2026; not Maşınlarım or a park's page). Every other page is moved
/// right as a whole until its turn.
const Set<String> kRailDesignedPaths = {'/tirpark', '/services', '/messages', '/profile'};

/// The tabs holding a page of [kRailDesignedPaths]: 5 = Xəritə, 3 = Mesajlar
/// (only its list; a chat keeps its own page — owner's picture, 14.12.2026),
/// 4 = Profil (only the Profil page; its sub-pages keep their look).
const Set<int> kRailPathTabs = {3, 4, 5};

bool railDesigned(int tab, String location) =>
    kRailDesignedTabs.contains(tab) || (kRailPathTabs.contains(tab) && kRailDesignedPaths.contains(location));

/// The phone's Yüklər page at night drawn on the owner's background
/// (14.12.2026): its cards and boxes are dark grey instead of the palette's.
bool yuklerDesignNight(BuildContext context) => SideRailRoom.of(context) > 0 && !AppColors.isDay;
