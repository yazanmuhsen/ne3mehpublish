import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../offers/offers_screens.dart';
import '../../core/backend.dart';
import 'admin_api.dart';
import 'admin_live.dart';

// Administrator screens linked from the Overview (FR-AM-01). Sample data
// until the backend is connected; each screen names its endpoint.

// ---------------------------------------------------------------------------
// Under Review donations (FR-THC-06)
// ---------------------------------------------------------------------------

class AdminUnderReviewScreen extends StatefulWidget {
  const AdminUnderReviewScreen({super.key});

  @override
  State<AdminUnderReviewScreen> createState() => _AdminUnderReviewScreenState();
}

class _AdminUnderReviewScreenState extends State<AdminUnderReviewScreen> {
  // (item, parties, why, age in days)
  final _items = const [
    ('Mujaddara · 3 boxes', 'Sahtain Restaurant → Tkiyet Um Ali', 'Charity said it did not happen', 6),
    ('Lentil soup · 12 litres', 'Green Basket Market → Dar Al-Hanan', 'No confirmation 48 h after pickup', 2),
  ];
  final Map<int, String> _done = {};

  Future<void> _act(int i, String kind) async {
    final (String, String) t = switch (kind) {
      'extend' => (tr(context, 'Give 48 more hours?', 'منح 48 ساعة إضافية؟'), tr(context, 'Extend', 'تمديد')),
      'complete' => (tr(context, 'Mark as completed?', 'تحديد كمكتمل؟'), tr(context, 'Complete', 'إكمال')),
      _ => (tr(context, 'Cancel as failed collection?', 'إلغاء كاستلام فاشل؟'), tr(context, 'Cancel', 'إلغاء')),
    };
    final r = await reasonSheet(context,
        title: t.$1,
        body: tr(context, 'Both organizations are told, with your reason.', 'يُبلَّغ الطرفان بالسبب.'),
        ok: t.$2,
        danger: kind == 'cancel');
    if (r == null) return;
    if (kind == 'extend') await AdminApi.extendReview('donation-$i', r); // TODO(backend)
    if (kind == 'complete') await AdminApi.completeDonation('donation-$i', r); // TODO(backend)
    if (kind == 'cancel') await AdminApi.cancelDonation('donation-$i', r); // TODO(backend)
    if (!mounted) return;
    setState(() => _done[i] = switch (kind) {
          'extend' => tr(context, 'Extended 48 h · reminder sent', 'مُدّد 48 ساعة · أُرسل تذكير'),
          'complete' => tr(context, 'Completed', 'مكتمل'),
          _ => tr(context, 'Cancelled · failed collection · quantity released', 'أُلغي · استلام فاشل · أُعيدت الكمية'),
        });
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveUnderReview();
    return AppPage(
      center: true,
      title: tr(context, 'Under review', 'قيد المراجعة'),
      children: [
        Text(tr(context, 'Oldest first. Over 5 days is marked red.', 'الأقدم أولاً. ما يزيد على 5 أيام بالأحمر.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        for (var i = 0; i < _items.length; i++)
          Panel(
            attention: _items[i].$4 > 5 && !_done.containsKey(i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(_items[i].$1, style: F.body(context, size: 15, w: FontWeight.w600))),
                Pill(tr(context, '${_items[i].$4} days', '${_items[i].$4} أيام'), tone: _items[i].$4 > 5 ? Tone.alert : Tone.gold),
              ]),
              Text(_items[i].$2, style: F.body(context, size: 12.5, color: C.muted)),
              const SizedBox(height: 4),
              Text(_items[i].$3, style: F.body(context, size: 13)),
              const SizedBox(height: 10),
              if (_done.containsKey(i))
                Notice(_done[i]!, tone: Tone.sky)
              else ...[
                BtnPair(
                  Btn(tr(context, 'Extend 48 h', 'تمديد 48 س'), kind: BtnKind.outline, onTap: () => _act(i, 'extend')),
                  Btn(tr(context, 'Completed', 'مكتمل'), onTap: () => _act(i, 'complete')),
                ),
                Btn(tr(context, 'Cancel · failed collection', 'إلغاء · استلام فاشل'), kind: BtnKind.danger, onTap: () => _act(i, 'cancel')),
              ],
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Monitoring for a period (FR-AM-05) and the platform overview (FR-ITR-03)
// ---------------------------------------------------------------------------

class AdminMonitoringScreen extends StatefulWidget {
  const AdminMonitoringScreen({super.key});

  @override
  State<AdminMonitoringScreen> createState() => _AdminMonitoringScreenState();
}

class _AdminMonitoringScreenState extends State<AdminMonitoringScreen> {
  int _period = 1; // week, month, year
  DateTime? _from, _to;
  bool _tried = false, _ready = false;

  bool get _datesBad => _from == null || _to == null || _to!.isBefore(_from!);

  Future<void> _report(String format) async {
    if (_datesBad) {
      setState(() => _tried = true);
      return;
    }
    await AdminApi.platformReport(format); // TODO(backend): pass From / To
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveMonitoring();
    final d = const [
      ['31', '4', '22', '15', '18', '14', '78'],
      ['112', '17', '96', '61', '70', '55', '79'],
      ['640', '120', '1,140', '805', '812', '700', '86'],
    ][_period];
    return AppPage(
      center: true,
      title: tr(context, 'Monitoring', 'المتابعة'),
      children: [
        Seg(
          items: [tr(context, 'Week', 'أسبوع'), tr(context, 'Month', 'شهر'), tr(context, 'Year', 'سنة')],
          index: _period,
          onChanged: (i) => setState(() => _period = i),
        ),
        Label(tr(context, 'This period', 'هذه الفترة')),
        KvList([
          (tr(context, 'Accounts active (logged in)', 'حسابات نشطة (سجّلت دخولاً)'), d[0]),
          (tr(context, 'New registrations', 'تسجيلات جديدة'), d[1]),
          (tr(context, 'Offers created', 'عروض جديدة'), d[2]),
          (tr(context, 'Requests created', 'طلبات جديدة'), d[3]),
          (tr(context, 'Donations confirmed', 'تبرعات مؤكدة'), d[4]),
          (tr(context, 'Donations completed', 'تبرعات مكتملة'), d[5]),
          (tr(context, 'Completion rate', 'نسبة الإنجاز'), '${d[6]}%'),
        ]),
        Label(tr(context, 'New registrations by category', 'التسجيلات حسب الفئة')),
        KvList([
          (tr(context, 'Business', 'شركة'), _period == 0 ? '2' : '8'),
          (tr(context, 'Charity', 'جمعية'), _period == 0 ? '1' : '5'),
          (tr(context, 'School / University', 'مدرسة / جامعة'), _period == 0 ? '1' : '3'),
          (tr(context, 'Independent volunteer', 'متطوع مستقل'), _period == 0 ? '0' : '1'),
        ]),
        Label(tr(context, 'Right now', 'الآن')),
        KvList([
          (tr(context, 'Businesses · approved / pending / suspended', 'الشركات · مقبولة / معلّقة / موقوفة'), '84 / 3 / 1'),
          (tr(context, 'Charities · approved / pending / suspended', 'الجمعيات · مقبولة / معلّقة / موقوفة'), '41 / 1 / 0'),
          (tr(context, 'Volunteer providers · approved / pending', 'مقدمو التطوع · مقبولة / معلّقة'), '19 / 1'),
          (tr(context, 'Offers available now', 'عروض متاحة الآن'), '37'),
          (tr(context, 'Active requests (open + matched)', 'طلبات نشطة (مفتوحة + مطابقة)'), '52'),
        ]),
        Text(tr(context, 'Completion rate = completed ÷ donations confirmed in the period.', 'نسبة الإنجاز = المكتملة ÷ التبرعات المؤكدة في الفترة.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        // Platform report for a start and end date (FR-ITR-04).
        Label(tr(context, 'Platform report', 'تقرير المنصة')),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'From', 'من'), onPicked: (d) => setState(() => _from = d))),
          const SizedBox(width: 10),
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'To', 'إلى'), onPicked: (d) => setState(() => _to = d))),
        ]),
        if (_tried && _datesBad)
          Text(tr(context, 'Pick a start and an end on or after it', 'اختر بداية ونهاية في يومها أو بعده'),
              style: F.body(context, size: 12, color: C.alert)),
        BtnPair(
          Btn('PDF', onTap: () => _report('PDF')),
          Btn('CSV', kind: BtnKind.outline, onTap: () => _report('CSV')),
        ),
        if (_ready) Notice(tr(context, 'Report ready to share.', 'التقرير جاهز للمشاركة.'), tone: Tone.sky, icon: Icons.ios_share_rounded),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Impact factors (FR-ITR-05): versioned, administrator-only
// ---------------------------------------------------------------------------

class AdminFactorsScreen extends StatefulWidget {
  const AdminFactorsScreen({super.key});

  @override
  State<AdminFactorsScreen> createState() => _AdminFactorsScreenState();
}

class _AdminFactorsScreenState extends State<AdminFactorsScreen> {
  bool _adding = false;
  int _cat = 0;
  String _name = '', _value = '', _source = '';
  DateTime? _from;
  bool _tried = false;
  final List<(String, String, String)> _added = [];

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveFactors();
    final v = double.tryParse(normalizeDigits(_value.trim()));
    final bad = _name.trim().isEmpty || v == null || v <= 0 || _source.trim().isEmpty || _from == null;
    return AppPage(
      center: true,
      title: tr(context, 'Impact factors', 'معاملات الأثر'),
      children: [
        Text(tr(context, 'The factor in effect on the completion date is used. Old versions are kept.',
                'يُستخدم المعامل الساري في تاريخ الاكتمال، وتُحفظ النسخ القديمة.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (final f in [
              (tr(context, 'kg per meal', 'كغ لكل وجبة'), '0.5 kg', tr(context, 'All food · seeded · since 1 Jan 2026', 'كل الطعام · افتراضي · منذ 1 يناير 2026')),
              (tr(context, 'Average weight per box', 'متوسط وزن الصندوق'), '2.0 kg', tr(context, 'Cooked food · since 1 Mar 2026', 'طعام مطبوخ · منذ 1 مارس 2026')),
              (tr(context, 'Average weight per piece', 'متوسط وزن القطعة'), '0.3 kg', tr(context, 'Packaged food · since 1 Mar 2026', 'طعام معلّب · منذ 1 مارس 2026')),
              ..._added,
            ])
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.$1, style: F.body(context, w: FontWeight.w600)),
                      Text(f.$3, style: F.body(context, size: 11.5, color: C.muted)),
                    ]),
                  ),
                  Text(f.$2, style: F.number(context, size: 16)),
                ]),
              ),
          ]),
        ),
        Text(tr(context, 'No CO₂ or waste factor is set yet, so those figures are not shown.', 'لم يُضبط بعد معامل لثاني أكسيد الكربون أو الهدر، لذا لا تظهر تلك الأرقام.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        if (!_adding)
          Btn(tr(context, 'Add a factor or new version', 'أضف معاملاً أو نسخة جديدة'),
              kind: BtnKind.outline, icon: Icons.add_rounded, onTap: () => setState(() => _adding = true))
        else ...[
          Field(
              need: Need.required,
              label: tr(context, 'Name', 'الاسم'),
              hint: tr(context, 'e.g. CO₂ avoided per kg', 'مثال: ثاني أكسيد الكربون لكل كغ'),
              onChanged: (t) => setState(() => _name = t),
              error: _tried && _name.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null),
          Field(
              need: Need.required,
              label: tr(context, 'Value (above 0)', 'القيمة (أكبر من 0)'),
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (t) => setState(() => _value = t),
              error: _tried && (v == null || v <= 0) ? tr(context, 'A number above 0', 'رقم أكبر من 0') : null),
          FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
          Choices(items: categories(context), selected: {_cat}, onTap: (i) => setState(() => _cat = i)),
          Field(
              need: Need.required,
              label: tr(context, 'Source', 'المصدر'),
              onChanged: (t) => setState(() => _source = t),
              error: _tried && _source.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null),
          DateField(
              need: Need.required,
              label: tr(context, 'In effect from', 'ساري من'),
              onPicked: (d) => setState(() => _from = d),
              error: _tried && _from == null ? tr(context, 'Pick a date', 'اختر التاريخ') : null),
          Btn(tr(context, 'Save', 'حفظ'), onTap: () async {
            if (bad) {
              setState(() => _tried = true);
              return;
            }
            await AdminApi.saveFactor({'name': _name, 'value': v, 'category': _cat, 'source': _source}); // TODO(backend)
            if (!mounted) return;
            setState(() {
              _added.add((_name.trim(), '$v', '${categories(context)[_cat]} · ${fmtDate(_from!)}'));
              _adding = false;
              _tried = false;
            });
          }),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tags (FR-OQST-01..07)
// ---------------------------------------------------------------------------

class AdminTagsScreen extends StatefulWidget {
  const AdminTagsScreen({super.key});

  @override
  State<AdminTagsScreen> createState() => _AdminTagsScreenState();
}

class _AdminTagsScreenState extends State<AdminTagsScreen> {
  int _schedule = 2; // daily, weekly, monthly
  final Map<int, bool> _decided = {};

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveTags();
    final qualityTags = [
      (tr(context, 'Verified', 'موثّق'), tr(context, 'Every approved account', 'كل حساب مقبول'), tr(context, 'Automatic', 'تلقائي')),
      (tr(context, 'Highly Rated', 'تقييم عالٍ'), tr(context, 'Average ≥ 4.5 and ≥ 5 reviews', 'متوسط ≥ 4.5 و ≥ 5 تقييمات'), tr(context, 'Automatic', 'تلقائي')),
      (tr(context, 'Premium', 'مميّز'), tr(context, 'Average ≥ 4.5, ≥ 10 reviews, ≥ 20 completed', 'متوسط ≥ 4.5، ≥ 10 تقييمات، ≥ 20 مكتملة'),
          tr(context, 'Recommended to you', 'يُقترح عليك')),
    ];
    final contribution = [
      (tr(context, 'Top Contributor', 'من أكبر المتبرعين'), tr(context, 'In the top 10 of the last quarter', 'ضمن أفضل 10 في الربع الماضي'), tr(context, 'Automatic', 'تلقائي')),
    ];
    Widget group(String title, List<(String, String, String)> tags) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Label(title),
            const SizedBox(height: 8),
            for (final t in tags)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  title: t.$1,
                  sub: t.$2,
                  pill: Pill(t.$3, tone: Tone.mist),
                  onTap: () => snack(context, tr(context, 'Edit criteria and mode', 'تعديل المعايير والوضع')), // TODO(backend): AdminApi.updateTag
                ),
              ),
          ],
        );
    return AppPage(
      center: true,
      title: tr(context, 'Tags', 'الوسوم'),
      children: [
        group(tr(context, 'Quality', 'الجودة'), qualityTags),
        group(tr(context, 'Contribution', 'المساهمة'), contribution),
        Label(tr(context, 'Premium recommendations', 'توصيات «مميّز»')),
        for (final r in const [(0, 'Sahtain Restaurant', '4.8 · 14 reviews · 31 completed'), (1, 'Green Basket Market', '4.6 · 11 reviews · 22 completed')])
          Panel(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.$2, style: F.body(context, w: FontWeight.w600)),
                  Text(r.$3, style: F.body(context, size: 12, color: C.muted)),
                ]),
              ),
              if (_decided.containsKey(r.$1))
                Pill(_decided[r.$1]! ? tr(context, 'Approved', 'تمت الموافقة') : tr(context, 'Declined', 'مرفوض'),
                    tone: _decided[r.$1]! ? Tone.sky : Tone.mist)
              else ...[
                TextButton(
                  onPressed: () async {
                    await AdminApi.decideTagRecommendation('rec-${r.$1}', false); // TODO(backend)
                    if (mounted) setState(() => _decided[r.$1] = false);
                  },
                  child: Text(tr(context, 'Decline', 'رفض'), style: F.body(context, size: 13, color: C.alert)),
                ),
                TextButton(
                  onPressed: () async {
                    await AdminApi.decideTagRecommendation('rec-${r.$1}', true); // TODO(backend)
                    if (mounted) setState(() => _decided[r.$1] = true);
                  },
                  child: Text(tr(context, 'Approve', 'موافقة'), style: F.body(context, size: 13, w: FontWeight.w600, color: C.goldInk)),
                ),
              ],
            ]),
          ),
        Label(tr(context, 'Reassess tags', 'إعادة تقييم الوسوم')),
        Seg(
          items: [tr(context, 'Daily', 'يومياً'), tr(context, 'Weekly', 'أسبوعياً'), tr(context, 'Monthly', 'شهرياً')],
          index: _schedule,
          onChanged: (i) {
            setState(() => _schedule = i);
            AdminApi.saveSettings({'tag_reassessment': ['DAILY', 'WEEKLY', 'MONTHLY'][i]}); // TODO(backend)
          },
        ),
        Text(tr(context, 'A revoked tag isn’t given back automatically until you re-enable it.',
                'الوسم المسحوب لا يُعاد تلقائياً حتى تعيد تفعيله.'),
            style: F.body(context, size: 11.5, color: C.muted)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// All matches, read-only (PFR-AIDM-05)
// ---------------------------------------------------------------------------

class AdminMatchesScreen extends StatefulWidget {
  const AdminMatchesScreen({super.key});

  @override
  State<AdminMatchesScreen> createState() => _AdminMatchesScreenState();
}

class _AdminMatchesScreenState extends State<AdminMatchesScreen> {
  int _filter = 0;
  int _open = -1;

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveMatches();
    // (offer → request, parties, status index, score, S source, AI reason)
    final all = [
      ("Za'atar manakeesh → Hot meals", 'Al-Reef Bakery · ${Demo.charity}', 1, '85', 'AI', 'Baked snack, not a hot meal.'),
      ('Croissants → Hot meals', 'Sahtain Restaurant · ${Demo.charity}', 2, '77', 'AI', 'Pastry, not a hot meal, but same category.'),
      ('Yogurt cups → Breakfast items', 'Al-Reef Bakery · ${Demo.charity}', 3, '88', 'FALLBACK', '—'),
      ('Pastries → Snacks', 'Green Basket Market · Dar Al-Hanan', 4, '52', 'CATEGORY_ONLY', '—'),
    ];
    final names = [
      tr(context, 'All', 'الكل'),
      tr(context, 'Waiting', 'بانتظار'),
      tr(context, 'One accepted', 'قبول طرف'),
      tr(context, 'Confirmed', 'مؤكدة'),
      tr(context, 'Closed', 'مغلقة'),
    ];
    final shown = all.where((m) => _filter == 0 || m.$3 == _filter).toList();
    return AppPage(
      center: true,
      title: tr(context, 'All matches', 'كل المطابقات'),
      children: [
        Text(tr(context, 'Read only. Administrators can’t accept, reject or cancel matches.', 'للاطلاع فقط. لا يقبل المسؤول المطابقات ولا يرفضها ولا يلغيها.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        Choices(items: names, selected: {_filter}, onTap: (i) => setState(() => _filter = i)),
        TextField(
          style: F.body(context),
          decoration: fieldDeco(
              hint: tr(context, 'Account, offer or request', 'حساب أو عرض أو طلب'),
              suffix: const Icon(Icons.search_rounded, color: C.goldInk)),
        ),
        for (var i = 0; i < shown.length; i++)
          Panel(
            onTap: () => setState(() => _open = _open == i ? -1 : i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(shown[i].$1, style: F.body(context, w: FontWeight.w600))),
                Text(shown[i].$4, style: F.number(context, size: 18, color: C.gold)),
              ]),
              Text('${shown[i].$2} · ${names[shown[i].$3]}', style: F.body(context, size: 12, color: C.muted)),
              if (_open == i) ...[
                const SizedBox(height: 8),
                KvList([
                  (tr(context, 'Same-item check', 'فحص النوع'), shown[i].$5),
                  (tr(context, 'AI reason', 'سبب الذكاء الاصطناعي'), shown[i].$6),
                  (tr(context, 'Weights used', 'الأوزان المستخدمة'), '30 / 20 / 20 / 15 / 15'),
                  (tr(context, 'Minimum score', 'أدنى درجة'), '50'),
                  (tr(context, 'Addresses', 'العناوين'), tr(context, 'Jabal Amman → Al-Hashmi', 'جبل عمّان ← الهاشمي')),
                ]),
              ],
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Action log, filterable, append-only (FR-AM-04)
// ---------------------------------------------------------------------------

class AdminLogScreen extends StatefulWidget {
  const AdminLogScreen({super.key});

  @override
  State<AdminLogScreen> createState() => _AdminLogScreenState();
}

class _AdminLogScreenState extends State<AdminLogScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveLog();
    // (kind, action, target, admin, reason, time)
    final all = [
      (1, tr(context, 'Approved registration', 'موافقة على تسجيل'), 'Sahtain Restaurant', 'Admin · Sara', '—', '10 min'),
      (2, tr(context, 'Resolved report', 'حل بلاغ'), '#NE-1031', 'Admin · Fadi', tr(context, 'Both sides agreed', 'اتفق الطرفان'), '1 h'),
      (3, tr(context, 'Changed settings', 'تعديل الإعدادات'), tr(context, 'Min score 50 → 55', 'أدنى درجة 50 ← 55'), 'Admin · Sara', '—', '3 h'),
      (1, tr(context, 'Suspended account', 'إيقاف حساب'), 'Olive Tree Café', 'Admin · Fadi', tr(context, 'Repeated no-shows', 'تكرار عدم الحضور'), '12 Nov'),
      (2, tr(context, 'Removed review', 'حذف تقييم'), 'Dar Al-Hanan → Al-Reef Bakery', 'Admin · Sara', tr(context, 'Offensive words', 'ألفاظ مسيئة'), '10 Nov'),
    ];
    final shown = all.where((a) => _filter == 0 || a.$1 == _filter).toList();
    return AppPage(
      center: true,
      title: tr(context, 'Action log', 'سجل الإجراءات'),
      children: [
        Choices(
          items: [tr(context, 'All', 'الكل'), tr(context, 'Accounts', 'الحسابات'), tr(context, 'Reports', 'البلاغات'), tr(context, 'Settings', 'الإعدادات')],
          selected: {_filter},
          onTap: (i) => setState(() => _filter = i),
        ),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            for (final a in shown)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.$2, style: F.body(context, w: FontWeight.w600)),
                      Text('${a.$3} · ${a.$4}', style: F.body(context, size: 12, color: C.muted)),
                      if (a.$5 != '—') Text(tr(context, 'Reason: ${a.$5}', 'السبب: ${a.$5}'), style: F.body(context, size: 12, color: C.muted)),
                    ]),
                  ),
                  Text(a.$6, style: F.body(context, size: 11.5, color: C.muted)),
                ]),
              ),
          ]),
        ),
        Text(tr(context, 'Every administrator action is logged and can’t be changed or deleted.', 'كل إجراء للمسؤول مسجّل ولا يمكن تعديله أو حذفه.'),
            textAlign: TextAlign.center, style: F.body(context, size: 11.5, color: C.muted)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// All records, read-only: offers (not drafts), requests, donations and
// volunteering (PFR-DCM-01, PFR-CNM-01, FR-DHT-05, FR-USVR-11)
// ---------------------------------------------------------------------------

class AdminRecordsScreen extends StatefulWidget {
  const AdminRecordsScreen({super.key});

  @override
  State<AdminRecordsScreen> createState() => _AdminRecordsScreenState();
}

class _AdminRecordsScreenState extends State<AdminRecordsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveRecords();
    // (title, detail, status, tone)
    final lists = <List<(String, String, String, Tone)>>[
      [
        ("Za'atar manakeesh · 3 boxes", 'Al-Reef Bakery', tr(context, 'Available', 'متاح'), Tone.sky),
        ('Yogurt cups · 40 pieces', 'Al-Reef Bakery', tr(context, 'Collected', 'تم الاستلام'), Tone.gold),
        ('Cake slices · 6 boxes', 'Al-Reef Bakery', tr(context, 'Expired', 'منتهي'), Tone.mist),
      ],
      [
        ('Hot meals · 5 boxes', Demo.charity, tr(context, 'Open · 3 matched', 'مفتوح · 3 مطابَقة'), Tone.sky),
        ('Breakfast items · 65 pieces', Demo.charity, tr(context, 'Matched', 'مطابَق'), Tone.gold),
        ('Blankets · 40 pieces', Demo.charity, tr(context, 'Expired', 'منتهي'), Tone.mist),
      ],
      [
        ('Yogurt cups · 40', 'Al-Reef Bakery → ${Demo.charity}', tr(context, 'Active', 'نشط'), Tone.gold),
        ('Mujaddara · 3', 'Sahtain Restaurant → ${Demo.charity}', tr(context, 'Under review', 'قيد المراجعة'), Tone.alert),
        ('Rice bags · 20 kg', 'Green Basket Market → ${Demo.charity}', tr(context, 'Completed', 'مكتمل'), Tone.green),
      ],
      [
        (tr(context, 'Food box packing', 'تعبئة صناديق الطعام'), '${Demo.charity} · 12 / 20', tr(context, 'Open', 'مفتوحة'), Tone.sky),
        (tr(context, 'Kitchen help', 'مساعدة في المطبخ'), '${Demo.charity} · 10 / 10', tr(context, 'Filled', 'مكتملة العدد'), Tone.gold),
        (tr(context, 'Clothing sort', 'فرز الملابس'), '${Demo.charity} · 14 attended', tr(context, 'Completed', 'منجزة'), Tone.green),
      ],
    ];
    return AppPage(
      center: true,
      title: tr(context, 'All records', 'كل السجلات'),
      children: [
        Seg(
          items: [tr(context, 'Offers', 'العروض'), tr(context, 'Requests', 'الطلبات'), tr(context, 'Donations', 'التبرعات'), tr(context, 'Volunteering', 'التطوع')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        Text(tr(context, 'Read only. Newest first. Drafts are private to their owner.', 'للاطلاع فقط. الأحدث أولاً. المسودات خاصة بأصحابها.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        // TODO(backend): GET /admin/offers · /admin/requests · /admin/donations · /admin/opportunities
        for (final r in lists[_tab]) RowCard(title: r.$1, sub: r.$2, pill: Pill(r.$3, tone: r.$4)),
      ],
    );
  }
}
