import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/profile_screens.dart';
import '../matching/matching_screens.dart';
import '../offers/offers_screens.dart';
import '../requests/requests_screens.dart';
import '../reviews/reviews_api.dart';
import 'donations_api.dart';

// ---------------------------------------------------------------------------
// Requests tab (charity) / Offers tab (business): the whole story in 4 steps
//   1 Posted   – your requests or offers (FR-CNM / FR-DCM)
//   2 Matched  – the AI's proposals: "Reply now" first, then
//                "Waiting on their reply" (PFR-AIDM-02 inbox)
//   3 Accepted – both accepted, pickup being arranged (FR-THC)
//   4 Done     – handed over and confirmed (FR-DHT-02 Completed)
//   Past       – closed/expired/fulfilled posts and ended matches
// ---------------------------------------------------------------------------

/// One match or donation card.
class _Entry {
  final String item, org, initials, score, tag;
  final Tone tone;
  final int step; // 1 reply now, 2 waiting on their reply, 3 accepted, 4 done, 0 ended
  final bool proposal; // opens the match screen (true) or the donation screen (false)
  final bool done;
  final int cat; // category index, for the filter
  final String note;
  final String from; // which of your requests / offers it belongs to
  // For opening the donation at the right step (DonationScreen).
  final int offered, unit, arr, hand;
  final bool rated;
  const _Entry(this.item, this.org, this.initials, this.score, this.tag, this.tone, this.step, this.cat,
      {this.proposal = false,
      this.done = false,
      this.note = '',
      this.from = '',
      this.offered = 3,
      this.unit = 2,
      this.arr = 0,
      this.hand = 0,
      this.rated = false});
}

/// One of your own requests (charity) or offers (business).
class _Post {
  final String item, detail, note, tag;
  final int have, need; // coverage, requests only
  final Tone tone;
  /// Offer: 0 Available … 5 Expired (OfferDetailScreen). Request: 0 Open,
  /// 1 Matched, 2 Fulfilled, 3 Closed, 4 Expired (RequestDetailScreen).
  final int status;
  const _Post(this.item, this.detail, this.note,
      {this.have = 0, this.need = 0, this.tag = '', this.tone = Tone.mist, this.status = 0});
}

/// Match quality word under a score. Every shown match is already at or above
/// the minimum score (FR-AIDM-04); this only tells good from great.
String quality(BuildContext c, String score) {
  final s = int.tryParse(score) ?? 0;
  if (s >= 80) return tr(c, 'Strong match', 'تطابق قوي');
  if (s >= 65) return tr(c, 'Good match', 'تطابق جيد');
  return tr(c, 'Fair match', 'تطابق مقبول');
}

/// Requests tab (charity) or Offers tab (business). The class keeps the name
/// DonationsScreen so links from notifications and offer details still work.
class DonationsScreen extends StatefulWidget {
  final bool donor;
  final bool back;
  /// Step to open on when pushed from another page (0 Posted … 3 Done).
  final int start;
  const DonationsScreen({super.key, required this.donor, this.back = false, this.start = 0});

  /// Set this before switching to the tab to open a step (0 Posted … 3 Done).
  static final ValueNotifier<int> jump = ValueNotifier<int>(-1);

  @override
  State<DonationsScreen> createState() => _DonationsScreenState();
}

class _DonationsScreenState extends State<DonationsScreen> {
  int _f = 0; // 0 Posted, 1 Matched, 2 Accepted, 3 Done, 4 Past (top-right button)
  // Filters (FR-DHT-04): confirmation date range, category, sort by date.
  bool _newestFirst = true;
  int? _cat; // null = all categories
  DateTime? _from, _to;
  int? _otherCat; // category filter for "Other offers"

  @override
  void initState() {
    super.initState();
    _f = widget.start;
    if (!widget.back && DonationsScreen.jump.value >= 0) {
      _f = DonationsScreen.jump.value;
      DonationsScreen.jump.value = -1;
    }
    DonationsScreen.jump.addListener(_onJump);
  }

  void _onJump() {
    final v = DonationsScreen.jump.value;
    if (v < 0 || widget.back) return;
    setState(() => _f = v);
    DonationsScreen.jump.value = -1;
  }

  @override
  void dispose() {
    DonationsScreen.jump.removeListener(_onJump);
    super.dispose();
  }

  bool get _filtered => _cat != null || _from != null || _to != null || !_newestFirst;

  String _d(DateTime d) => '${d.day}/${d.month}';

