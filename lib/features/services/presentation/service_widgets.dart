import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../repositories/profile_repository.dart';
import '../../../core/widgets/phone_hidden_note.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/service_models.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../chat/data/group_repository.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import '../../chat/presentation/widgets/call_options.dart';
import '../../chat/presentation/widgets/location_message.dart';
import 'service_search_logic.dart' show hasRealCoords;
import 'services_providers.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/router/guest_access.dart';

/// Round map pin: colour + icon by type (mobile mechanic / service centre /
/// tow truck). Inactive providers are drawn faded.
class ServicePin extends StatelessWidget {
  final ServiceMarkerType type;
  final bool active;
  final bool selected;
  /// PRO service: gold ring around the pin.
  final bool pro;
  const ServicePin({super.key, required this.type, this.active = true, this.selected = false, this.pro = false});

  @override
  Widget build(BuildContext context) {
    final c = serviceMarkerColor(type);
    final size = selected ? 40.0 : 32.0;
    return Center(
      child: Opacity(
        opacity: active ? 1 : 0.55,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: pro ? kProGold : Colors.white, width: pro ? (selected ? 4 : 3) : (selected ? 3 : 2)),
            boxShadow: pro
                ? const [BoxShadow(color: Color(0x99FFC83D), blurRadius: 10, spreadRadius: 1)]
                : const [BoxShadow(color: Colors.black54, blurRadius: 5)],
          ),
          child: Icon(serviceMarkerIcon(type), size: selected ? 22 : 18, color: type == ServiceMarkerType.tow ? Colors.black : Colors.white),
        ),
      ),
    );
  }
}

/// Gold colour of PRO services.
const kProGold = Color(0xFFFFC83D);

/// Gold "PRO" badge for services the admin marked as PRO (0028).
class ServiceProBadge extends StatelessWidget {
  final bool compact;
  const ServiceProBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 8, vertical: compact ? 1 : 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), kProGold, Color(0xFFE59A1A)]),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [BoxShadow(color: Color(0x66FFC83D), blurRadius: 6)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium, size: compact ? 11 : 14, color: const Color(0xFF3A2500)),
          SizedBox(width: compact ? 2 : 3),
          Text('PRO',
              style: TextStyle(
                fontSize: compact ? 9.5 : 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: const Color(0xFF3A2500),
              )),
        ],
      ),
    );
  }
}

/// Verified tick, or an "unverified" chip for profiles whose owner has
/// not been confirmed yet.
class ServiceTrustBadge extends StatelessWidget {
  final ServiceProvider p;
  final AppStrings s;
  final bool compact;
  const ServiceTrustBadge({super.key, required this.p, required this.s, this.compact = false});

  @override
  Widget build(BuildContext context) {
    if (p.isVerified) {
      return Icon(Icons.verified, size: compact ? 15 : 18, color: AppColors.blue);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.cardAlt,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(s.t('svc_unverified'), style: TextStyle(fontSize: compact ? 9.5 : 11, color: AppColors.textSoft)),
    );
  }
}

class RatingStars extends StatelessWidget {
  final double value;
  final double size;
  const RatingStars({super.key, required this.value, this.size = 14});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i ? Icons.star_rounded : (value >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: const Color(0xFFFACC15),
          ),
      ],
    );
  }
}

/// Call / Message / Route buttons for a provider.
class ServiceContactBar extends ConsumerStatefulWidget {
  final ServiceProvider p;
  final AppStrings s;
  final bool dense;
  const ServiceContactBar({super.key, required this.p, required this.s, this.dense = false});

  @override
  ConsumerState<ServiceContactBar> createState() => _ServiceContactBarState();
}

class _ServiceContactBarState extends ConsumerState<ServiceContactBar> {
  bool _opening = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final s = widget.s;
    final me = ref.watch(currentUserIdProvider);
    final phone = (p.phone ?? '').trim();
    final canMessage = p.ownerId != null && p.ownerId != me;
    final pad = widget.dense ? const EdgeInsets.symmetric(horizontal: 6, vertical: 8) : const EdgeInsets.symmetric(horizontal: 10, vertical: 12);
    final style = TextStyle(fontSize: widget.dense ? 12 : 13.5, fontWeight: FontWeight.w400);

    Widget btn({required IconData icon, required String label, VoidCallback? onTap, bool primary = false}) {
      final child = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: widget.dense ? 16 : 18),
          const SizedBox(width: 5),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
        ],
      );
      return Expanded(
        child: primary
            ? FilledButton(onPressed: onTap, style: FilledButton.styleFrom(padding: pad, minimumSize: Size.zero), child: child)
            : OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(padding: pad, minimumSize: Size.zero), child: child),
      );
    }

    // The owner hid his phone (0122): no call button; the page says why.
    final owner = p.ownerId;
    final hidden = !isSignedOut() &&
        phone.isEmpty &&
        owner != null &&
        (ref.watch(phoneHiddenProvider(owner)).valueOrNull ?? false);
    final row = Row(
      children: [
        if (!hidden) ...[
          btn(
            icon: Icons.call,
            label: s.t('svc_call'),
            primary: true,
            // A visitor sees no number: the button opens sign-in (0107).
            onTap: phone.isEmpty && !isSignedOut() ? null : () => askSignIn(context) ? null : showCallOptions(context, s, phone),
          ),
          const SizedBox(width: 6),
        ],
        btn(
          icon: Icons.chat_bubble_outline,
          label: s.t('svc_message'),
          // Always active: a short choice — in-app chat or WhatsApp.
          onTap: _opening ? null : () => serviceMessageOptions(context, ref, p, s, canChat: canMessage, onOpening: (v) {
            if (mounted) setState(() => _opening = v);
          }),
        ),
        const SizedBox(width: 6),
        // No map position → no route to a fake point.
        btn(icon: Icons.directions, label: s.t('svc_route'), onTap: hasRealCoords(widget.p.lat, widget.p.lng) ? () => openServiceRoute(context, p, s) : null),
      ],
    );
    if (!hidden || widget.dense) return row;
    return Column(mainAxisSize: MainAxisSize.min, children: [row, PhoneHiddenNote(strings: s)]);
  }
}

