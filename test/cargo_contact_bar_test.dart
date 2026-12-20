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

  test('the panel: phone only; others get Zəng et · Mesaj yaz · Təklif et, the owner his buttons', () {
    expect(page, contains('AsyncData(value: final cargo) when !isDesktopLayout(context) =>'));
    expect(page, contains("ref.watch(currentUserProvider)?.id == cargo.ownerId"));
    expect(page, contains("CargoBottomPanel(key: const ValueKey('cargo-owner-bar'), child: _OwnerActions(cargo: cargo, strings: strings))"));
    expect(page, contains(': CargoContactBar(cargo: cargo, strings: strings),'));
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

  test('Təklif et: a window with the load offer rules, withdraw and history', () {
    expect(page, contains("ValueKey('cargo-offer-dialog')"));
    expect(page, contains('await repo.updatePendingOffer(offerId: pending.id'));
    expect(page, contains('await repo.submit(OfferModel('));
    expect(page, contains("s.t('act_offer_need_carrier')"));
    expect(page, contains("ValueKey('cargo-offer-withdraw')"));
    expect(page, contains('await ref.read(offerRepositoryProvider).withdraw(offerId);'));
    expect(page, contains('for (final o in widget.history)'));
  });

  test('no duplicates under the panel; the computer keeps its page', () {
    expect(page, contains('final withBar = !isDesktopLayout(context);'));
    expect(page, contains('if (!withBar) ...[\n          _OwnerContactSection(cargo: cargo, strings: strings),'));
    expect(page, contains('if (!withBar) ...[\n            gap(),\n            _CarrierOfferSection(cargo: cargo, strings: strings),'));
    expect(page, contains('if (!withBar) ...[\n          _OwnerActions(cargo: cargo, strings: strings),'));
    // Owner's received offers and the complaint link stay on the page.
    expect(page, contains('if (isOwner) _OffersReceivedSection(cargo: cargo, strings: strings),'));
    expect(page, contains('_ReportCargoButton(cargo: cargo, strings: strings)'));
  });
}
