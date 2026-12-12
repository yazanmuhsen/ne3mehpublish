import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/live_widgets.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/profile_screens.dart';
import '../donations/donations_api.dart';
import '../donations/donations_screens.dart';
import '../impact/impact_api.dart';
import '../matching/matching_api.dart';
import '../notifications/notifications_api.dart';
import '../offers/offers_api.dart';
import '../impact/impact_screen.dart';
import '../notifications/notifications_screen.dart';
import '../offers/offers_screens.dart';
import '../requests/requests_screens.dart';

Widget _bell(BuildContext c, Role role, {bool dot = true}) => RoundIcon(
      icon: Icons.notifications_none_rounded,
      label: tr(c, 'Notifications', 'الإشعارات'),
      dot: dot,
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
/// One line of the top-donors list: (name, initials, rating, donations, id, logo).
typedef _Donor = (String, String, String, int, String?, String?);

List<_Donor> _sampleDonors() => [for (final d in _top10) (d.$1, d.$2, d.$3, d.$4, null, null)];

List<_Donor> _liveDonors(Object? entries) => [
      for (final e in (entries as List? ?? const []))
        (
          '${((e as Map)['organization'] as Map)['name']}',
          initialsOf('${(e['organization'] as Map)['name']}'),
          e['average_rating'] == null ? '–' : '${e['average_rating']}',
          (e['completed_donations'] as num?)?.toInt() ?? 0,
          '${(e['organization'] as Map)['id']}',
          (e['organization'] as Map)['logo_url'] as String?,
        ),
    ];

/// GET /recognition/top-contributors · FR-ORA-02
Future<List<_Donor>> _topDonors(String period, {DateTime? from, DateTime? to}) async {
  final r = await Backend.call('GET', '/recognition/top-contributors', query: {
    'period': period,
    'from': from == null ? null : isoDate(from),
    'to': to == null ? null : isoDate(to),
  });
  return _liveDonors((r as Map)['entries']);
}

class _TopDonorsRow extends StatelessWidget {
  /// The signed-in business, marked "You" (business home only): its name in
  /// the demo, its id when live.
  final String? me;
  /// Live: this month's list from the server.
  final List<_Donor>? live;
  const _TopDonorsRow({this.me, this.live});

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
            itemCount: live == null ? 6 : live!.length.clamp(0, 6),
            separatorBuilder: (_, i) => const SizedBox(width: 10),
            itemBuilder: (c, i) {
              final d = (live ?? _sampleDonors())[i];
              final isMe = me != null && (live == null ? d.$1 == me : d.$5 == me);
              return SizedBox(
                width: 124,
                child: Panel(
                  color: isMe ? C.goldSoft : C.white,
                  border: isMe ? C.gold : C.goldLine,
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                  onTap: () => go(c, PublicProfileScreen(role: Role.donor, id: d.$5)),
                  child: Column(children: [
                    d.$5 == null ? LogoRing(size: 52, initials: d.$2) : OrgLogo(size: 52, name: d.$1, url: d.$6),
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
  /// Live: the placements from GET /placements/active.
  final List<Map>? live;
  const _Featured({this.donor = false, this.live});

  @override
  State<_Featured> createState() => _FeaturedState();
}

class _FeaturedState extends State<_Featured> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    // (name, initials, detail, sponsored?)
    final spots = widget.live != null
        ? [
            for (final p in widget.live!)
              (
                '${(p['organization'] as Map)['name']}',
                initialsOf('${(p['organization'] as Map)['name']}'),
                (p['organization'] as Map)['id'] == Backend.me?['id']
                    ? tr(context, "You're featured ✦", 'أنتم ضمن المختارات ✦')
                    : '${dayText(context, p['start_date'])} – ${dayText(context, p['end_date'])}',
                p['label'] == 'SPONSORED',
                '${(p['organization'] as Map)['id']}',
              ),
          ]
        : widget.donor
        ? [
            ('Al-Reef Bakery', 'AR', tr(context, "You're featured this week ✦", 'أنتم ضمن المختارات هذا الأسبوع ✦'), false, null),
            ('Green Basket Market', 'GB', '★ 4.7', true, null),
          ]
        : [
            ('Al-Reef Bakery', 'AR', tr(context, '3 offers now', '3 عروض الآن'), false, null),
            ('Green Basket Market', 'GB', tr(context, '2 offers now', 'عرضان الآن'), true, null),
          ];
    if (spots.isEmpty) return const SizedBox.shrink();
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
                      onTap: () => go(context, PublicProfileScreen(role: Role.donor, id: f.$5)),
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

class _TopDonorsScreenState extends State<TopDonorsScreen> with LiveLoad {
  int _period = 0; // 0 month, 1 quarter, 2 year, 3 custom
  DateTime? _from, _to;
  List<_Donor> _live = const [];

  @override
  Future<void> fetch() async {
    if (_period == 3 && (_from == null || _to == null)) {
      _live = const [];
      return;
    }
    _live = await _topDonors(const ['MONTH', 'QUARTER', 'YEAR', 'CUSTOM'][_period],
        from: _period == 3 ? _from : null, to: _period == 3 ? _to : null);
  }

  void _again(VoidCallback change) {
    setState(() {
      change();
      loading = Backend.live;
    });
    if (Backend.live) reload();
  }

  @override
  Widget build(BuildContext context) {
    final rows = Backend.live ? _live : _sampleDonors();
    final wait = busy(context);
    bool mine(_Donor d) => widget.me != null && (Backend.live ? d.$5 == widget.me : d.$1 == widget.me);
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
          onChanged: (i) => _again(() => _period = i),
        ),
        if (_period == 3)
          Row(children: [
            Expanded(child: DateField(pastOk: true, label: tr(context, 'From', 'من'), need: Need.required, initial: _from, onPicked: (d) => _again(() => _from = d))),
            const SizedBox(width: 10),
            Expanded(child: DateField(pastOk: true, label: tr(context, 'To', 'إلى'), need: Need.required, initial: _to, onPicked: (d) => _again(() => _to = d))),
          ]),
        if (wait != null) ...wait,
        if (wait == null && rows.isEmpty)
          EmptyBox(_period == 3 && (_from == null || _to == null)
              ? tr(context, 'Pick both dates', 'اختر التاريخين')
              : tr(context, 'No completed donations in this period yet', 'لا تبرعات مكتملة في هذه الفترة بعد')),
        if (wait == null && rows.isNotEmpty) Panel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++)
              InkWell(
                onTap: () => go(context, PublicProfileScreen(role: Role.donor, id: rows[i].$5)),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: mine(rows[i]) ? C.goldSoft : null,
                    border: i < rows.length - 1 ? const Border(bottom: BorderSide(color: C.line)) : null,
                  ),
                  child: Row(children: [
                    rows[i].$5 == null
                        ? LogoRing(size: 34, initials: rows[i].$2)
                        : OrgLogo(size: 34, name: rows[i].$1, url: rows[i].$6),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(rows[i].$1, style: F.body(context, w: FontWeight.w600)),
                        Text('★ ${rows[i].$3} · ${tr(context, '${rows[i].$4} donations', '${rows[i].$4} تبرعاً')}',
                            style: F.body(context, size: 11.5, color: C.muted)),
                      ]),
                    ),
                    if (mine(rows[i])) Pill(tr(context, 'You', 'أنت'), tone: Tone.navy),
                  ]),
                ),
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
    if (Backend.live) return const _LiveHome(donor: false);
    return AppPage(
      back: false,
      kicker: greeting(context),
      title: Demo.charityIn(context),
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
    if (Backend.live) return const _LiveHome(donor: true);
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

// ---------------------------------------------------------------------------
// Live home (both roles): the same blocks, filled from the server
// ---------------------------------------------------------------------------

class _LiveHome extends StatefulWidget {
  final bool donor;
  const _LiveHome({required this.donor});

  @override
  State<_LiveHome> createState() => _LiveHomeState();
}

class _LiveHomeState extends State<_LiveHome> with LiveLoad {
  List<Map<String, dynamic>> _needs = const [], _active = const [], _drafts = const [], _toRate = const [];
  List<_Donor> _top = const [];
  List<Map> _spots = const [];
  Map _impact = const {};
  int _unread = 0;

  /// One block failing must not blank the whole home.
  Future<T> _soft<T>(Future<T> f, T fallback) async {
    try {
      return await f;
    } on ApiError catch (e) {
      if (e.status == 0) rethrow; // no connection: show the page's own error
      return fallback;
    }
  }

  @override
  Future<void> fetch() async {
    final now = DateTime.now();
    final r = await Future.wait<Object?>([
      _soft(MatchingApi.inbox('NEEDS_RESPONSE'), const <Map<String, dynamic>>[]),
      _soft(DonationsApi.list('ACTIVE'), const <Map<String, dynamic>>[]),
      widget.donor ? _soft(OffersApi.drafts(), const <Map<String, dynamic>>[]) : Future.value(const <Map<String, dynamic>>[]),
      _soft(_topDonors('MONTH'), const <_Donor>[]),
      _soft(Backend.call('GET', '/placements/active'), const {'placements': []}),
      _soft<Map>(ImpactApi.mine(DateTime(now.year, now.month, 1), now), const {}),
      NotificationsApi.unreadCount(),
      // Charity: donations of the last 30 days that it can still rate (FR-ORR-01).
      widget.donor
          ? Future.value(const <Map<String, dynamic>>[])
          : _soft(DonationsApi.list('COMPLETED', from: now.subtract(const Duration(days: 30))), const <Map<String, dynamic>>[]),
    ]);
    _needs = r[0] as List<Map<String, dynamic>>;
    _active = r[1] as List<Map<String, dynamic>>;
    _drafts = r[2] as List<Map<String, dynamic>>;
    _top = r[3] as List<_Donor>;
    _spots = ((r[4] as Map)['placements'] as List).cast<Map>();
    _impact = r[5] as Map;
    _unread = r[6] as int;
    _toRate = [for (final d in r[7] as List<Map<String, dynamic>>) if (DonationsApi.can(d, 'REVIEW')) d];
  }

  String _impactText(BuildContext c) {
    final meals = [
      for (final e in (_impact['estimates'] as List? ?? const []))
        if ((e as Map)['metric'] == 'MEALS') e,
    ].firstOrNull;
    if (meals != null && num0(meals['value']) > 0) {
      return tr(c, '${qty(meals['value'])} meals this month (estimated)', '${qty(meals['value'])} وجبة هذا الشهر (تقديرياً)');
    }
    final n = _impact['donations_completed'] ?? 0;
    return tr(c, '$n donations completed this month', '$n تبرعاً مكتملاً هذا الشهر');
  }

  List<(String?, IconData?, String, String, bool, VoidCallback)> _rows(BuildContext c) {
    final donor = widget.donor;
    final rows = <(String?, IconData?, String, String, bool, VoidCallback)>[];
    if (_needs.isNotEmpty) {
      final left = [for (final m in _needs) if (m['time_left_seconds'] != null) (m['time_left_seconds'] as num).toInt()]..sort();
      final hours = left.isEmpty ? null : (left.first / 3600).ceil();
      rows.add((
        '${_needs.length}',
        null,
        tr(c, 'Matches to reply to', 'مطابقات بانتظار ردك'),
        hours == null ? '' : tr(c, 'Soonest: $hours h left', 'الأقرب: بقي $hours ساعة'),
        true,
        () {
          DonationsScreen.jump.value = 1;
          ShellScope.tab(c, 1);
        },
      ));
    }
    for (final d in _active) {
      if (rows.length >= 5) break;
      final arr = DonationsApi.arrOf(d), hand = DonationsApi.handOf(d);
      final item = '${(d['offer'] as Map)['item_name']}';
      final other = '${((donor ? d['receiver'] : d['donor']) as Map?)?['name'] ?? ''} · $item';
      void open() => go(c, DonationScreen(donor: donor, id: '${d['id']}'));
      if (hand == 3) continue;
      if (hand == 4) {
        rows.add((null, Icons.inventory_2_outlined, tr(c, 'Confirm the handoff', 'أكّد التسليم'), other, true, open));
      } else if (arr == 3) {
        rows.add((null, Icons.schedule_rounded, tr(c, 'Answer a pickup time', 'رُدّ على موعد استلام'), other, true, open));
      } else if (arr == 0) {
        rows.add((null, Icons.schedule_rounded, tr(c, 'Agree on a pickup time', 'اتفقوا على موعد الاستلام'), other, false, open));
      } else if (arr == 2 && DonationsApi.canConfirm(d) && hand == 0) {
        rows.add((null, Icons.inventory_2_outlined, tr(c, 'Confirm the handoff when it happens', 'أكّد التسليم عند حدوثه'), other, false, open));
      }
    }
    for (final d in _toRate) {
      if (rows.length >= 5) break;
      final name = '${(d['donor'] as Map?)?['name'] ?? ''}';
      rows.add((null, Icons.star_outline_rounded, tr(c, 'Rate the donation', 'قيّم التبرع'),
          '$name · ${(d['offer'] as Map)['item_name']}', false, () => go(c, DonationScreen(donor: false, id: '${d['id']}'))));
    }
    if (_drafts.isNotEmpty) {
      rows.add((
        null,
        Icons.edit_note_rounded,
        _drafts.length == 1 ? tr(c, '1 draft to confirm', 'مسودة واحدة للتأكيد') : tr(c, '${_drafts.length} drafts to confirm', '${_drafts.length} مسودات للتأكيد'),
        tr(c, 'Made by AI from your description', 'أعدّها الذكاء الاصطناعي من وصفك'),
        false,
        () {
          DonationsScreen.jump.value = 0;
          ShellScope.tab(c, 1);
        },
      ));
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final donor = widget.donor;
    final role = donor ? Role.donor : Role.charity;
    final wait = busy(context);
    final rows = wait == null ? _rows(context) : const <(String?, IconData?, String, String, bool, VoidCallback)>[];
    return AppPage(
      back: false,
      kicker: greeting(context),
      title: Backend.myName,
      trailing: _bell(context, role, dot: _unread > 0),
      children: [
        donor
            ? _GoldBar(tr(context, 'Donate surplus', 'تبرّع بالفائض'), Icons.auto_awesome_rounded, () => go(context, const DescribeScreen()))
            : _GoldBar(tr(context, 'New request', 'طلب جديد'), Icons.add_rounded, () => go(context, const NewRequestScreen())),
        if (wait != null) ...wait,
        if (wait == null) ...[
          if (rows.isNotEmpty)
            _NeedsYou(rows)
          else ...[
            Label(tr(context, 'Needs you · 0', 'بانتظارك · 0')),
            EmptyBox(tr(context, 'Nothing is waiting for you right now.', 'لا شيء بانتظارك الآن.')),
          ],
          if (_top.isNotEmpty) _TopDonorsRow(me: donor ? '${Backend.me?['id']}' : null, live: _top),
          _impactRow(context, _impactText(context), ImpactScreen(donor: donor)),
          _Featured(donor: donor, live: _spots),
        ],
      ],
    );
  }
}
