import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../donations/donations_screens.dart';
import '../offers/offers_screens.dart';
import '../volunteering/volunteering_screens.dart';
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

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _allRead = false;
  final Set<int> _read = {}; // opened ones count as read (FR-NA-05)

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
            (Icons.campaign_outlined, tr(context, 'New opportunity', 'فرصة جديدة'), 'Tkiyet Um Ali · ${tr(context, 'Food box packing', 'تعبئة صناديق الطعام')}',
                tr(context, '20 min', '20 د'), true, const ApplyScreen()),
            (Icons.check_circle_outline_rounded, tr(context, 'Application accepted', 'تم قبول طلبك'),
                'Tkiyet Um Ali · ${tr(context, 'Kitchen help', 'مساعدة في المطبخ')}', tr(context, '2 h', '2 س'), true,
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
    final items = _items(context);
    bool isNew(int i) => items[i].$5 && !_allRead && !_read.contains(i);
    final unread = [for (var i = 0; i < items.length; i++) if (isNew(i)) i].length;
    return AppPage(
      back: widget.back,
      center: true,
      title: tr(context, 'Notifications', 'الإشعارات'),
      trailing: unread > 0
          ? TextButton(
              onPressed: () async {
                await NotificationsApi.markAllRead(); // TODO(backend)
                if (mounted) setState(() => _allRead = true);
              },
              child: Text(tr(context, 'Read all', 'قراءة الكل'),
                  style: F.body(context, color: C.goldInk, w: FontWeight.w600)),
            )
          : null,
      gap: 10,
      children: [
        Text(unread == 0 ? tr(context, 'All read', 'كلها مقروءة') : tr(context, '$unread unread', '$unread غير مقروءة'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        for (var i = 0; i < items.length; i++)
          Panel(
            color: isNew(i) ? C.white : C.paper,
            border: isNew(i) ? C.gold : C.goldLine,
            onTap: () {
              NotificationsApi.markRead('notification-$i'); // TODO(backend)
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