  Future<void> _openFilters() async {
    var cat = _cat;
    var newest = _newestFirst;
    DateTime? from = _from, to = _to;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(
        builder: (s, set) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 20 + MediaQuery.of(s).viewInsets.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(s, 'Filter donations', 'تصفية التبرعات'), style: F.display(s, size: 24)),
                const SizedBox(height: 16),
                FieldTitle(tr(s, 'Confirmed between', 'تاريخ التأكيد بين')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: DateField(pastOk: true, label: tr(s, 'From', 'من'), need: Need.optional, onPicked: (d) => from = d)),
                  const SizedBox(width: 10),
                  Expanded(child: DateField(pastOk: true, label: tr(s, 'To', 'إلى'), need: Need.optional, onPicked: (d) => to = d)),
                ]),
                const SizedBox(height: 16),
                FieldTitle(tr(s, 'Category', 'الفئة')),
                const SizedBox(height: 8),
                Choices(
                  items: [tr(s, 'All', 'الكل'), ...categories(s)],
                  selected: {cat == null ? 0 : cat! + 1},
                  onTap: (i) => set(() => cat = i == 0 ? null : i - 1),
                ),
                const SizedBox(height: 16),
                FieldTitle(tr(s, 'Order', 'الترتيب')),
                const SizedBox(height: 8),
                Seg(
                  items: [tr(s, 'Newest first', 'الأحدث أولاً'), tr(s, 'Oldest first', 'الأقدم أولاً')],
                  index: newest ? 0 : 1,
                  onChanged: (i) => set(() => newest = i == 0),
                ),
                const SizedBox(height: 20),
                Btn(tr(s, 'Show results', 'عرض النتائج'), onTap: () => Navigator.pop(s, true)),
                Btn(tr(s, 'Clear filters', 'مسح التصفية'), kind: BtnKind.ghost, onTap: () {
                  cat = null;
                  from = null;
                  to = null;
                  newest = true;
                  Navigator.pop(s, true);
                }),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      // TODO(backend): GET /matches/inbox?filter=… and GET /donations?view=…&category=…&from=…&to=…&sort=…
      setState(() {
        _cat = cat;
        _newestFirst = newest;
        _from = from;
        _to = to;
      });
    }
  }

  // Sample data. TODO(backend): GET /requests/mine or /offers/mine, GET /matches/inbox, GET /donations.
  List<_Post> _posts(BuildContext c, {bool past = false}) {
    if (widget.donor) {
      return past
          ? [
              _Post('Cake slices', '6 ${tr(c, 'boxes', 'صناديق')}', '', tag: tr(c, 'Expired', 'منتهي'), status: 5),
              _Post('Juice bottles', '20 ${tr(c, 'pieces', 'قطعة')}', '', tag: tr(c, 'Cancelled', 'ملغى'), status: 4),
            ]
          : [
              _Post("Za'atar manakeesh", '3 ${tr(c, 'boxes', 'صناديق')} · ${tr(c, 'expires today', 'تنتهي اليوم')}',
                  tr(c, '1 match · reply in step 2', 'مطابقة واحدة · رد في الخطوة 2')),
              _Post('Hummus trays', '10 ${tr(c, 'boxes', 'صناديق')}', tr(c, '1 match · reply in step 2', 'مطابقة واحدة · رد في الخطوة 2')),
              _Post('Croissants', '2 ${tr(c, 'boxes', 'صناديق')}', tr(c, '1 match · waiting in step 2', 'مطابقة واحدة · بانتظارهم في الخطوة 2')),
            ];
    }
    return past
        ? [
            _Post('School bags', tr(c, 'pieces', 'قطع'), '', have: 6, need: 15, tag: tr(c, 'Closed', 'مغلق'), status: 3),
            _Post('Blankets', tr(c, 'pieces', 'قطع'), '', have: 10, need: 40, tag: tr(c, 'Expired', 'منتهي'), status: 4),
          ]
        : [
            _Post('Hot meals', tr(c, 'boxes', 'صناديق'), tr(c, '3 matches · in step 2', '3 مطابقات · في الخطوة 2'),
                have: 3, need: 5, tag: tr(c, 'High', 'عالٍ'), tone: Tone.alert),
            _Post('Breakfast items', tr(c, 'pieces', 'قطع'), tr(c, 'Covered · see step 3', 'مكتمل التغطية · الخطوة 3'),
                have: 65, need: 65, tag: tr(c, 'Medium', 'متوسط'), tone: Tone.gold, status: 1),
            _Post('Rice & lentils', tr(c, 'kg', 'كغ'), tr(c, 'Looking for matches', 'نبحث عن مطابقات'),
                have: 0, need: 50, tag: tr(c, 'Medium', 'متوسط'), tone: Tone.gold),
          ];
  }

  /// [reply now, waiting on their reply, accepted, done, ended]
  List<List<_Entry>> _lists(BuildContext c) {
    final donor = widget.donor;
    // Sample counterparts: charities see businesses, businesses see charities.
    final o1 = donor ? 'Tkiyet Um Ali' : 'Al-Reef Bakery';
    final i1 = donor ? 'TU' : 'AR';
    final o2 = donor ? 'Dar Al-Hanan' : 'Sahtain Restaurant';
    final i2 = donor ? 'DA' : 'SR';
    final o3 = donor ? 'Al-Amal Society' : 'Green Basket Market';
    final i3 = donor ? 'AA' : 'GB';
    String from(String en, String ar) =>
        donor ? tr(c, 'Their request: $en', 'طلبهم: $ar') : tr(c, 'For your request: $en', 'لطلبك: $ar');
    final meals = from('Hot meals', 'وجبات ساخنة');
    final breakfast = from('Breakfast items', 'مواد فطور');
    return [
      [
        _Entry("Za'atar manakeesh · 3 boxes", '$o1 · ~3 km', i1, '85', tr(c, 'Reply within 5 h', 'رد خلال 5 س'),
            Tone.alert, 1, 0, proposal: true, from: meals),
        _Entry('Hummus trays · 10 boxes', '$o2 · ~30 km', i2, '75', tr(c, 'Reply within 20 h', 'رد خلال 20 س'),
            Tone.gold, 1, 0, proposal: true, from: meals),
      ],
      [
        _Entry('Croissants · 2 boxes', '$o2 · ~26 km', i2, '77', '', Tone.sky, 2, 1,
            proposal: true, from: meals, note: tr(c, 'You accepted · waiting for $o2', 'قبلتَ · بانتظار $o2')),
      ],
      [
        donor
            ? _Entry('Yogurt cups · 40 pieces', '$o1 · ~3 km', i1, '88',
                tr(c, 'Handed over · waiting for them to confirm', 'تم التسليم · بانتظار تأكيدهم'), Tone.sky, 3, 1,
                from: breakfast, offered: 40, unit: 1, arr: 2, hand: 1)
            : _Entry('Yogurt cups · 40 pieces', '$o1 · ~3 km', i1, '88',
                tr(c, 'Handed over · confirm you received it', 'تم التسليم · أكّد الاستلام'), Tone.alert, 3, 1,
                from: breakfast, offered: 40, unit: 1, arr: 2, hand: 4),
        donor
            ? _Entry('Fresh bread · 25 pieces', '$o3 · ~5 km', i3, '81',
                tr(c, 'Pickup time proposed · answer it', 'اقتُرح موعد استلام · رُدّ عليه'), Tone.alert, 3, 0,
                from: breakfast, offered: 25, unit: 1, arr: 3)
            : _Entry('Fresh bread · 25 pieces', '$o3 · ~5 km', i3, '81',
                tr(c, 'Pickup time proposed · answer it', 'اقتُرح موعد استلام · رُدّ عليه'), Tone.alert, 3, 0,
                from: breakfast, offered: 25, unit: 1, arr: 3),
        _Entry('Mujaddara · 3 boxes', '$o2 · ~6 km', i2, '79', tr(c, 'Under review', 'قيد المراجعة'), Tone.alert, 3, 0,
            from: meals, offered: 3, unit: 2, arr: 2, hand: 3),
      ],
      [
        _Entry('Rice bags · 20 kg', '$o3 · 12 Nov', i3, '81', tr(c, 'Finished · rate them', 'مكتمل · قيّمهم'), Tone.green, 4, 1,
            done: true, from: from('Rice for families', 'أرز للعائلات'), offered: 20, unit: 0, arr: 2, hand: 2),
        _Entry('Winter jackets · 15 pieces', '$o1 · 3 Nov', i1, '90', tr(c, 'Finished', 'مكتمل'), Tone.green, 4, 3,
            done: true, from: from('Winter clothing', 'ملابس شتوية'), offered: 15, unit: 1, arr: 2, hand: 2, rated: true),
      ],
      [
        _Entry('Arabic bread · 18 pieces', '$o3 · ~36 km', i3, '58', tr(c, 'Expired', 'انتهت'), Tone.mist, 0, 0, proposal: true),
        _Entry('Fresh tomatoes · 30 kg', '$o2 · ~36 km', i2, '71', tr(c, 'Cancelled', 'ملغاة'), Tone.mist, 0, 2, proposal: true),
        _Entry('Pastries · 4 boxes', '$o3 · ~44 km', i3, '52', tr(c, 'Rejected', 'مرفوضة'), Tone.mist, 0, 1, proposal: true),
        _Entry('Cleaning sprays · 12 pieces', '$o2 · 9 Nov', i2, '74', tr(c, 'Donation cancelled', 'أُلغي التبرع'), Tone.mist, 0, 4,
            offered: 12, unit: 1, arr: 2, hand: 5),
      ],
    ];
  }

  Widget _logo(String ini) => ini == 'TU' ? const LogoRing(size: 44, charityLogo: true) : LogoRing(size: 44, initials: ini);

  Widget _card(BuildContext c, _Entry e) {
    final donor = widget.donor;
    final org = e.org.split(' · ').first;
    return Panel(
      attention: e.step == 1, // needs your reply now
      onTap: () => go(
        c,
        e.proposal
            ? MatchDetailScreen(
                donor: donor,
                start: e.step == 1 ? MatchStart.reply : (e.step == 2 ? MatchStart.accepted : MatchStart.ended),
                item: e.item,
                org: org,
                endedLabel: e.step == 0 ? e.tag : null,
                score: e.score,
              )
            : DonationScreen(
                donor: donor,
                item: e.item.split(' · ').first,
                other: org,
                offered: e.offered,
                unit: e.unit,
                arr: e.arr,
                hand: e.hand,
                rated: e.rated,
              ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _logo(e.initials),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.item, style: F.body(c, size: 15, w: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(e.org, style: F.body(c, size: 12.5, color: C.muted)),
                if (e.from.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(e.from, style: F.body(c, size: 12, w: FontWeight.w600, color: C.goldInk)),
                ],
                if (e.tag.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Pill(e.tag, tone: e.tone, icon: e.done ? Icons.check_circle_rounded : null),
                ],
                if (e.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(e.note, style: F.body(c, size: 11.5, color: C.muted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (e.done)
                const Icon(Icons.check_circle_rounded, color: C.green, size: 30)
              else if (e.step == 0)
                const Icon(Icons.history_rounded, color: C.muted, size: 28)
              else
                Text(e.score, style: F.number(c, size: 26)),
              const SizedBox(height: 2),
              Text(e.done ? tr(c, 'Done', 'تم') : (e.step == 0 ? tr(c, 'Ended', 'انتهت') : quality(c, e.score)),
                  style: F.body(c, size: 10.5, w: FontWeight.w600, color: e.done ? C.green : (e.step == 0 ? C.muted : C.goldInk))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _postCard(BuildContext c, _Post p) {
    if (widget.donor) {
      return RowCard(
        title: p.item,
        sub: p.detail,
        note: p.note.isEmpty ? null : p.note,
        pill: p.tag.isEmpty ? null : Pill(p.tag, tone: p.tone),
        onTap: () => go(c, OfferDetailScreen(item: p.item, status: p.status)),
      );
    }
    return Panel(
      onTap: () => go(c, RequestDetailScreen(item: p.item, status: p.status)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(p.item, style: F.body(c, size: 15, w: FontWeight.w600))),
            Pill(p.tag, tone: p.tone),
          ]),
          const SizedBox(height: 10),
          Bar(p.need == 0 ? 0 : p.have / p.need),
          const SizedBox(height: 8),
          Text(tr(c, '${p.have} of ${p.need} ${p.detail} covered', '${p.have} من ${p.need} ${p.detail} مغطّاة'),
              style: F.body(c, size: 12.5, color: C.muted)),
          if (p.note.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(p.note, style: F.body(c, size: 12, color: C.goldInk, w: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final donor = widget.donor;
    final lists = _lists(context);
    final posts = _posts(context);
    final pastPosts = _posts(context, past: true);
    final replies = lists[0].length;
    final usesFilter = _f >= 2; // date / category filters apply to donations
    List<_Entry> filt(List<_Entry> l) {
      if (!usesFilter) return l;
      final r = l.where((e) => _cat == null || e.cat == _cat).toList();
      return _newestFirst ? r : r.reversed.toList();
    }

    final labels = [
      tr(context, 'Posted', 'منشورة'),
      tr(context, 'Matched', 'مطابقات'),
      tr(context, 'Accepted', 'مقبولة'),
      tr(context, 'Done', 'مكتملة'),
    ];
    final counts = [posts.length, lists[0].length + lists[1].length, lists[2].length, lists[3].length];
    final summary = [
      if (_cat != null) categories(context)[_cat!],
      if (_from != null || _to != null) '${_from == null ? '…' : _d(_from!)} – ${_to == null ? '…' : _d(_to!)}',
      if (!_newestFirst) tr(context, 'Oldest first', 'الأقدم أولاً'),
    ].join(' · ');
    // Browse (PFR-AIDM-03): Available offers of approved businesses, newest
    // first, category filter, view only; a link when you already have a match
    // on it; a placement slot at the top.
    // (item, details, business · tags · rating · distance, initials, category, has a match with you)
    final others = [
      ('Labneh tubs', tr(context, '24 pieces · until 3 Dec', '24 قطعة · حتى 3 ديسمبر'),
          'Al-Wadi Dairy · ${tr(context, 'Verified', 'موثّق')} · ★ 4.7 · ~4 km', 'AW', 1, false),
      ("Za'atar manakeesh", tr(context, '3 boxes · until 2 Dec', '3 صناديق · حتى 2 ديسمبر'),
          'Al-Reef Bakery · ${tr(context, 'Top Contributor', 'من أكبر المتبرعين')} · ★ 4.9 · ~3 km', 'AR', 0, true),
      ('Tomatoes', tr(context, '30 kg · until 4 Dec', '30 كغ · حتى 4 ديسمبر'),
          'Green Basket Market · ${tr(context, 'Verified', 'موثّق')} · ★ 4.7 · ~7 km', 'GB', 2, false),
    ].where((o) => _otherCat == null || o.$5 == _otherCat).toList();
    final mutedC = F.body(context, size: 13, color: C.muted);

    return AppPage(
      back: widget.back,
      center: true,
      title: donor ? tr(context, 'Offers', 'العروض') : tr(context, 'Requests', 'الطلبات'),
      trailing: PastButton(
        on: _f == 4,
        count: lists[4].length + pastPosts.length,
        onTap: () => setState(() => _f = _f == 4 ? 0 : 4),
      ),
      children: [
        if (donor) ...[
          Btn(tr(context, 'New offer', 'عرض جديد'), icon: Icons.add_rounded, strong: true, onTap: () => go(context, const DescribeScreen())),
        ] else
          Btn(tr(context, 'New request', 'طلب جديد'),
              icon: Icons.add_rounded, strong: true, onTap: () => go(context, const NewRequestScreen())),
        StageScroller(
          stages: [for (var i = 0; i < labels.length; i++) (labels[i], counts[i])],
          index: _f == 4 ? -1 : _f,
          onChanged: (i) => setState(() => _f = i),
        ),
        if (replies > 0 && _f != 1)
          Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _f = 1),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.timer_outlined, size: 16, color: C.alert),
                  const SizedBox(width: 6),
                  Text(tr(context, '$replies need your reply in step 2', '$replies بانتظار ردك في الخطوة 2'),
                      style: F.body(context, size: 13, w: FontWeight.w600, color: C.alert)),
                ]),
              ),
            ),
          ),
        if (_f == 4)
          Text(
              tr(context, 'Things that ended without finishing: expired, closed, rejected or cancelled. Finished ones are in step 4.',
                  'ما انتهى دون أن يكتمل: منتهٍ أو مغلق أو مرفوض أو ملغى. المكتمل في الخطوة 4.'),
              textAlign: TextAlign.center,
              style: mutedC),
        if (usesFilter)
          Row(children: [
            OutlinedButton.icon(
              onPressed: _openFilters,
              icon: const Icon(Icons.tune_rounded, size: 18, color: C.navy),
              label: Text(tr(context, 'Filter', 'تصفية'), style: F.body(context, size: 13.5, w: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: _filtered ? C.gold : C.goldLine),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_filtered ? summary : tr(context, 'All categories, newest first', 'كل الفئات، الأحدث أولاً'),
                  style: F.body(context, size: 12.5, color: C.muted)),
            ),
          ]),
        // ----- 1 Posted
        if (_f == 0) ...[
          Text(
              donor
                  ? tr(context, 'What you offered. The AI looks for charities that need it.',
                      'ما عرضته. يبحث الذكاء الاصطناعي عن جمعيات تحتاجه.')
                  : tr(context, 'What you asked for. The AI looks for offers that fit.',
                      'ما طلبته. يبحث الذكاء الاصطناعي عن عروض مناسبة.'),
              textAlign: TextAlign.center,
              style: mutedC),
          for (final p in posts) _postCard(context, p),
          if (donor) ...offerDraftsAndAttention(context),
        ],
        // ----- 2 Matched
        if (_f == 1) ...[
          Text(
              tr(context, 'The AI paired these with your ${donor ? 'offers' : 'requests'}. Both sides must accept.',
                  'اقترحها الذكاء الاصطناعي ل${donor ? 'عروضك' : 'طلباتك'}. يجب أن يقبل الطرفان.'),
              textAlign: TextAlign.center,
              style: mutedC),
          Label(tr(context, 'Reply now · ${lists[0].length}', 'رد الآن · ${lists[0].length}')),
          if (lists[0].isEmpty) EmptyBox(tr(context, 'Nothing to reply to', 'لا شيء بانتظار ردك')),
          for (final e in lists[0]) _card(context, e),
          Label(tr(context, 'Waiting on their reply · ${lists[1].length}', 'بانتظار ردّهم · ${lists[1].length}')),
          if (lists[1].isEmpty) EmptyBox(tr(context, 'Nothing here', 'لا يوجد شيء')),
          for (final e in lists[1]) _card(context, e),
          if (!donor) ...[
            const SizedBox(height: 4),
            Container(height: 1, color: C.line2),
            Text(tr(context, 'Other offers', 'عروض أخرى'), style: F.display(context, size: 22)),
            Text(
                tr(context, 'What businesses have now, newest first. For viewing only: to get one, post a request and the AI matches you.',
                    'ما لدى الشركات الآن، الأحدث أولاً. للاطلاع فقط: للحصول على عرض، انشر طلباً ويطابقك الذكاء الاصطناعي.'),
                style: F.body(context, size: 12.5, color: C.muted)),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final c in [null, 0, 1, 2, 3])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(c == null ? tr(context, 'All', 'الكل') : categories(context)[c],
                          style: F.body(context, size: 12.5, color: C.navy)),
                      selected: _otherCat == c,
                      selectedColor: C.goldSoft,
                      backgroundColor: C.white,
                      side: BorderSide(color: _otherCat == c ? C.gold : C.goldLine),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _otherCat = c), // TODO(backend): GET /offers/browse?category=…
                    ),
                  ),
              ]),
            ),
            // Placement slot (FR-ORA-06).
            Panel(
              color: C.goldSoft,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () => go(context, const PublicProfileScreen(role: Role.donor)),
              child: Row(children: [
                const LogoRing(size: 34, initials: 'GB'),
                const SizedBox(width: 10),
                Expanded(child: Text('Green Basket Market', style: F.body(context, size: 13.5, w: FontWeight.w600))),
                Pill(tr(context, 'Sponsored', 'برعاية'), tone: Tone.mist),
              ]),
            ),
            if (others.isEmpty) EmptyBox(tr(context, 'No offers in this category', 'لا توجد عروض في هذه الفئة')),
            for (final o in others)
              Panel(
                onTap: o.$6
                    ? () => go(context, MatchDetailScreen(donor: false, item: "${o.$1} · 3 boxes", org: 'Al-Reef Bakery', score: '85'))
                    : null,
                child: Row(children: [
                  LogoRing(size: 44, initials: o.$4),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.$1, style: F.body(context, size: 15, w: FontWeight.w600)),
                      Text(o.$2, style: F.body(context, size: 12.5)),
                      Text(o.$3, style: F.body(context, size: 12, color: C.muted)),
                      if (o.$6) ...[
                        const SizedBox(height: 4),
                        Text(tr(context, 'You have a match on this · open it →', 'لديك مطابقة على هذا · افتحها ←'),
                            style: F.body(context, size: 12, w: FontWeight.w600, color: C.goldInk)),
                      ],
                    ]),
                  ),
                ]),
              ),
          ],
        ],
        // ----- 3 Accepted / 4 Done
        if (_f == 2 || _f == 3) ...[
          if (filt(lists[_f]).isEmpty) EmptyBox(tr(context, 'Nothing here', 'لا يوجد شيء')),
          for (final e in filt(lists[_f])) _card(context, e),
        ],
        // A request whose donations all arrived is finished, not past.
        if (_f == 3 && !donor) ...[
          Label(tr(context, 'Requests fully received', 'طلبات استُلمت بالكامل')),
          _postCard(context,
              _Post('Hygiene kits', tr(context, 'pieces', 'قطع'), '', have: 20, need: 20, tag: tr(context, 'Fulfilled', 'مكتمل'), tone: Tone.green, status: 2)),
        ],
        // ----- Past
        if (_f == 4) ...[
          Label(donor ? tr(context, 'Your offers', 'عروضك') : tr(context, 'Your requests', 'طلباتك')),
          for (final p in pastPosts) _postCard(context, p),
          Label(tr(context, 'Matches and donations', 'المطابقات والتبرعات')),
          if (filt(lists[4]).isEmpty) EmptyBox(tr(context, 'Nothing here', 'لا يوجد شيء')),
          for (final e in filt(lists[4])) _card(context, e),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// One donation: overview, messages, arrangement
// ---------------------------------------------------------------------------

class DonationScreen extends StatefulWidget {
  final bool donor;
  final String item;
  final String? other;
  final int offered;
  /// 0 kg, 1 pieces, 2 boxes, 3 litres
  final int unit;
  /// Pickup arrangement: 0 none yet, 1 you proposed (waiting), 2 agreed, 3 they proposed (answer it)
  final int arr;
  /// Handoff: 0 not yet, 1 you confirmed (waiting for them), 2 completed,
  /// 3 under review, 4 they confirmed (waiting for you), 5 cancelled
  final int hand;
  final bool rated;
  const DonationScreen({
    super.key,
    required this.donor,
    this.item = "Za'atar manakeesh",
    this.other,
    this.offered = 3,
    this.unit = 2,
    this.arr = 0,
    this.hand = 0,
    this.rated = false,
  });

  @override
  State<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<DonationScreen> {
  int _tab = 0;
  late int _arr = widget.arr;
  late int _hand = widget.hand;
  late bool _rated = widget.rated;
  bool _changing = false;
  bool _reported = false; // one unresolved report per donation (FR-DCC-06)
  int _method = 0; // 0 charity collects, 1 donor delivers, 2 other
  // Prefilled from the best overlap of the two collection times (FR-DCC-02).
  DateTime? _pDate = DateTime(2026, 12, 2);
  TimeOfDay? _pTime = const TimeOfDay(hour: 18, minute: 30);
  bool _pTried = false;
  int _received = 0;
  final Map<int, int> _stars = {};
  final _msg = TextEditingController();
  // Handoff contact for this donation, prefilled from the profile (FR-DCC-03).
  late String _myName = widget.donor ? 'Omar Nasser' : 'Rana Haddad';
  late String _myPhone = widget.donor ? '+962 79 555 0111' : '+962 79 555 0101';
  late List<(bool, String, String)> _msgs; // (mine, text, time)
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    _received = widget.offered;
    _msgs = [
      (false, 'Thank you! Does this evening work?', 'Today 2:05 PM'),
      (true, 'Yes, after 6.', 'Today 2:12 PM'),
    ];
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _msg.dispose();
    super.dispose();
  }

  // TODO(backend): _later only fakes the other organization confirming after
  // 3 seconds. Remove it once real updates come from the server.
  void _later(VoidCallback fn) {
    _timers.add(Timer(const Duration(seconds: 3), () {
      if (mounted) setState(fn);
    }));
  }

  String get _other => widget.other ?? (widget.donor ? 'Tkiyet Um Ali' : 'Al-Reef Bakery');
  String _unitName(BuildContext c) => units(c)[widget.unit];
  bool get _active => _hand != 2 && _hand != 5;
  bool get _food => widget.item != 'Winter jackets' && widget.item != 'Cleaning sprays';

  (String, Tone) _status(BuildContext c) => switch (_hand) {
        5 => (tr(c, 'Cancelled', 'ملغى'), Tone.mist),
        3 => (tr(c, 'Under review', 'قيد المراجعة'), Tone.alert),
        2 => (tr(c, 'Done', 'تم'), Tone.green),
        _ => (widget.donor && _hand == 1) || (!widget.donor && _hand == 4)
            ? (tr(c, 'Picked up', 'تم الاستلام'), Tone.gold)
            : (tr(c, 'Accepted', 'مقبول'), Tone.gold),
      };

  @override
  Widget build(BuildContext context) {
    final st = _status(context);
    return AppPage(
      title: widget.item,
      kicker: _other,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: Pill(st.$1, tone: st.$2)),
        Seg(
          items: [tr(context, 'Overview', 'نظرة'), tr(context, 'Messages', 'الرسائل'), tr(context, 'Pickup', 'الاستلام')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (_tab == 0) ..._overview(context),
        if (_tab == 1) ..._messages(context),
        if (_tab == 2) ..._arrangement(context),
      ],
    );
  }

  // ----- Overview (FR-DHT-03) ---------------------------------------------

  List<Widget> _overview(BuildContext c) {
    final agreed = _arr == 2;
    final u = _unitName(c);
    final timeline = <(String, String)>[
      (tr(c, 'Both accepted', 'قبل الطرفان'), tr(c, '28 Nov · 1:42 PM', '28 نوفمبر · 1:42 م')),
      if (_arr == 1 || _arr == 3 || agreed) (tr(c, 'Pickup time proposed', 'اقتُرح موعد الاستلام'), tr(c, '28 Nov · 1:55 PM', '28 نوفمبر · 1:55 م')),
      if (agreed) (tr(c, 'Pickup agreed', 'تم الاتفاق على الاستلام'), tr(c, '28 Nov · 2:10 PM', '28 نوفمبر · 2:10 م')),
      if (_hand == 1 || _hand == 4 || _hand == 2 || _hand == 3)
        (tr(c, 'Handed over', 'تم التسليم'), tr(c, 'Today · 6:34 PM', 'اليوم · 6:34 م')),
      if (_hand == 2) (tr(c, 'Received · $_received $u · done', 'تم الاستلام · $_received $u · اكتمل'), tr(c, 'Today · 6:50 PM', 'اليوم · 6:50 م')),
      if (_hand == 3) (tr(c, 'Under review', 'قيد المراجعة'), tr(c, 'Today · 7:10 PM', 'اليوم · 7:10 م')),
      if (_hand == 5) (tr(c, 'Cancelled by the business', 'ألغته الشركة'), tr(c, '9 Nov', '9 نوفمبر')),
    ];
    final waitingForMe = (_hand == 0 && agreed) || _hand == 4;
    return [
      Tiles([
        Tile('${widget.offered}', tr(c, 'offered · $u', 'معروض · $u')),
        Tile('${widget.offered}', tr(c, 'counted', 'محسوب')),
        Tile(_hand == 2 ? '$_received' : '–', tr(c, 'received', 'مستلم')),
      ]),
      if (_active && _hand != 3) ...[
        if (_arr == 0)
          RowCard(
            attention: true,
            leading: const Icon(Icons.local_shipping_outlined, color: C.alert),
            title: tr(c, 'Agree on a pickup time', 'اتفقوا على موعد الاستلام'),
            onTap: () => setState(() => _tab = 2),
          ),
        if (_arr == 3)
          RowCard(
            attention: true,
            leading: const Icon(Icons.local_shipping_outlined, color: C.alert),
            title: tr(c, '$_other proposed a pickup time', 'اقترح $_other موعداً للاستلام'),
            sub: tr(c, 'Accept it, say no, or suggest another', 'اقبله أو ارفضه أو اقترح غيره'),
            onTap: () => setState(() => _tab = 2),
          ),
        if (_arr == 1)
          Notice(tr(c, 'Pickup time sent. Waiting for $_other to answer.', 'أُرسل موعد الاستلام. بانتظار رد $_other.'),
              tone: Tone.sky),
      ],
      if (agreed)
        KvList([
          (tr(c, 'Pickup', 'الاستلام'), _methodName(c, _method)),
          (tr(c, 'When', 'متى'), tr(c, 'Today · 6:30 PM', 'اليوم · 6:30 م')),
          (tr(c, 'Where', 'أين'), tr(c, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان')),
        ]),
      Label(tr(c, 'Handoff contacts', 'جهات التسليم')),
      Panel(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(c, 'You', 'أنت'), style: F.body(c, size: 12, color: C.muted)),
                Text('$_myName · $_myPhone', style: F.body(c, w: FontWeight.w600)),
              ]),
            ),
            if (_active)
              TextButton(
                onPressed: _editContact,
                child: Text(tr(c, 'Edit', 'تعديل'), style: F.body(c, size: 13, w: FontWeight.w600, color: C.goldInk)),
              ),
          ]),
          const Divider(color: C.line),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_other, style: F.body(c, size: 12, color: C.muted)),
                Text(widget.donor ? 'Huda Khalil · +962 79 555 0199' : 'Omar Nasser · +962 79 555 0111',
                    style: F.body(c, w: FontWeight.w600)),
              ]),
            ),
          ]),
        ]),
      ),
      Text(tr(c, 'A driver can be the contact. Each side can change its own while the donation is active.',
              'يمكن أن يكون السائق هو جهة التواصل. يغيّر كل طرف جهته ما دام التبرع نشطاً.'),
          style: F.body(c, size: 11.5, color: C.muted)),
      if (_hand == 4)
        Notice(
            widget.donor
                ? tr(c, '$_other says they received it. Did you hand it over?', 'يقول $_other إنهم استلموه. هل سلّمته؟')
                : tr(c, '$_other says they handed it over. Did you get it?', 'يقول $_other إنه سلّمه. هل استلمته؟'),
            tone: Tone.alert,
            icon: Icons.inventory_2_outlined),
      if (waitingForMe) ...[
        Label(tr(c, 'Did it happen?', 'هل تمّ؟')),
        BtnPair(
          Btn(tr(c, 'Did not happen', 'لم يتم'), kind: BtnKind.danger, onTap: () async {
            final r = await reasonSheet(c, title: tr(c, 'What happened?', 'ماذا حدث؟'), ok: tr(c, 'Send', 'إرسال'));
            if (r == null) return;
            await DonationsApi.confirm('donation-1', 'DID_NOT_HAPPEN', note: r); // TODO(backend)
            if (mounted) setState(() => _hand = 3);
          }),
          Btn(widget.donor ? tr(c, 'Handed over', 'تم التسليم') : tr(c, 'Received', 'استلمنا'), onTap: () async {
            num? qty;
            String? note;
            if (!widget.donor) {
              final r = await _receivedSheet(c);
              if (r == null) return;
              qty = r.$1;
              note = r.$2;
            }
            await DonationsApi.confirm('donation-1', widget.donor ? 'HANDED_OVER' : 'RECEIVED',
                receivedQuantity: qty, note: note); // TODO(backend)
            if (!mounted) return;
            if (qty != null) _received = qty.toInt();
            if (_hand == 4) {
              setState(() => _hand = 2); // both confirmed
            } else {
              setState(() => _hand = 1);
              _later(() => _hand = 2);
            }
          }),
        ),
      ],
      if (_hand == 1)
        Notice(tr(c, 'Waiting for $_other to confirm. They get a reminder after 24 h.', 'بانتظار تأكيد $_other. يصلهم تذكير بعد 24 ساعة.'),
            tone: Tone.sky),
      if (_hand == 3)
        Notice(tr(c, 'An administrator is reviewing this donation. You can still send messages.', 'يراجع المسؤول هذا التبرع. ما زال بإمكانك إرسال الرسائل.'),
            tone: Tone.alert),
      if (_hand == 5)
        Notice(tr(c, 'The business cancelled this donation. Reason: the item went bad.', 'ألغت الشركة هذا التبرع. السبب: تلف الصنف.'),
            tone: Tone.mist),
      if (_hand == 2) ...[
        Done(tr(c, 'Donation completed', 'اكتمل التبرع')),
        if (!_rated) _ratingCard(c) else Notice(tr(c, 'Your review is saved.', 'تم حفظ تقييمك.'), tone: Tone.sky),
      ],
      Label(tr(c, 'Timeline', 'المسار')),
      Timeline(timeline),
      if (_reported)
        Notice(tr(c, 'Your report was sent. An administrator is looking at it.', 'أُرسل بلاغك، ويراجعه المسؤول.'),
            tone: Tone.mist, icon: Icons.flag_outlined)
      else if (_hand != 5)
        Btn(tr(c, 'Report a problem', 'الإبلاغ عن مشكلة'),
            kind: BtnKind.ghost,
            icon: Icons.flag_outlined,
            onTap: () => go(c, ReportScreen(other: _other, onSent: () => setState(() => _reported = true)))),
    ];
  }

  Future<void> _editContact() async {
    final name = TextEditingController(text: _myName);
    final phone = TextEditingController(text: _myPhone);
    var tried = false;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(builder: (s, set) {
        final n = name.text.trim().length;
        final digits = normalizeDigits(phone.text).replaceAll(RegExp(r'[^0-9]'), '');
        final nameBad = n < 2 || n > 100;
        final phoneBad = digits.length < 8 || digits.length > 15;
        return Padding(
          padding: EdgeInsets.fromLTRB(22, 24, 22, 16 + MediaQuery.of(s).viewInsets.bottom),
          child: SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr(s, 'Handoff contact', 'جهة التسليم'), style: F.display(s, size: 26)),
              const SizedBox(height: 4),
              Text(tr(s, 'For this donation only.', 'لهذا التبرع فقط.'), style: F.body(s, size: 12.5, color: C.muted)),
              const SizedBox(height: 14),
              Field(
                  need: Need.required,
                  label: tr(s, 'Name', 'الاسم'),
                  controller: name,
                  onChanged: (_) => set(() {}),
                  error: tried && nameBad ? tr(s, '2 to 100 characters', 'من 2 إلى 100 حرف') : null),
              const SizedBox(height: 10),
              Field(
                  need: Need.required,
                  label: tr(s, 'Phone', 'الهاتف'),
                  controller: phone,
                  keyboard: TextInputType.phone,
                  onChanged: (_) => set(() {}),
                  error: tried && phoneBad ? tr(s, '8 to 15 digits', 'من 8 إلى 15 رقماً') : null),
              const SizedBox(height: 14),
              Btn(tr(s, 'Save', 'حفظ'), onTap: () {
                if (nameBad || phoneBad) {
                  set(() => tried = true);
                  return;
                }
                Navigator.pop(s, true);
              }),
              Btn(tr(s, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => Navigator.pop(s, false)),
            ]),
          ),
        );
      }),
    );
    if (ok == true) {
      await DonationsApi.updateHandoffContact('donation-1', name.text.trim(), phone.text.trim()); // TODO(backend)
      if (mounted) {
        setState(() {
          _myName = name.text.trim();
          _myPhone = phone.text.trim();
        });
      }
    }
    name.dispose();
    phone.dispose();
  }

  /// Received quantity (> 0, ≤ offered, the offer's unit) and a note that is
  /// required when it differs (FR-THC-04).
  Future<(num, String?)?> _receivedSheet(BuildContext c) async {
    final ctl = TextEditingController(text: '${widget.offered}');
    final noteCtl = TextEditingController();
    var tried = false;
    final r = await showModalBottomSheet<(num, String?)>(
      context: c,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(builder: (s, set) {
        final qErr = qtyError(s, ctl.text, widget.unit, max: widget.offered.toDouble());
        final q = double.tryParse(normalizeDigits(ctl.text.trim()));
        final differs = q != null && q != widget.offered;
        final noteBad = differs && noteCtl.text.trim().isEmpty;
        return Padding(
          padding: EdgeInsets.fromLTRB(22, 24, 22, 16 + MediaQuery.of(s).viewInsets.bottom),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(s, 'How much did you get?', 'كم استلمتم؟'), style: F.display(s, size: 26)),
                const SizedBox(height: 14),
                Field(
                  need: Need.required,
                  label: tr(s, 'Received (${_unitName(s)}, up to ${widget.offered})', 'المستلم (${_unitName(s)}، حتى ${widget.offered})'),
                  controller: ctl,
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => set(() {}),
                  error: tried ? qErr : null,
                ),
                const SizedBox(height: 10),
                Field(
                  need: differs ? Need.required : Need.optional,
                  label: tr(s, 'Note', 'ملاحظة'),
                  hint: differs ? tr(s, 'Required: the amount is different', 'مطلوب: الكمية مختلفة') : null,
                  controller: noteCtl,
                  maxLines: 2,
                  maxLength: 500,
                  onChanged: (_) => set(() {}),
                  error: tried && noteBad ? tr(s, 'Say what was different', 'اذكر ما الذي اختلف') : null,
                ),
                const SizedBox(height: 10),
                Btn(tr(s, 'Confirm', 'تأكيد'), onTap: () {
                  if (qErr != null || noteBad) {
                    set(() => tried = true);
                    return;
                  }
                  Navigator.pop(s, (q!, noteCtl.text.trim().isEmpty ? null : noteCtl.text.trim()));
                }),
                Btn(tr(s, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => Navigator.pop(s)),
              ],
            ),
          ),
        );
      }),
    );
    ctl.dispose();
    noteCtl.dispose();
    return r;
  }

  Widget _ratingCard(BuildContext c) {
    // Charity rates the business: overall, quality, condition, freshness (food only)
    // and "quantity as agreed". Business rates the charity: communication,
    // coordination, punctuality, overall (FR-ORR-01–03).
    final crit = widget.donor
        ? [tr(c, 'Communication', 'التواصل'), tr(c, 'Coordination', 'التنسيق'), tr(c, 'Punctuality', 'الالتزام بالوقت'), tr(c, 'Overall', 'التقييم العام')]
        : [
            tr(c, 'Overall', 'التقييم العام'),
            tr(c, 'Quality', 'الجودة'),
            tr(c, 'Condition', 'الحالة'),
            if (_food) tr(c, 'Freshness', 'الطزاجة'),
          ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(c, 'Rate $_other', 'قيّم $_other'), style: F.display(c, size: 22)),
          const SizedBox(height: 10),
          for (var i = 0; i < crit.length; i++)
            Row(
              children: [
                Expanded(child: Text(crit[i], style: F.body(c, size: 13))),
                Stars(value: _stars[i] ?? 0, size: 24, onChanged: (v) => setState(() => _stars[i] = v)),
              ],
            ),
          if (!widget.donor) ...[
            const SizedBox(height: 6),
            YesNo(
                label: tr(c, 'Quantity as agreed?', 'الكمية كما اتُّفق؟'),
                value: _received >= widget.offered,
                onChanged: (_) {}),
          ],
          const SizedBox(height: 10),
          Field(need: Need.optional, label: tr(c, 'Comment', 'تعليق'), maxLines: 2, maxLength: 500),
          const SizedBox(height: 10),
          Text(tr(c, 'Reviews can’t be edited or deleted later.', 'لا يمكن تعديل التقييم أو حذفه لاحقاً.'),
              style: F.body(c, size: 11.5, color: C.muted)),
          const SizedBox(height: 6),
          Btn(tr(c, 'Submit', 'إرسال'), onTap: () async {
            if (_stars.length < crit.length) {
              snack(c, tr(c, 'Rate every line first', 'قيّم كل البنود أولاً'));
              return;
            }
            await ReviewsApi.submitReview('donation-1', {'ratings': _stars.map((k, v) => MapEntry('$k', v))}); // TODO(backend)
            if (mounted) setState(() => _rated = true);
          }),
        ],
      ),
    );
  }

  // ----- Messages (FR-DCC-01, 05) ------------------------------------------

  List<Widget> _messages(BuildContext c) {
    final open = _active; // posting only while Matched, Collected or Under Review
    final me = widget.donor ? 'Al-Reef Bakery' : 'Tkiyet Um Ali';
    return [
      for (final m in _msgs)
        Align(
          alignment: m.$1 ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Column(
            crossAxisAlignment: m.$1 ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: m.$1 ? C.navy : C.white,
                  border: m.$1 ? null : Border.all(color: C.goldLine),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(m.$2, style: F.body(c, color: m.$1 ? C.paper : C.navy)),
              ),
              const SizedBox(height: 3),
              Text('${m.$1 ? me : _other} · ${m.$3}', style: F.body(c, size: 11, color: C.muted)),
            ],
          ),
        ),
      if (!open)
        Notice(tr(c, 'Read-only now. Messages are kept with the donation.', 'للقراءة فقط الآن. تُحفظ الرسائل مع التبرع.'), tone: Tone.mist)
      else
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _msg,
                maxLength: 1000,
                style: F.body(c),
                decoration: fieldDeco(hint: tr(c, 'Message', 'رسالة')).copyWith(counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: C.gold,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: tr(c, 'Send', 'إرسال'),
                icon: const Icon(Icons.send_rounded, color: C.white, size: 20),
                onPressed: () {
                  final t = _msg.text.trim();
                  if (t.isEmpty) return;
                  DonationsApi.sendMessage('donation-1', t); // TODO(backend)
                  setState(() {
                    _msgs = [..._msgs, (true, t, tr(c, 'Now', 'الآن'))];
                    _msg.clear();
                  });
                },
              ),
            ),
          ],
        ),
    ];
  }

  // ----- Arrangement (FR-DCC-02, 03, 04) ------------------------------------

  String _methodName(BuildContext c, int m) => switch (m) {
        0 => tr(c, 'Charity collects', 'الجمعية تستلم'),
        1 => tr(c, 'Donor delivers', 'المتبرع يوصل'),
        _ => tr(c, 'Other', 'أخرى'),
      };

  bool get _contactOk {
    final digits = normalizeDigits(_myPhone).replaceAll(RegExp(r'[^0-9]'), '');
    return _myName.trim().length >= 2 && digits.length >= 8 && digits.length <= 15;
  }

  List<Widget> _arrangement(BuildContext c) {
    final where = tr(c, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان');
    if (!_active || _hand == 3) {
      return [
        if (_arr == 2)
          KvList([
            (tr(c, 'Pickup', 'الاستلام'), _methodName(c, _method)),
            (tr(c, 'When', 'متى'), tr(c, 'Today · 6:30 PM', 'اليوم · 6:30 م')),
            (tr(c, 'Where', 'أين'), where),
          ]),
        Notice(tr(c, 'The pickup can’t be changed now.', 'لا يمكن تغيير الاستلام الآن.'), tone: Tone.mist),
      ];
    }
    if (_arr == 2 && !_changing) {
      return [
        KvList([
          (tr(c, 'Status', 'الحالة'), tr(c, 'Agreed', 'متفق عليه')),
          (tr(c, 'Pickup', 'الاستلام'), _methodName(c, _method)),
          (tr(c, 'When', 'متى'), tr(c, 'Today · 6:30 PM', 'اليوم · 6:30 م')),
          (tr(c, 'Where', 'أين'), where),
          (tr(c, 'Notes', 'ملاحظات'), tr(c, 'Small van, side door.', 'فان صغير، الباب الجانبي.')),
        ]),
        Notice(tr(c, 'Reminders 24 h and 2 h before.', 'تذكير قبل 24 ساعة وقبل ساعتين.'),
            tone: Tone.sky, icon: Icons.notifications_active_outlined),
        // Changes only while nothing was handed over yet (offer Matched).
        if (_hand == 0)
          Btn(tr(c, 'Propose a change', 'اقترح تعديلاً'),
              kind: BtnKind.outline, onTap: () => setState(() => _changing = true)),
      ];
    }
    if (_arr == 1 && !_changing) {
      return [
        Notice(tr(c, 'You proposed this. Waiting for $_other.', 'اقترحت هذا. بانتظار $_other.'), tone: Tone.sky),
        KvList([
          (tr(c, 'Pickup', 'الاستلام'), _methodName(c, _method)),
          (tr(c, 'When', 'متى'), _pDate == null ? tr(c, 'Today · 6:30 PM', 'اليوم · 6:30 م') : '${fmtDate(_pDate!)} · ${_pTime == null ? '' : fmtTime(_pTime!)}'),
          (tr(c, 'Where', 'أين'), where),
        ]),
        Btn(tr(c, 'Change my proposal', 'غيّر اقتراحي'), kind: BtnKind.outline, onTap: () => setState(() => _changing = true)),
      ];
    }
    if (_arr == 3 && !_changing) {
      return [
        Notice(tr(c, '$_other proposed this pickup.', 'اقترح $_other هذا الاستلام.'), tone: Tone.gold, icon: Icons.local_shipping_outlined),
        KvList([
          (tr(c, 'Pickup', 'الاستلام'), _methodName(c, 1)),
          (tr(c, 'When', 'متى'), tr(c, 'Tomorrow · 10:00 AM', 'غداً · 10:00 ص')),
          (tr(c, 'Where', 'أين'), tr(c, 'Tkiyet Um Ali, Al-Hashmi St', 'Tkiyet Um Ali، شارع الهاشمي')),
          (tr(c, 'Notes', 'ملاحظات'), tr(c, 'We’ll bring it in two crates.', 'سنحضرها في صندوقين.')),
        ]),
        if (!_contactOk)
          Notice(tr(c, 'Add your handoff contact first (Overview).', 'أضف جهة التسليم أولاً (نظرة).'), tone: Tone.alert),
        Btn(tr(c, 'Accept', 'قبول'), onTap: () async {
          if (!_contactOk) {
            setState(() => _tab = 0);
            return;
          }
          await DonationsApi.acceptArrangement('donation-1'); // TODO(backend)
          if (mounted) {
            setState(() {
              _arr = 2;
              _method = 1;
            });
          }
        }),
        BtnPair(
          Btn(tr(c, 'Say no', 'رفض'), kind: BtnKind.danger, onTap: () async {
            final r = await reasonSheet(c,
                title: tr(c, 'Say no to this pickup?', 'رفض هذا الاستلام؟'),
                body: tr(c, 'They’ll see your reason.', 'سيرون السبب.'),
                ok: tr(c, 'Say no', 'رفض'),
                required: false);
            if (r == null) return;
            await DonationsApi.rejectArrangement('donation-1', r); // TODO(backend)
            if (mounted) setState(() => _arr = 0);
          }),
          Btn(tr(c, 'Suggest another', 'اقترح غيره'), kind: BtnKind.outline, onTap: () => setState(() => _changing = true)),
        ),
      ];
    }
    // New proposal, counter-proposal or change (replaces the current one).
    final dateBad = _pDate == null;
    final timeBad = _pTime == null;
    return [
      if (_changing && _arr == 2)
        Notice(tr(c, 'The current pickup stays until they accept the new one.', 'يبقى الاستلام الحالي حتى يقبلوا الجديد.'),
            icon: Icons.info_outline_rounded),
      FieldTitle(tr(c, 'How', 'كيف'), need: Need.required),
      Choices(
        items: [_methodName(c, 0), _methodName(c, 1), _methodName(c, 2)],
        selected: {_method},
        onTap: (i) => setState(() => _method = i),
      ),
      DateField(
        need: Need.required,
        label: tr(c, 'Date', 'التاريخ'),
        initial: _pDate,
        // Food: not after the expiry date.
        last: _food ? DateTime(2026, 12, 3) : null,
        help: _food ? tr(c, 'Not after the expiry date (3 Dec)', 'ليس بعد تاريخ الانتهاء (3 ديسمبر)') : null,
        onPicked: (d) => setState(() => _pDate = d),
        error: _pTried && dateBad ? tr(c, 'Pick a date', 'اختر التاريخ') : null,
      ),
      TimeField(
        need: Need.required,
        label: tr(c, 'Time', 'الوقت'),
        initial: _pTime,
        onPicked: (t) => setState(() => _pTime = t),
        error: _pTried && timeBad ? tr(c, 'Pick a time', 'اختر الوقت') : null,
      ),
      Field(
        need: Need.required,
        label: tr(c, 'Location', 'الموقع'),
        initial: _method == 1 ? tr(c, 'Tkiyet Um Ali, Al-Hashmi St', 'Tkiyet Um Ali، شارع الهاشمي') : where,
        key: ValueKey(_method),
        maxLength: 200,
      ),
      Field(need: Need.optional, label: tr(c, 'Notes', 'ملاحظات'), hint: tr(c, 'Vehicle, access…', 'المركبة، المدخل…'), maxLines: 2, maxLength: 500),
      Btn(tr(c, 'Send proposal', 'أرسل الاقتراح'), onTap: () async {
        if (dateBad || timeBad) {
          setState(() => _pTried = true);
          return;
        }
        await DonationsApi.proposeArrangement('donation-1', {'method': _method}); // TODO(backend): date, time, location, notes
        if (!mounted) return;
        setState(() {
          _arr = 1;
          _changing = false;
        });
      }),
      if (_changing)
        Btn(tr(c, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => setState(() => _changing = false)),
    ];
  }
}

// ---------------------------------------------------------------------------
// Report a problem
// ---------------------------------------------------------------------------

class ReportScreen extends StatefulWidget {
  final String other;
  /// Called once the report is sent (one unresolved report per donation, FR-DCC-06).
  final VoidCallback? onSent;
  const ReportScreen({super.key, required this.other, this.onSent});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _type = 0;
  String _text = '';
  bool _tried = false;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AppPage(
        title: tr(context, 'Report a problem', 'الإبلاغ عن مشكلة'),
        children: [
          Done(tr(context, 'Report received', 'تم استلام البلاغ'),
              sub: tr(context, 'An administrator will review it.', 'سيراجعه المسؤول.')),
          Btn(tr(context, 'Back', 'رجوع'), onTap: () => Navigator.of(context).maybePop()),
        ],
      );
    }
    final bad = _text.trim().length < 10;
    return AppPage(
      title: tr(context, 'Report a problem', 'الإبلاغ عن مشكلة'),
      kicker: widget.other,
      children: [
        Choices(
          items: [
            tr(context, 'No-show', 'عدم الحضور'),
            tr(context, 'Item mismatch', 'عدم تطابق'),
            tr(context, 'Quality issue', 'مشكلة جودة'),
            tr(context, 'Conduct', 'سلوك'),
            tr(context, 'Other', 'أخرى'),
          ],
          selected: {_type},
          onTap: (i) => setState(() => _type = i),
        ),
        Field(need: Need.required, 
          label: tr(context, 'What happened?', 'ماذا حدث؟'),
          maxLines: 5,
          maxLength: 1000,
          onChanged: (v) => setState(() => _text = v),
          error: _tried && bad ? tr(context, 'At least 10 characters', '10 أحرف على الأقل') : null,
        ),
        Btn(tr(context, 'Send report', 'إرسال البلاغ'), onTap: () async {
          if (bad) {
            setState(() => _tried = true);
            return;
          }
          await DonationsApi.reportProblem('donation-1', '$_type', _text); // TODO(backend)
          widget.onSent?.call();
          if (mounted) setState(() => _sent = true);
        }),
      ],
    );
  }
}
