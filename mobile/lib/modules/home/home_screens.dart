import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/profile_screens.dart';
import '../donations/donations_screens.dart';
import '../impact/impact_screen.dart';
import '../notifications/notifications_screen.dart';
import '../offers/offers_screens.dart';
import '../requests/requests_screens.dart';

Widget _bell(BuildContext c, Role role) => RoundIcon(
      icon: Icons.notifications_none_rounded,
      label: tr(c, 'Notifications', 'الإشعارات'),
      dot: true,
      onTap: () => go(c, NotificationsScreen(role: role)),
    );

/// Greeting from the phone's own clock.
String greeting(BuildContext c) {
  final h = DateTime.now().hour;
  if (h >= 5 && h < 12) return tr(c, 'Good morning', 'صباح الخير');
  if (h >= 12 && h < 18) return tr(c, 'Good afternoon', 'نهارك سعيد');
  return tr(c, 'Good evening', 'مساء الخير');
}

/// The one main action: a slim solid gold bar.
class _GoldBar extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback onTap;
  const _GoldBar(this.text, this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.gold,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(children: [
            Icon(icon, color: C.white, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: F.display(context, size: 22, color: C.white))),
            const Icon(Icons.chevron_right_rounded, color: C.white),
          ]),
        ),
      ),
    );
  }
}