/// Small coloured legend row: what each marker means.
class ServiceLegend extends StatelessWidget {
  final AppStrings s;
  const ServiceLegend({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final t in ServiceMarkerType.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(color: serviceMarkerColor(t), shape: BoxShape.circle),
                child: Icon(serviceMarkerIcon(t), size: 10, color: t == ServiceMarkerType.tow ? Colors.black : Colors.white),
              ),
              const SizedBox(width: 4),
              Text(s.t(serviceMarkerLabelKey(t)), style: TextStyle(fontSize: 11, color: AppColors.textSoft)),
            ],
          ),
      ],
    );
  }
}

/// Under a selected service on the map (owner, 01.11.2026 — like a park):
/// "Şərhlər (n) ›" opens its page, "Şərh yaz" opens the stars + comment
/// form there. The owner of the service does not review it (server rule).
class ServiceReviewRow extends ConsumerWidget {
  final ServiceProvider p;
  final AppStrings s;
  const ServiceReviewRow({super.key, required this.p, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final own = p.ownerId != null && p.ownerId == me;
    return Row(children: [
      Expanded(
        child: InkWell(
          key: ValueKey('svc-reviews-${p.id}'),
          onTap: () => context.pushOnce('/service/${p.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              if (p.ratingCount > 0) ...[
                Icon(Icons.star_rounded, size: 18, color: AppColors.promoPremium),
                const SizedBox(width: 2),
                Text(p.ratingAvg.toStringAsFixed(1), style: TextStyle(fontSize: 13.5, color: AppColors.text)),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(s.t('tp_reviews_short', {'n': '${p.ratingCount}'}),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: AppColors.text)),
              ),
              Icon(Icons.chevron_right, size: 18, color: AppColors.textSoft),
            ]),
          ),
        ),
      ),
      if (!own && me != null)
        OutlinedButton.icon(
          key: ValueKey('svc-write-${p.id}'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.accent,
            side: BorderSide(color: AppColors.accent),
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => context.pushOnce('/service/${p.id}?write=1'),
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: Text(s.t('tp_write'), style: const TextStyle(fontSize: 13)),
        ),
    ]);
  }
}

/// The page's chat; [onOpening] = it is being opened.
Future<void> _openServiceChat(BuildContext context, WidgetRef ref, ServiceProvider p, AppStrings s, ValueChanged<bool> onOpening) async {
  if (askSignIn(context)) return; // a visitor signs in first (0107)
  final owner = p.ownerId;
  if (owner == null) return;
  onOpening(true);
  try {
    // The chat remembers this page (0100): both sides see which service /
    // shop it is about.
    final conv = await ref.read(groupRepositoryProvider).openServicePage(p.id, owner);
    ref.invalidate(conversationByIdProvider(conv.id));
    if (context.mounted) context.pushOnce('/chat/${conv.id}');
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('chat_open_failed'))));
    }
  } finally {
    onOpening(false);
  }
}

/// WhatsApp number of the service (its WhatsApp field, else its phone),
/// digits only for wa.me; null if it has neither.
String? _waDigits(ServiceProvider p) {
  final raw = (p.whatsapp ?? '').trim().isNotEmpty ? p.whatsapp! : (p.phone ?? '');
  final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  return d.length >= 7 ? d : null;
}

/// "Mesaj yaz": two choices — FreightLink chat and WhatsApp.
Future<void> serviceMessageOptions(BuildContext context, WidgetRef ref, ServiceProvider p, AppStrings s,
    {required bool canChat, required ValueChanged<bool> onOpening}) async {
  if (askSignIn(context)) return; // a visitor signs in first (0107)
  final wa = _waDigits(p);
  final me = ref.read(currentUserIdProvider);
  final isMine = p.ownerId != null && p.ownerId == me;
  await showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(s.t('svc_msg_title'), style: Theme.of(ctx).textTheme.titleMedium),
          ),
          ListTile(
            leading: Icon(Icons.chat_bubble_outline, color: AppColors.accent),
            title: Text(s.t('svc_msg_in_app')),
            subtitle: canChat
                ? null
                : Text(s.t(isMine ? 'svc_msg_own' : 'svc_msg_no_owner'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
            enabled: canChat,
            onTap: canChat
                ? () {
                    Navigator.of(ctx).pop();
                    _openServiceChat(context, ref, p, s, onOpening);
                  }
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.forum_outlined, color: Color(0xFF25D366)),
            title: Text(s.t('svc_msg_whatsapp')),
            subtitle: wa == null
                ? Text(s.t('svc_msg_no_whatsapp'), style: TextStyle(fontSize: 12, color: AppColors.textSoft))
                : null,
            enabled: wa != null,
            onTap: wa == null
                ? null
                : () {
                    Navigator.of(ctx).pop();
                    launchUrl(Uri.parse('https://wa.me/$wa'), mode: LaunchMode.externalApplication);
                  },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

void openServiceRoute(BuildContext context, ServiceProvider p, AppStrings s) {
  showNavigationPicker(
    context,
    s,
    ChatLocation(url: 'https://maps.google.com/?q=${p.lat},${p.lng}', lat: p.lat, lng: p.lng),
  );
}
