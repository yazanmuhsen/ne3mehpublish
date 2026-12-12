import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/messages.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../donations/donations_screens.dart';
import '../offers/offers_screens.dart';
import '../volunteering/volunteering_screens.dart';
import '../requests/requests_screens.dart';
import 'notifications_api.dart';

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------

class NotificationsScreen extends StatefulWidget {
  final bool back;
  final Role role;
  const NotificationsScreen({super.key, this.back = true, required this.role});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with LiveLoad {
  bool _allRead = false;
  final Set<int> _read = {}; // opened ones count as read (FR-NA-05)
  List<Map<String, dynamic>> _live = const [];

  @override
  Future<void> fetch() async {
    _live = ((await NotificationsApi.list())['items'] as List).cast<Map<String, dynamic>>();
  }

  static IconData _icon(String code) {
    if (code.startsWith('MATCH') || code.startsWith('PROPOSAL')) return Icons.handshake_outlined;
    if (code.startsWith('ARRANGEMENT') || code.startsWith('COLLECTION')) return Icons.local_shipping_outlined;
    if (code.startsWith('CONFIRM')) return Icons.inventory_2_outlined;
    if (code.startsWith('DRAFTS') || code.startsWith('EXTRACTION')) return Icons.auto_awesome_rounded;
    if (code.startsWith('APPLICATION')) return Icons.groups_outlined;
    if (code == 'OPPORTUNITY_PUBLISHED') return Icons.campaign_outlined;
    if (code == 'OPPORTUNITY_CHANGED') return Icons.edit_calendar_outlined;
    if (code.endsWith('EXPIRED') || code.endsWith('CANCELLED')) return Icons.event_busy_outlined;
    if (code == 'NEW_MESSAGE') return Icons.chat_bubble_outline_rounded;
    if (code.startsWith('REPORT') || code.startsWith('REVIEW')) return Icons.flag_outlined;
    if (code.startsWith('TAG')) return Icons.verified_outlined;
    if (code == 'DONATION_UNDER_REVIEW') return Icons.error_outline_rounded;
    return Icons.check_circle_outline_rounded;
  }

  /// The second line: the user text and values that came with the event.
  String _detail(BuildContext c, Map p) {
    final parts = <String>[
      if (p['sender_name'] != null) '${p['sender_name']}',
      if (p['item_name'] != null) '${p['item_name']}',
      if (p['title'] != null) '${p['title']}',
      if (p['count'] != null) '${p['count']}',
      if (p['date'] != null) '${dayText(c, p['date'])} ${clockText(c, p['start_time'])}'.trim(),
      if (p['hours'] != null) tr(c, 'in ${p['hours']} h', 'خلال ${p['hours']} س'),
      if (p['reason'] != null) tr(c, 'Reason: ${p['reason']}', 'السبب: ${p['reason']}'),
    ];
    return parts.join(' · ');
  }

  String _ago(BuildContext c, Object? at) {
    final d = parseDate(at);
    if (d == null) return '';
    final m = DateTime.now().toUtc().difference(d.toUtc()).inMinutes;
    if (m < 1) return tr(c, 'Now', 'الآن');
    if (m < 60) return tr(c, '$m min', '$m د');
    if (m < 60 * 24) return tr(c, '${m ~/ 60} h', '${m ~/ 60} س');
    if (m < 60 * 48) return tr(c, 'Yesterday', 'أمس');
    return tr(c, '${m ~/ (60 * 24)} days', '${m ~/ (60 * 24)} أيام');
  }

  /// The screen a notification opens, from its target (live).
  void _open(Map<String, dynamic> n) {
    final id = n['target_id'] as String?;
    final role = widget.role;
    switch (n['target_type']) {
      case 'MATCH':
        if (id != null) openMatch(context, id, donor: role == Role.donor);
      case 'MATCHES':
        go(context, DonationsScreen(donor: role == Role.donor, back: true, start: 1));
      case 'OFFER':
        if (id != null) go(context, OfferDetailScreen(id: id));
      case 'REQUEST':
        if (id != null) go(context, RequestDetailScreen(id: id));
      case 'EXTRACTION':
        go(context, const DonationsScreen(donor: true, back: true));
      case 'OPPORTUNITY':
        if (id == null) return;
        go(context, role == Role.provider ? ApplyScreen(id: id) : OpportunityScreen(id: id));
      case 'APPLICATION':
        go(context, role == Role.provider ? const OpportunitiesScreen(back: true, mine: true) : const VolunteeringScreen());
    }
  }

  List<(IconData, String, String, String, bool, Widget)> _liveItems(BuildContext c) => [
        for (final n in _live)
          (
            _icon('${n['event_code']}'),
            () {
              final t = eventTexts['${n['event_code']}'];
              return t == null ? tr(c, 'You have a new notification', 'لديك إشعار جديد') : tr(c, t.$1, t.$2);
            }(),
            _detail(c, (n['params'] as Map?) ?? const {}),
            _ago(c, n['created_at']),
            n['read'] != true,
            const SizedBox.shrink(),
          ),
      ];

  /// Sample alerts per account type (event catalogue, §2.8).
  /// (icon, title, detail, time, unread, screen it opens)
  List<(IconData, String, String, String, bool, Widget)> _items(BuildContext context) => switch (widget.role) {
        Role.charity => [
            (Icons.handshake_outlined, tr(context, '3 new matches', '3 مطابقات جديدة'), tr(context, 'For your request: Hot meals', 'لطلبك: وجبات ساخنة'),
                tr(context, '10 min', '10 د'), true, const DonationsScreen(donor: false, back: true, start: 1)),
            (Icons.local_shipping_outlined, tr(context, 'Pickup proposed', 'اقتراح موعد استلام'),
                'Green Basket Market · Fresh bread', tr(context, '1 h', '1 س'), true,
                const DonationScreen(donor: false, item: 'Fresh bread', other: 'Green Basket Market', offered: 25, unit: 1, arr: 3)),
            (Icons.inventory_2_outlined, tr(context, 'Handed over · confirm you received it', 'تم التسليم · أكّد الاستلام'), 'Al-Reef Bakery · Yogurt cups',
                tr(context, '2 h', '2 س'), true, const DonationScreen(donor: false, item: 'Yogurt cups', offered: 40, unit: 1, arr: 2, hand: 4)),
            (Icons.groups_outlined, tr(context, '2 groups applied', 'تقدّمت مجموعتان'), tr(context, 'Food box packing', 'تعبئة صناديق الطعام'),
                tr(context, '3 h', '3 س'), false, const OpportunityScreen()),
            (Icons.check_circle_outline_rounded, tr(context, 'Donation completed', 'اكتمل التبرع'), 'Green Basket Market · Rice bags',
                tr(context, 'Yesterday', 'أمس'), false,
                const DonationScreen(donor: false, item: 'Rice bags', other: 'Green Basket Market', offered: 20, unit: 0, arr: 2, hand: 2)),
          ],
        Role.donor => [
            (Icons.handshake_outlined, tr(context, '2 new matches', 'مطابقتان جديدتان'), "Za'atar manakeesh · Hummus trays",
                tr(context, '10 min', '10 د'), true, const DonationsScreen(donor: true, back: true, start: 1)),
            (Icons.auto_awesome_rounded, tr(context, '2 drafts ready', 'مسودتان جاهزتان'),
                tr(context, 'Made by AI from your description', 'أعدّها الذكاء الاصطناعي من وصفك'), tr(context, '40 min', '40 د'), true,
                const DraftScreen()),
            (Icons.local_shipping_outlined, tr(context, 'Pickup time proposed', 'اقتراح موعد استلام'), 'Al-Amal Society · Fresh bread',
                tr(context, '2 h', '2 س'), true,
                const DonationScreen(donor: true, item: 'Fresh bread', other: 'Al-Amal Society', offered: 25, unit: 1, arr: 3)),
            (Icons.event_busy_outlined, tr(context, 'Offer expired', 'انتهى العرض'), 'Cake slices',
                tr(context, 'Yesterday', 'أمس'), false, const OfferDetailScreen(item: 'Cake slices', status: 5)),
          ],
        Role.provider => [
            (Icons.campaign_outlined, tr(context, 'New opportunity', 'فرصة جديدة'), '${Demo.charity} · ${tr(context, 'Food box packing', 'تعبئة صناديق الطعام')}',
                tr(context, '20 min', '20 د'), true, const ApplyScreen()),
            (Icons.check_circle_outline_rounded, tr(context, 'Application accepted', 'تم قبول طلبك'),
                '${Demo.charity} · ${tr(context, 'Kitchen help', 'مساعدة في المطبخ')}', tr(context, '2 h', '2 س'), true,
                const ApplyScreen(state: 2, title: 'Kitchen help')),
            (Icons.edit_calendar_outlined, tr(context, 'Opportunity changed', 'تغيّرت الفرصة'),
                tr(context, 'Food box packing · start 9:00 → 10:00 AM', 'تعبئة صناديق الطعام · البداية 9:00 ← 10:00 ص'),
                tr(context, 'Yesterday', 'أمس'), false, const ApplyScreen(state: 1)),
            (Icons.event_busy_outlined, tr(context, 'Opportunity cancelled', 'أُلغيت الفرصة'),
                tr(context, 'Park clean-up · bad weather', 'تنظيف الحديقة · سوء الطقس'), tr(context, '2 days', 'يومان'), false,
                const ApplyScreen(state: 4, title: 'Park clean-up', org: 'Dar Al-Hanan')),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final live = Backend.live;
    final wait = busy(context);
    final items = live ? _liveItems(context) : _items(context);
    bool isNew(int i) => items[i].$5 && !_allRead && !_read.contains(i);
    final unread = [for (var i = 0; i < items.length; i++) if (isNew(i)) i].length;
    return AppPage(
      back: widget.back,
      center: true,
      title: tr(context, 'Notifications', 'الإشعارات'),
      trailing: unread > 0
          ? TextButton(
              onPressed: () async {
                if (!await attempt(context, NotificationsApi.markAllRead)) return;
                if (mounted && !live) setState(() => _allRead = true);
              },
              child: Text(tr(context, 'Read all', 'قراءة الكل'),
                  style: F.body(context, color: C.goldInk, w: FontWeight.w600)),
            )
          : null,
      gap: 10,
      children: wait ?? [
        if (live && items.isEmpty) EmptyBox(tr(context, 'No notifications yet', 'لا إشعارات بعد')),
        Text(unread == 0 ? tr(context, 'All read', 'كلها مقروءة') : tr(context, '$unread unread', '$unread غير مقروءة'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        for (var i = 0; i < items.length; i++)
          Panel(
            color: isNew(i) ? C.white : C.paper,
            border: isNew(i) ? C.gold : C.goldLine,
            onTap: () {
              if (live) {
                final n = _live[i];
                if (n['read'] != true) NotificationsApi.markRead('${n['id']}').catchError((_) {});
                _open(n);
                return;
              }
              NotificationsApi.markRead('notification-$i');
              setState(() => _read.add(i));
              go(context, items[i].$6);
            },
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isNew(i) ? C.goldSoft : C.mist,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(items[i].$1, size: 19, color: isNew(i) ? C.goldInk : C.muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].$2, style: F.body(context, w: FontWeight.w600)),
                      if (items[i].$3.isNotEmpty)
                        Text(items[i].$3, style: F.body(context, size: 12.5, color: C.muted)),
                    ],
                  ),
                ),
                Text(items[i].$4, style: F.body(context, size: 11.5, color: C.muted)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Small helper page for review notifications.
class PublicPreviewNotice extends StatelessWidget {
  const PublicPreviewNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: tr(context, 'New review', 'تقييم جديد'),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Al-Reef Bakery', style: F.body(context, w: FontWeight.w600)),
              const SizedBox(height: 6),
              const Stars(value: 5, size: 20),
              const SizedBox(height: 6),
              Text(tr(context, 'Friendly team, the pickup was on time.', 'فريق لطيف، والاستلام كان في وقته.'), style: F.body(context, color: C.muted)),
            ],
          ),
        ),
      ],
    );
  }
}
