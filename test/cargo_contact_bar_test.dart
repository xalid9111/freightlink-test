// The load page's bottom contact panel (owner's picture, 20.12.2026: "Yük
// kartı açıldıqda aşağı hissədə əlaqə üçün panel … TIR Bazarı elan səhifəsindəki
// kimi"): Zəng et · Mesaj yaz · Təklif et; the load opens full screen (no
// floating bar over it), "Təklif et" opens a small window.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final page = File('lib/features/cargo/presentation/cargo_detail_screen.dart').readAsStringSync();
  final router = File('lib/core/router/app_router.dart').readAsStringSync();

  test('the load opens full screen over the tabs (no floating bar)', () {
    final i = router.indexOf("CargoDetailScreen(cargoId: state.pathParameters['id']!)),\n                ),");
    expect(i, greaterThan(0));
    final route = router.substring(router.lastIndexOf('GoRoute(', i), i);
    expect(route, contains('parentNavigatorKey: _rootNavigatorKey,'));
    expect(route, contains('DeskFrame(section: 0, child:'));
    expect(router.contains('NavRoom(child: CargoDetailScreen('), isFalse);
  });

  test('the bar: phone only, never on one\'s own load; three buttons', () {
    expect(page, contains("when !isDesktopLayout(context) && ref.watch(currentUserProvider)?.id != cargo.ownerId =>"));
    expect(page, contains('CargoContactBar(cargo: cargo, strings: strings)'));
    for (final k in ['cargo-bar-call', 'cargo-bar-message', 'cargo-bar-offer']) {
      expect(page, contains("ValueKey('$k')"));
    }
    expect(page, contains("label: Text(s.t('svc_call'))"));
    expect(page, contains("label: Text(s.t('svc_message'))"));
    expect(page, contains("label: Text(s.t('mk_offer'))"));
  });

  test('visitors sign in; a hidden number shows the note, no call button', () {
    expect(page, contains('? () => askSignIn(context)'));
    expect(page, contains("final hidden = contact != null && phone == null && contact['phone_hidden'] == '1';"));
    expect(page, contains('if (hidden) ...[const SizedBox(height: 8), PhoneHiddenNote(strings: s)]'));
  });

  test('Təklif et: a window; a pending offer is updated, not doubled', () {
    expect(page, contains("ValueKey('cargo-offer-dialog')"));
    expect(page, contains('await repo.updatePendingOffer(offerId: pending.id'));
    expect(page, contains('await repo.submit(OfferModel('));
    expect(page, contains("s.t('act_offer_need_carrier')"));
  });

  test('the page keeps its contact card and offer form', () {
    expect(page, contains('_OwnerContactSection(cargo: cargo, strings: strings)'));
    expect(page, contains('_MessageOwnerButton(cargo: cargo, strings: strings)'));
    expect(page, contains('_CarrierOfferSection(cargo: cargo, strings: strings)'));
  });
}
