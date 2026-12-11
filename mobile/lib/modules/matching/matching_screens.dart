import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/profile_screens.dart';
import '../donations/donations_screens.dart';
import 'matching_api.dart';

// ---------------------------------------------------------------------------
// Proposal detail
// ---------------------------------------------------------------------------

/// Which state a proposed match opens in.
enum MatchStart { reply, accepted, ended }

class MatchDetailScreen extends StatefulWidget {
  final bool donor;
  final MatchStart start;
  final String? item; // sample data; null = the default sample
  final String? org;
  final String? endedLabel; // Expired / Rejected / Cancelled
  final String? score;
  const MatchDetailScreen({
    super.key,
    required this.donor,
    this.start = MatchStart.reply,
    this.item,
    this.org,
    this.endedLabel,
    this.score,
  });

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  // 0 needs your reply, 1 you accepted (their turn), 2 confirmed, 3 rejected by you, 4 ended
  late int _st = switch (widget.start) {
    MatchStart.reply => 0,
    MatchStart.accepted => 1,
    MatchStart.ended => 4,
  };
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _accept() async {
    final ok = await confirmSheet(context,
        title: tr(context, 'Accept?', 'قبول؟'),
        body: tr(context, 'You can’t withdraw an acceptance.', 'لا يمكن سحب القبول.'),
        ok: tr(context, 'Accept', 'قبول'));
    if (!ok) return;
    final r = await MatchingApi.accept('match-1'); // TODO(backend)
    if (!mounted) return;
    if (r == MatchState.confirmed) {
      setState(() => _st = 2);
      return;
    }
    setState(() => _st = 1);
    // TODO(backend): remove this timer; the other side's answer arrives as a notification.
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _st = 2);
    });
  }

  Future<void> _reject() async {
    // Optional reason (≤ 500), shown to the other side (FR-AIDM-06).
    final r = await reasonSheet(context,
        title: tr(context, 'Reject this match?', 'رفض هذه المطابقة؟'),
        body: tr(context, 'This pair won’t be suggested again. They’ll see your reason.', 'لن يُقترح هذا الثنائي مجدداً، وسيرون السبب.'),
        ok: tr(context, 'Reject', 'رفض'),
        required: false);
    if (r == null) return;
    await MatchingApi.reject('match-1', r); // TODO(backend)
    if (mounted) setState(() => _st = 3);
  }

  @override
  Widget build(BuildContext context) {
    final donor = widget.donor;
    final other = widget.org ?? (donor ? 'Tkiyet Um Ali' : 'Al-Reef Bakery');
    final item = widget.item ?? "Za'atar manakeesh · 3 boxes";
    final initials = other.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();
    final ended = widget.endedLabel ?? tr(context, 'Expired', 'انتهت');
    final endedWhy = ended == tr(context, 'Rejected', 'مرفوضة')
        ? tr(context, 'One side said no. This pair won’t be suggested again.', 'رفض أحد الطرفين. لن يُقترح هذا الثنائي مجدداً.')
        : ended == tr(context, 'Cancelled', 'ملغاة')
            ? tr(context, 'Cancelled because the offer or request changed or closed.', 'أُلغيت لأن العرض أو الطلب تغيّر أو أُغلق.')
            : tr(context, 'Nobody answered in time, so this match ended.', 'لم يردّ أحد في الوقت المحدد، فانتهت المطابقة.');
    // Sample breakdowns that add up to each sample score.
    // (same item S, quantity Q, distance L) out of (30, 20, 20); time overlap
    // and urgency (High) are 15/15 in every sample (FR-AIDM-03).
    final score = widget.score ?? '85';
    final b = switch (score) {
      '75' => (15, 20, 10),
      '77' => (15, 20, 12),
      '58' => (15, 6, 7),
      '71' => (30, 4, 7),
      '52' => (15, 4, 3),
      _ => (15, 20, 20),
    };
    final km = switch (score) { '75' => 30, '77' => 26, '58' => 36, '71' => 36, '52' => 44, _ => 3 };
    final sameType = b.$1 == 30;
    final covers = b.$2 == 20;
    final parts = [
      (tr(context, 'Same item', 'نفس النوع'), b.$1, 30),
      (tr(context, 'Quantity', 'الكمية'), b.$2, 20),
      (tr(context, 'Distance', 'المسافة'), b.$3, 20),
      (tr(context, 'Time overlap', 'تداخل الوقت'), 15, 15),
      (tr(context, 'Urgency', 'الاستعجال'), 15, 15),
    ];
    final Widget statusPill = switch (_st) {
      0 => Notice(
          tr(context, 'Your reply is needed within 5 h. After that, this match expires.',
              'يلزم ردك خلال 5 ساعات، وبعدها تنتهي هذه المطابقة.'),
          tone: Tone.alert,
          icon: Icons.timer_outlined,
        ),
      1 => Text(tr(context, 'You accepted · waiting for $other to accept', 'قبلتَ · بانتظار قبول $other'),
          style: F.body(context, size: 12, color: C.muted)),
      2 => Pill(tr(context, 'Confirmed', 'مؤكدة'), tone: Tone.navy),
      3 => Pill(tr(context, 'Rejected', 'مرفوضة'), tone: Tone.mist),
      _ => Pill(ended, tone: Tone.mist),
    };
    return AppPage(
      title: tr(context, 'Proposed match', 'مطابقة مقترحة'),
      kicker: item,
      children: [
        if (_st == 0) statusPill else Align(alignment: AlignmentDirectional.centerStart, child: statusPill),
        Panel(
          onTap: () => go(context, PublicProfileScreen(role: donor ? Role.charity : Role.donor)),
          child: Row(
            children: [
              donor && (widget.org == null || widget.org == 'Tkiyet Um Ali')
                  ? const LogoRing(size: 52, charityLogo: true)
                  : LogoRing(size: 52, initials: initials),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(other, style: F.body(context, size: 15, w: FontWeight.w600)),
                    Text('★ 4.8 · ~$km ${tr(context, 'km', 'كم')}', style: F.body(context, size: 12.5, color: C.muted)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 4, runSpacing: 4, children: tagPills(context, ['Verified', 'Highly Rated'])),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.line2),
            ],
          ),
        ),
        // Score
        Panel(
          attention: _st == 0,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(context, 'Match score', 'درجة التطابق'),
                  style: F.body(context, size: 12, color: C.muted)),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(score, style: F.number(context, size: 48, color: C.gold)),
                  const SizedBox(width: 4),
                  Text('/ 100', style: F.body(context, size: 14, color: C.muted)),
                  const SizedBox(width: 12),
                  Text(quality(context, score),
                      style: F.body(context, size: 14, w: FontWeight.w600, color: C.goldInk)),
                ],
              ),
              const SizedBox(height: 10),
              Text(tr(context, 'Why the AI suggested this', 'لماذا اقترحه الذكاء الاصطناعي'),
                  style: F.body(context, size: 12, color: C.muted)),
              const SizedBox(height: 4),
              Text(
                tr(
                    context,
                    '${sameType ? 'Same item' : 'Not the same item, but the same category'}, ~$km km away, the pickup times overlap, and it is urgent. ${covers ? 'It covers everything still needed.' : 'It covers only part of the need.'}',
                    '${sameType ? 'نفس النوع' : 'ليس نفس النوع لكن من الفئة نفسها'}، على بعد ~$km كم، وأوقات الاستلام تتداخل، والحاجة عاجلة. ${covers ? 'يغطي كل ما تبقى.' : 'يغطي جزءاً من الحاجة فقط.'}'),
                style: F.body(context, size: 13.5, color: C.navy),
              ),
              const SizedBox(height: 14),
              Text(tr(context, 'How the score adds up', 'كيف تُحسب الدرجة'),
                  style: F.body(context, size: 12, color: C.muted)),
              const SizedBox(height: 4),
              for (final p in parts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text(p.$1, style: F.body(context, size: 12, color: C.navy)),
                      ),
                      Expanded(child: Bar(p.$2 / p.$3, back: C.mist)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 40,
                        child: Text('${p.$2}/${p.$3}',
                            textAlign: TextAlign.end,
                            style: F.body(context, size: 12, w: FontWeight.w600, color: C.navy)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              if (covers)
                Pill(tr(context, 'Covers the 2 boxes still needed', 'يغطي الصندوقين المتبقيين'), tone: Tone.gold),
            ],
          ),
        ),
        Label(donor ? tr(context, 'Their request', 'طلبهم') : tr(context, 'Their offer', 'عرضهم')),
        KvList(donor
            ? [
                (tr(context, 'Item', 'العنصر'), tr(context, 'Hot meals', 'وجبات ساخنة')),
                (tr(context, 'Needs', 'يحتاجون'), tr(context, 'Cooked food · 2 of 5 boxes still needed', 'طعام مطبوخ · بقي 2 من 5 صناديق')),
                (tr(context, 'Urgency', 'الاستعجال'), tr(context, 'High', 'عالٍ')),
                (tr(context, 'Needed by', 'مطلوب قبل'), tr(context, 'Today', 'اليوم')),
                (tr(context, 'Handling', 'التعامل'), tr(context, 'Sealed', 'مغلق')),
                (tr(context, 'Times', 'الأوقات'), tr(context, 'Today · 5–8 PM', 'اليوم · 5–8 م')),
              ]
            : [
                (tr(context, 'Offer', 'العرض'), widget.item ?? tr(context, "Za'atar manakeesh · 3 boxes", 'مناقيش زعتر · 3 صناديق')),
                (tr(context, 'Expires', 'ينتهي'), tr(context, 'Today', 'اليوم')),
                (tr(context, 'Handling', 'التعامل'), tr(context, 'Sealed · fits a car', 'مغلق · يتسع في سيارة')),
                (tr(context, 'Times', 'الأوقات'), tr(context, 'Today · 6–8 PM', 'اليوم · 6–8 م')),
              ]),
        if (_st < 2)
          Notice(tr(context, 'Address and contact shared after both accept.', 'يظهر العنوان والتواصل بعد قبول الطرفين.'),
              tone: Tone.mist, icon: Icons.lock_outline_rounded),
        if (_st == 0) ...[
          BtnPair(
            Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: _reject),
            Btn(tr(context, 'Accept', 'قبول'), onTap: _accept),
          ),
          Text(tr(context, 'Closes in 5 hours', 'تنتهي خلال 5 ساعات'),
              textAlign: TextAlign.center, style: F.body(context, size: 12, color: C.muted)),
        ],

        if (_st == 2) ...[
          Done(tr(context, 'Match confirmed', 'تم تأكيد المطابقة'),
              sub: tr(context, '3 counted · 2 still needed', '3 محسوبة · بقي 2'), dark: true),
          KvList([
            (tr(context, 'Address', 'العنوان'),
                donor ? tr(context, 'Tkiyet Um Ali, Al-Hashmi St', 'Tkiyet Um Ali، شارع الهاشمي') : tr(context, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان')),
            (tr(context, 'Contact', 'التواصل'), donor ? 'Huda Khalil · +962 79 555 0199' : 'Omar Nasser · +962 79 555 0111'),
          ]),
          Btn(tr(context, 'Open donation', 'فتح التبرع'),
              onTap: () => go(context, DonationScreen(donor: donor, item: item.split(' · ').first, other: other))),
        ],
        if (_st == 3) Notice(tr(context, 'Rejected.', 'تم الرفض.'), tone: Tone.mist),
        if (_st == 4) Notice(endedWhy, tone: Tone.mist, icon: Icons.history_rounded),
      ],
    );
  }
}