/// Everything that needs you now, in one framed card.
class _NeedsYou extends StatelessWidget {
  /// (leading: a number or an icon, title, detail, detail is urgent, tap)
  final List<(String?, IconData?, String, String, bool, VoidCallback)> rows;
  const _NeedsYou(this.rows);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Label(tr(context, 'Needs you · ${rows.length}', 'بانتظارك · ${rows.length}')),
        const SizedBox(height: 8),
        Panel(
          attention: true,
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12, color: C.line),
              InkWell(
                onTap: rows[i].$6,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(children: [
                    SizedBox(
                      width: 26,
                      child: Center(
                        child: rows[i].$1 != null
                            ? Text(rows[i].$1!, style: F.number(context, size: 24, color: C.gold))
                            : Icon(rows[i].$2, size: 20, color: rows[i].$5 ? C.alert : C.goldInk),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(rows[i].$3, style: F.body(context, size: 14, w: FontWeight.w600)),
                        Text(rows[i].$4, style: F.body(context, size: 12, color: rows[i].$5 ? C.alert : C.muted)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: C.line2),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

/// Sample top-10 Donators (FR-ORA-02 / FR-ORA-08).
/// (name, initials, rating, completed donations this month)
const _top10 = [
  ('Sahtain Restaurant', 'SR', '4.6', 31),
  ('Green Basket Market', 'GB', '4.7', 22),
  ('Olive Tree Café', 'OT', '4.5', 18),
  ('Al-Reef Bakery', 'AR', '4.9', 15),
  ('Zaytoun Kitchen', 'ZK', '4.4', 12),
  ('Bab Al-Hara Sweets', 'BH', '4.6', 10),
  ('Fresh Fields Grocery', 'FF', '4.3', 9),
  ('Al-Wadi Dairy', 'AW', '4.7', 8),
  ('Nour Pastry', 'NP', '4.5', 6),
  ('Jabal Café', 'JC', '4.2', 5),
];

/// Top donors of the month as cards you swipe sideways, no rank numbers
/// (FR-ORA-02: the top N, in order). "See all" opens the full list.
class _TopDonorsRow extends StatelessWidget {
  /// The signed-in business, marked "You" (business home only).
  final String? me;
  const _TopDonorsRow({this.me});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Label(tr(context, 'Top donors this month', 'أكبر المتبرعين هذا الشهر'))),
          InkWell(
            onTap: () => go(context, TopDonorsScreen(me: me)),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(tr(context, 'See all →', 'عرض الكل ←'),
                  style: F.body(context, size: 12.5, w: FontWeight.w600, color: C.goldInk)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 6,
            separatorBuilder: (_, i) => const SizedBox(width: 10),
            itemBuilder: (c, i) {
              final d = _top10[i];
              final isMe = d.$1 == me;
              return SizedBox(
                width: 124,
                child: Panel(
                  color: isMe ? C.goldSoft : C.white,
                  border: isMe ? C.gold : C.goldLine,
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                  onTap: () => go(c, const PublicProfileScreen(role: Role.donor)),
                  child: Column(children: [
                    LogoRing(size: 52, initials: d.$2),
                    const SizedBox(height: 8),
                    Text(d.$1,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: F.body(c, size: 12.5, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(isMe ? tr(c, 'You · ${d.$4} donations', 'أنت · ${d.$4} تبرعاً') : '★ ${d.$3} · ${tr(c, '${d.$4} donations', '${d.$4} تبرعاً')}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: F.body(c, size: 11, color: isMe ? C.goldInk : C.muted)),
                  ]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Impact as one slim row.
Widget _impactRow(BuildContext context, String text, Widget page) => RowCard(
      leading: const Icon(Icons.insights_rounded, color: C.gold),
      title: tr(context, 'Your impact', 'أثرك'),
      sub: text,
      onTap: () => go(context, page),
    );

/// Placements (FR-ORA-03/06): up to the admin-set maximum, each labelled
/// Featured or Sponsored, shown on every home. A thin strip; swipe when
/// there is more than one. Sample data; the real list is GET /placements/active.
class _Featured extends StatefulWidget {
  final bool donor;
  const _Featured({this.donor = false});

  @override
  State<_Featured> createState() => _FeaturedState();
}

class _FeaturedState extends State<_Featured> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    // (name, initials, detail, sponsored?)
    final spots = widget.donor
        ? [
            ('Al-Reef Bakery', 'AR', tr(context, "You're featured this week ✦", 'أنتم ضمن المختارات هذا الأسبوع ✦'), false),
            ('Green Basket Market', 'GB', '★ 4.7', true),
          ]
        : [
            ('Al-Reef Bakery', 'AR', tr(context, '3 offers now', '3 عروض الآن'), false),
            ('Green Basket Market', 'GB', tr(context, '2 offers now', 'عرضان الآن'), true),
          ];
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: PageView(
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              for (final f in spots)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: Material(
                    color: C.goldSoft,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => go(context, const PublicProfileScreen(role: Role.donor)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(children: [
                          LogoRing(size: 30, initials: f.$2),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(text: f.$1, style: F.body(context, size: 13, w: FontWeight.w600)),
                                TextSpan(text: ' · ${f.$3}', style: F.body(context, size: 12.5, color: C.muted)),
                              ]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Pill(f.$4 ? tr(context, 'Sponsored', 'برعاية') : tr(context, 'Featured', 'مُميَّز'),
                              tone: f.$4 ? Tone.mist : Tone.navy),
                        ]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (spots.length > 1) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < spots.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(color: i == _page ? C.gold : C.line2, borderRadius: BorderRadius.circular(3)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Top 10 Donators for a month, quarter, year or custom period (FR-ORA-02).
class TopDonorsScreen extends StatefulWidget {
  final String? me;
  const TopDonorsScreen({super.key, this.me});

  @override
  State<TopDonorsScreen> createState() => _TopDonorsScreenState();
}

class _TopDonorsScreenState extends State<TopDonorsScreen> {
  int _period = 0; // 0 month, 1 quarter, 2 year, 3 custom

  @override
  Widget build(BuildContext context) {
    // TODO(backend): GET /recognition/top-contributors?period=…&from=…&to=…
    return AppPage(
      center: true,
      title: tr(context, 'Top donors', 'أكبر المتبرعين'),
      children: [
        Seg(
          items: [
            tr(context, 'Month', 'شهر'),
            tr(context, 'Quarter', 'ربع سنة'),
            tr(context, 'Year', 'سنة'),
            tr(context, 'Custom', 'مخصص'),
          ],
          index: _period,
          onChanged: (i) => setState(() => _period = i),
        ),
        if (_period == 3)
          Row(children: [
            Expanded(child: DateField(pastOk: true, label: tr(context, 'From', 'من'), need: Need.required)),
            const SizedBox(width: 10),
            Expanded(child: DateField(pastOk: true, label: tr(context, 'To', 'إلى'), need: Need.required)),
          ]),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            for (var i = 0; i < _top10.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _top10[i].$1 == widget.me ? C.goldSoft : null,
                  border: i < _top10.length - 1 ? const Border(bottom: BorderSide(color: C.line)) : null,
                ),
                child: Row(children: [
                  LogoRing(size: 34, initials: _top10[i].$2),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_top10[i].$1, style: F.body(context, w: FontWeight.w600)),
                      Text('★ ${_top10[i].$3} · ${tr(context, '${_top10[i].$4} donations', '${_top10[i].$4} تبرعاً')}',
                          style: F.body(context, size: 11.5, color: C.muted)),
                    ]),
                  ),
                  if (_top10[i].$1 == widget.me) Pill(tr(context, 'You', 'أنت'), tone: Tone.navy),
                ]),
              ),
          ]),
        ),
        Text(
            tr(context, 'Listed by completed donations, amount, how regularly they give, and rating.',
                'مرتبة حسب التبرعات المكتملة والكمية والانتظام والتقييم.'),
            textAlign: TextAlign.center,
            style: F.body(context, size: 12, color: C.muted)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Charity home
// ---------------------------------------------------------------------------

class CharityHome extends StatelessWidget {
  const CharityHome({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      back: false,
      kicker: greeting(context),
      title: 'Tkiyet Um Ali',
      trailing: _bell(context, Role.charity),
      children: [
        _GoldBar(tr(context, 'New request', 'طلب جديد'), Icons.add_rounded, () => go(context, const NewRequestScreen())),
        _NeedsYou([
          ('2', null, tr(context, 'Matches to reply to', 'مطابقات بانتظار ردك'), tr(context, 'Soonest: 5 h left', 'الأقرب: بقي 5 ساعات'), true, () {
            DonationsScreen.jump.value = 1; // step 2 "Matched"
            ShellScope.tab(context, 1);
          }),
          (null, Icons.inventory_2_outlined, tr(context, 'Confirm Yogurt cups arrived', 'أكّد وصول علب اللبن'), 'Al-Reef Bakery', true,
              () => go(context, const DonationScreen(donor: false, item: 'Yogurt cups', offered: 40, unit: 1, arr: 2, hand: 4))),
          (null, Icons.schedule_rounded, tr(context, 'Answer a pickup time', 'رُدّ على موعد استلام'), 'Green Basket Market', false,
              () => go(context,
                  const DonationScreen(donor: false, item: 'Fresh bread', other: 'Green Basket Market', offered: 25, unit: 1, arr: 3))),
        ]),
        const _TopDonorsRow(),
        _impactRow(context, tr(context, '148 meals this month', '148 وجبة هذا الشهر'), const ImpactScreen()),
        const _Featured(),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Business home
// ---------------------------------------------------------------------------

class DonorHome extends StatelessWidget {
  const DonorHome({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      back: false,
      kicker: greeting(context),
      title: 'Al-Reef Bakery',
      trailing: _bell(context, Role.donor),
      children: [
        _GoldBar(tr(context, 'Donate surplus', 'تبرّع بالفائض'), Icons.auto_awesome_rounded, () => go(context, const DescribeScreen())),
        _NeedsYou([
          ('2', null, tr(context, 'Matches to reply to', 'مطابقات بانتظار ردك'), tr(context, 'Soonest: 5 h left', 'الأقرب: بقي 5 ساعات'), true, () {
            DonationsScreen.jump.value = 1; // step 2 "Matched"
            ShellScope.tab(context, 1);
          }),
          (null, Icons.schedule_rounded, tr(context, 'Answer a pickup time', 'رُدّ على موعد استلام'), 'Al-Amal Society · Fresh bread', true,
              () => go(context,
                  const DonationScreen(donor: true, item: 'Fresh bread', other: 'Al-Amal Society', offered: 25, unit: 1, arr: 3))),
          (null, Icons.edit_note_rounded, tr(context, '2 drafts to confirm', 'مسودتان للتأكيد'),
              tr(context, 'Made by AI from your description', 'أعدّها الذكاء الاصطناعي من وصفك'), false, () {
            DonationsScreen.jump.value = 0; // drafts sit under step 1 "Posted"
            ShellScope.tab(context, 1);
          }),
        ]),
        const _TopDonorsRow(me: 'Al-Reef Bakery'),
        _impactRow(context, tr(context, '74 kg donated this month', '74 كغ تبرعت بها هذا الشهر'), const ImpactScreen(donor: true)),
        const _Featured(donor: true),
      ],
    );
  }
}
