import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/live_widgets.dart';
import '../../core/pickers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../donations/donations_screens.dart';
import 'offers_api.dart';

/// The 9 fixed categories (first three are food).
List<String> categories(BuildContext c) => [
      tr(c, 'Cooked food', 'طعام مطبوخ'),
      tr(c, 'Packaged food', 'طعام معلّب'),
      tr(c, 'Fresh produce', 'خضار وفواكه'),
      tr(c, 'Clothing', 'ملابس'),
      tr(c, 'Cleaning supplies', 'مواد تنظيف'),
      tr(c, 'Furniture', 'أثاث'),
      tr(c, 'School supplies', 'لوازم مدرسية'),
      tr(c, 'Hygiene products', 'منتجات نظافة شخصية'),
      tr(c, 'Other', 'أخرى'),
    ];

List<String> units(BuildContext c) => [
      tr(c, 'kg', 'كغ'),
      tr(c, 'pieces', 'قطع'),
      tr(c, 'boxes', 'صناديق'),
      tr(c, 'litres', 'لتر'),
    ];

/// A small "Suggested by AI" tag.
Widget aiTag(BuildContext c) =>
    Pill(tr(c, 'Suggested by AI', 'اقتراح الذكاء الاصطناعي'), tone: Tone.gold, icon: Icons.auto_awesome_rounded);

// ---------------------------------------------------------------------------
// Drafts and AI descriptions that need a look (shown under step 1 "Posted"
// in the business Offers tab, see donations_screens.dart)
// ---------------------------------------------------------------------------

List<Widget> offerDraftsAndAttention(BuildContext context,
        {List<Map<String, dynamic>>? drafts, List<Map<String, dynamic>>? attention}) =>
    drafts != null ? _liveDraftsAndAttention(context, drafts, attention ?? const []) : _sampleDraftsAndAttention(context);

String _preview(Map e) => '"${e['description_preview'] ?? ''}"';

List<Widget> _liveDraftsAndAttention(BuildContext context, List<Map<String, dynamic>> drafts, List<Map<String, dynamic>> all) {
  final attention = [for (final e in all) if (e['status'] != 'COMPLETED') e];
  return [
    if (drafts.isNotEmpty) Label(tr(context, 'Drafts · ${drafts.length}', 'مسودات · ${drafts.length}')),
    for (final d in drafts)
      RowCard(
        title: '${d['item_name'] ?? tr(context, 'Unnamed item', 'عنصر بلا اسم')}',
        note: d['incomplete'] == true ? tr(context, 'Needs details', 'تحتاج تفاصيل') : tr(context, 'Ready to publish', 'جاهزة للنشر'),
        pill: Pill(tr(context, 'Draft', 'مسودة'), tone: Tone.gold),
        onTap: () => go(context, DraftScreen(id: '${d['id']}')),
      ),
    if (attention.isNotEmpty) Label(tr(context, 'Needs attention · ${attention.length}', 'تحتاج انتباهك · ${attention.length}')),
    for (final e in attention)
      if (e['status'] == 'PROCESSING')
        RowCard(title: _preview(e), pill: Pill(tr(context, 'Processing', 'قيد المعالجة'), tone: Tone.sky))
      else if (e['status'] == 'FAILED')
        Panel(
          attention: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Text(_preview(e), style: F.body(context, w: FontWeight.w600))),
                Pill(tr(context, 'Failed', 'فشل'), tone: Tone.alert),
              ]),
              const SizedBox(height: 12),
              BtnPair(
                Btn(tr(context, 'Try again', 'أعد المحاولة'), onTap: () async {
                  if (!await attempt(context, () => OffersApi.retryExtraction('${e['id']}'))) return;
                  if (context.mounted) go(context, DescribeScreen(id: '${e['id']}'));
                }),
                Btn(tr(context, 'Form', 'النموذج'), kind: BtnKind.outline, onTap: () => go(context, const OfferFormScreen())),
              ),
              Center(
                child: TextButton(
                  onPressed: () => attempt(context, () => OffersApi.discardExtraction('${e['id']}')),
                  child: Text(tr(context, 'Discard', 'حذف'), style: F.body(context, size: 12, color: C.alert)),
                ),
              ),
            ],
          ),
        )
      else
        Panel(
          child: Row(children: [
            Expanded(child: Text(_preview(e), style: F.body(context, w: FontWeight.w600))),
            Pill(tr(context, 'No items', 'لا عناصر'), tone: Tone.mist),
            TextButton(
              onPressed: () async {
                if (!await attempt(context, () => OffersApi.discardExtraction('${e['id']}'))) return;
                if (context.mounted) snack(context, tr(context, 'Discarded', 'تم الحذف'));
              },
              child: Text(tr(context, 'Discard', 'حذف'), style: F.body(context, size: 12, color: C.alert)),
            ),
          ]),
        ),
  ];
}

List<Widget> _sampleDraftsAndAttention(BuildContext context) => [
      Label(tr(context, 'Drafts · 2', 'مسودات · 2')),
      RowCard(
        title: 'Arabic bread',
        note: tr(context, '2 questions', 'سؤالان'),
        pill: Pill(tr(context, 'Draft', 'مسودة'), tone: Tone.gold),
        onTap: () => go(context, const DraftScreen()),
      ),
      RowCard(
        title: 'Croissants',
        note: tr(context, '1 question', 'سؤال واحد'),
        pill: Pill(tr(context, 'Draft', 'مسودة'), tone: Tone.gold),
        onTap: () => go(context, const DraftScreen(ready: true)),
      ),
      Label(tr(context, 'Needs attention · 3', 'تحتاج انتباهك · 3')),
      RowCard(
        title: '"Leftover juice…"',
        pill: Pill(tr(context, 'Processing', 'قيد المعالجة'), tone: Tone.sky),
      ),
      Panel(
        attention: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text('"Bags of clothes…"', style: F.body(context, w: FontWeight.w600))),
              Pill(tr(context, 'Failed', 'فشل'), tone: Tone.alert),
            ]),
            const SizedBox(height: 12),
            BtnPair(
              Btn(tr(context, 'Try again', 'أعد المحاولة'), onTap: () {
                OffersApi.retryExtraction('extraction-1'); // TODO(backend)
                go(context, const DescribeScreen());
              }),
              Btn(tr(context, 'Form', 'النموذج'), kind: BtnKind.outline, onTap: () => go(context, const OfferFormScreen())),
            ),
          ],
        ),
      ),
      Panel(
        child: Row(children: [
          Expanded(child: Text('"Thank you…"', style: F.body(context, w: FontWeight.w600))),
          Pill(tr(context, 'No items', 'لا عناصر'), tone: Tone.mist),
          TextButton(
            onPressed: () async {
              await OffersApi.discardExtraction('extraction-1'); // TODO(backend)
              if (context.mounted) snack(context, tr(context, 'Discarded', 'تم الحذف'));
            },
            child: Text(tr(context, 'Discard', 'حذف'), style: F.body(context, size: 12, color: C.alert)),
          ),
        ]),
      ),
    ];

// ---------------------------------------------------------------------------
// Describe with AI
// ---------------------------------------------------------------------------

class DescribeScreen extends StatefulWidget {
  /// Live: an extraction already sent (after "Try again"); the page waits for it.
  final String? id;
  const DescribeScreen({super.key, this.id});

  @override
  State<DescribeScreen> createState() => _DescribeScreenState();
}

class _DescribeScreenState extends State<DescribeScreen> {
  final _ctl = TextEditingController();
  late int _step = widget.id != null ? 1 : 0; // 0 write, 1 processing, 2 ready, 3 no items, 4 failed
  bool _tried = false;
  Timer? _timer;
  String? _id;
  List<Map> _drafts = const [];

  @override
  void initState() {
    super.initState();
    if (widget.id != null) {
      _id = widget.id;
      _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    }
  }

  /// Live: asks until the extraction has finished (the worker does it).
  Future<void> _poll() async {
    if (_id == null) return;
    try {
      final r = await OffersApi.extraction(_id!);
      final status = (r['extraction'] as Map)['status'];
      if (status == 'PROCESSING' || !mounted) return;
      _timer?.cancel();
      setState(() {
        _drafts = (r['drafts'] as List? ?? const []).cast<Map>();
        _step = switch (status) { 'COMPLETED' => 2, 'NO_ITEMS' => 3, _ => 4 };
      });
    } on ApiError {
      // keep waiting; the next round asks again
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _send() {
    if (_ctl.text.trim().isEmpty) {
      setState(() => _tried = true);
      return;
    }
    if (Backend.live) {
      _start();
      return;
    }
    setState(() => _step = 1);
    // Demo: the timer below only fakes the wait.
    OffersApi.startExtraction(_ctl.text.trim());
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _step = 2);
    });
  }

  Future<void> _start() async {
    if (!await attempt(context, () async => _id = await OffersApi.startExtraction(_ctl.text.trim()))) return;
    if (!mounted) return;
    setState(() => _step = 1);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  /// Example phrases; tapping one adds it to the description.
  List<String> _examples(BuildContext c) => [
        tr(c, '20 manakeesh', '20 منقوشة'),
        tr(c, '5 kg rice', '5 كغ أرز'),
        tr(c, '10 hummus trays', '10 صواني حمص'),
        tr(c, '15 winter jackets', '15 جاكيت شتوي'),
      ];

  void _add(String t) {
    final cur = _ctl.text.trim();
    _ctl.text = cur.isEmpty ? t : '$cur, $t';
    _ctl.selection = TextSelection.collapsed(offset: _ctl.text.length);
    setState(() => _tried = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      center: true,
      title: tr(context, 'New offer', 'عرض جديد'),
      children: [
        if (_step == 0) ...[
          const NewOfferTabs(index: 0),
          Column(children: [
            const Icon(Icons.auto_awesome_rounded, color: C.gold, size: 26),
            const SizedBox(height: 6),
            Text(tr(context, 'Describe it, the AI fills the form', 'صِفه، والذكاء الاصطناعي يملأ النموذج'),
                textAlign: TextAlign.center, style: F.body(context, size: 13.5, color: C.muted)),
          ]),
          Panel(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(tr(context, 'What do you have today?', 'ماذا لديك اليوم؟'),
                        style: F.display(context, size: 22)),
                  ),
                  Text(needText(context, Need.required), style: F.body(context, size: 11.5, color: C.goldInk)),
                ]),
                TextField(
                  controller: _ctl,
                  maxLines: 6,
                  minLines: 4,
                  maxLength: 1000,
                  style: F.body(context, size: 15),
                  onChanged: (_) => setState(() => _tried = false),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: tr(context, '60 loaves of bread, 2 boxes of croissants…', '60 رغيف خبز، صندوقا كرواسون…'),
                    hintStyle: F.body(context, size: 14, color: C.muted),
                  ),
                ),
              ],
            ),
          ),
          if (_tried && _ctl.text.trim().isEmpty)
            Text(tr(context, 'Write what you have first', 'اكتب ما لديك أولاً'),
                style: F.body(context, size: 12.5, color: C.alert)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final e in _examples(context))
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 16, color: C.goldInk),
                  label: Text(e, style: F.body(context, size: 12.5, color: C.navy)),
                  backgroundColor: C.goldSoft,
                  side: const BorderSide(color: C.goldLine),
                  shape: const StadiumBorder(),
                  onPressed: () => _add(e),
                ),
            ],
          ),
          Material(
            color: C.gold,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _send,
              child: SizedBox(
                height: 54,
                child: Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.auto_awesome_rounded, color: C.white, size: 18),
                    const SizedBox(width: 8),
                    Text(tr(context, 'Create drafts', 'أنشئ المسودات'), style: F.button(context, color: C.white)),
                  ]),
                ),
              ),
            ),
          ),
          Text(tr(context, 'Nothing is published until you confirm.', 'لا يُنشر شيء قبل تأكيدك.'),
              textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        ],
        if (_step == 1) ...[
          const SizedBox(height: 50),
          const Center(child: _Glow()),
          Text(tr(context, 'Reading your description…', 'نقرأ وصفك…'),
              textAlign: TextAlign.center, style: F.display(context, size: 28)),
          Text(tr(context, 'You can close the app. We\'ll let you know when the drafts are ready.',
                  'يمكنك إغلاق التطبيق، وسنخبرك حين تجهز المسودات.'),
              textAlign: TextAlign.center, style: F.body(context, color: C.muted)),
        ],
        if (_step == 3) ...[
          const SizedBox(height: 30),
          EmptyBox(tr(context, 'We found no items to donate in your description.', 'لم نجد في وصفك عناصر للتبرع.')),
          Btn(tr(context, 'Write it again', 'اكتبه من جديد'), onTap: () => setState(() => _step = 0)),
          Btn(tr(context, 'Fill the form', 'املأ النموذج'),
              kind: BtnKind.outline,
              onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OfferFormScreen()))),
        ],
        if (_step == 4) ...[
          const SizedBox(height: 30),
          Notice(tr(context, 'The AI could not read this description. Your text is saved.', 'تعذّر على الذكاء الاصطناعي قراءة هذا الوصف. نصك محفوظ.'),
              tone: Tone.alert, icon: Icons.error_outline_rounded),
          Btn(tr(context, 'Try again', 'أعد المحاولة'), onTap: () async {
            if (!await attempt(context, () => OffersApi.retryExtraction(_id!))) return;
            if (!mounted) return;
            setState(() => _step = 1);
            _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
          }),
          Btn(tr(context, 'Fill the form', 'املأ النموذج'),
              kind: BtnKind.outline,
              onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OfferFormScreen()))),
        ],
        if (_step == 2 && Backend.live) ...[
          Done(
              _drafts.length == 1
                  ? tr(context, '1 draft ready', 'مسودة واحدة جاهزة')
                  : tr(context, '${_drafts.length} drafts ready', '${_drafts.length} مسودات جاهزة'),
              sub: tr(context, 'Check each one, then publish. Up to 10 drafts come from one description.',
                  'راجع كل واحدة، ثم انشرها. تنتج كل وصف حتى 10 مسودات.')),
          for (final d in _drafts)
            Panel(
              onTap: () => go(context, DraftScreen(id: '${d['id']}')),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d['item_name'] ?? tr(context, 'Unnamed item', 'عنصر بلا اسم')}',
                        style: F.body(context, size: 15, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(d['quantity'] == null ? '–' : '${qty(d['quantity'])} ${d['unit'] == null ? '' : units(context)[unitIndex(d['unit'])]}',
                        style: F.body(context, size: 12.5, color: C.muted)),
                  ]),
                ),
                Text(tr(context, 'Review →', 'راجِع ←'),
                    style: F.body(context, size: 13.5, w: FontWeight.w600, color: C.goldInk)),
              ]),
            ),
        ],
        if (_step == 2 && !Backend.live) ...[
          Done(tr(context, '2 drafts ready', 'مسودتان جاهزتان'),
              sub: tr(context, 'Check each one, then publish. Up to 10 drafts come from one description.',
                  'راجع كل واحدة، ثم انشرها. تنتج كل وصف حتى 10 مسودات.')),
          for (final d in [
            ('Arabic bread', tr(context, '2 questions to answer', 'سؤالان للإجابة')),
            ('Croissants', tr(context, '1 question to answer', 'سؤال واحد للإجابة')),
          ])
            Panel(
              onTap: () => go(context, DraftScreen(ready: d.$1 == 'Croissants')),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.$1, style: F.body(context, size: 15, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(d.$2, style: F.body(context, size: 12.5, color: C.muted)),
                  ]),
                ),
                Text(tr(context, 'Review →', 'راجِع ←'),
                    style: F.body(context, size: 13.5, w: FontWeight.w600, color: C.goldInk)),
              ]),
            ),
        ],
      ],
    );
  }
}

/// A gold ✦ that gently pulses while the AI reads.
class _Glow extends StatefulWidget {
  const _Glow();

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: C.goldSoft,
            boxShadow: [BoxShadow(color: C.gold.withValues(alpha: 0.15 + 0.3 * t), blurRadius: 18 + 22 * t)],
          ),
          child: Transform.scale(
            scale: 0.9 + 0.2 * t,
            child: const Icon(Icons.auto_awesome_rounded, color: C.gold, size: 44),
          ),
        );
      },
    );
  }
}

/// Tabs at the top of a new offer: Describe (AI) or Fill the form.
class NewOfferTabs extends StatelessWidget {
  final int index;
  const NewOfferTabs({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    return Seg(
      items: [tr(context, 'Describe', 'الوصف'), tr(context, 'Fill the form', 'املأ النموذج')],
      index: index,
      onChanged: (i) {
        if (i == index) return;
        Navigator.of(context).pushReplacement(PageRouteBuilder(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (ctx, anim, anim2) => i == 0 ? const DescribeScreen() : const OfferFormScreen(),
        ));
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Offer fields (shared by the draft and the manual form): availability,
// pickup location, collection times, handling answers, notes, photos
// (FR-DCM-02, 03, 07)
// ---------------------------------------------------------------------------

/// The values of the shared offer fields, kept by the form that shows them.
class OfferExtrasData {
  DateTime? from, until;
  bool? fridge, sealed, car;
  final notes = TextEditingController();
  /// Live only: the pickup address and pin.
  Place? place;
  /// Photos picked in the form; sent once the offer is saved.
  final List<Picked> photos = [];

  OfferExtrasData() {
    if (Backend.live) place = Place.mine();
  }

  /// From an offer or Draft the server sent.
  OfferExtrasData.of(Map o) {
    from = parseDate(o['availability_start']);
    until = parseDate(o['availability_end']);
    final h = o['handling'] as Map? ?? const {};
    fridge = h['refrigerated'] as bool?;
    sealed = h['sealed_packaging'] as bool?;
    car = h['fits_passenger_car'] as bool?;
    notes.text = '${o['notes'] ?? ''}';
    place = o['pickup_address_text'] == null && o['pickup_latitude'] == null ? Place.mine() : Place.of(o, prefix: 'pickup_');
  }

  /// Live: the server needs both availability dates and a full pickup location.
  bool get bad => Backend.live && (from == null || until == null || place == null || !place!.complete);

  Map<String, Object?> json() => {
        'availability_start': from == null ? null : isoDate(from!),
        'availability_end': until == null ? null : isoDate(until!),
        'notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
        'handling': {'refrigerated': fridge, 'sealed_packaging': sealed, 'fits_passenger_car': car},
        ...?place?.json(prefix: 'pickup_'),
      };

  Future<void> sendPhotos(String offerId) async {
    for (final p in photos) {
      await OffersApi.addPhoto(offerId, p);
    }
    photos.clear();
  }
}

class _OfferExtras extends StatefulWidget {
  final OfferExtrasData data;
  final List<TimeWindow> windows;
  final bool showErrors;
  /// Food: availability must end on or before the expiry date.
  final DateTime? expiry;
  final ValueChanged<String?>? onAvailabilityError;
  final ValueChanged<DateTime?>? onUntil;
  const _OfferExtras({required this.data, required this.windows, this.showErrors = false, this.expiry, this.onAvailabilityError, this.onUntil});

  @override
  State<_OfferExtras> createState() => _OfferExtrasState();
}

class _OfferExtrasState extends State<_OfferExtras> {
  // Unanswered = No for matching (FR-DCM-02, CR-082).
  OfferExtrasData get _data => widget.data;
  bool? get _fridge => _data.fridge;
  set _fridge(bool? v) => _data.fridge = v;
  bool? get _sealed => _data.sealed;
  set _sealed(bool? v) => _data.sealed = v;
  bool? get _car => _data.car;
  set _car(bool? v) => _data.car = v;
  DateTime? get _from => _data.from;
  set _from(DateTime? v) => _data.from = v;
  DateTime? get _until => _data.until;
  set _until(DateTime? v) => _data.until = v;

  String? _availError(BuildContext c) {
    if (Backend.live && (_from == null || _until == null)) return tr(c, 'Pick both dates', 'اختر التاريخين');
    if (_from != null && _until != null && !_until!.isAfter(_from!)) {
      return tr(c, '"Until" must be after "Available from"', 'يجب أن يكون «حتى» بعد «متاح من»');
    }
    if (_until != null && widget.expiry != null && _until!.isAfter(widget.expiry!)) {
      return tr(c, 'Food must be collected by its expiry date', 'يجب استلام الطعام قبل تاريخ انتهائه');
    }
    return null;
  }

  DateTime? get _lastWindowDay {
    final u = _until;
    final e = widget.expiry;
    if (u == null) return e;
    if (e == null) return u;
    return u.isBefore(e) ? u : e;
  }

  @override
  Widget build(BuildContext context) {
    final availErr = _availError(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: DateField(
              label: tr(context, 'Available from', 'متاح من'),
              need: Backend.live ? Need.required : Need.optional,
              initial: _from,
              onPicked: (d) {
                setState(() => _from = d);
                widget.onAvailabilityError?.call(_availError(context));
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DateField(
              label: tr(context, 'Until', 'حتى'),
              need: Backend.live ? Need.required : Need.optional,
              initial: _until,
              last: widget.expiry,
              onPicked: (d) {
                setState(() => _until = d);
                widget.onUntil?.call(d);
                widget.onAvailabilityError?.call(_availError(context));
              },
            ),
          ),
        ]),
        if (widget.showErrors && availErr != null) ...[
          const SizedBox(height: 6),
          Text(availErr, style: F.body(context, size: 12, color: C.alert)),
        ],
        const SizedBox(height: 14),
        LocationField(
          label: tr(context, 'Pickup location', 'موقع الاستلام'),
          place: _data.place,
          showErrors: widget.showErrors,
          help: tr(context, 'From your profile; a change applies only to this offer. Charities see it only after both accept.',
              'من ملفك؛ التغيير يخص هذا العرض فقط. لا تراه الجمعيات إلا بعد قبول الطرفين.'),
        ),
        const SizedBox(height: 14),
        FieldTitle(tr(context, 'Collection times', 'أوقات الاستلام'), need: Need.required),
        const SizedBox(height: 8),
        WindowsEditor(windows: widget.windows, showErrors: widget.showErrors, last: _lastWindowDay),
        const SizedBox(height: 16),
        FieldTitle(tr(context, 'Handling', 'التعامل'), need: Need.optional),
        const SizedBox(height: 4),
        Text(tr(context, 'Unanswered counts as No for matching.', 'السؤال بلا إجابة يُحسب «لا» في المطابقة.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        const SizedBox(height: 8),
        YesNo(label: tr(context, 'Refrigerated', 'مبرّد'), value: _fridge, onChanged: (v) => setState(() => _fridge = v)),
        const SizedBox(height: 8),
        YesNo(label: tr(context, 'Sealed packaging', 'تغليف محكم'), value: _sealed, onChanged: (v) => setState(() => _sealed = v)),
        const SizedBox(height: 8),
        YesNo(label: tr(context, 'Fits a passenger car', 'يتسع في سيارة ركاب'), value: _car, onChanged: (v) => setState(() => _car = v)),
        const SizedBox(height: 16),
        Field(label: tr(context, 'Notes', 'ملاحظات'), controller: _data.notes, maxLines: 3, maxLength: 500, need: Need.optional),
        const SizedBox(height: 8),
        FieldTitle(tr(context, 'Photos', 'الصور'), need: Need.optional),
        const SizedBox(height: 8),
        if (_data.photos.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in _data.photos)
              InputChip(
                label: Text(p.name, style: F.body(context, size: 12)),
                onDeleted: () => setState(() => _data.photos.remove(p)),
              ),
          ]),
          const SizedBox(height: 8),
        ],
        Btn(tr(context, 'Add photos (up to 5)', 'أضف صوراً (حتى 5)'),
            kind: BtnKind.outline,
            icon: Icons.photo_camera_outlined,
            onTap: () async {
              if (!Backend.live) {
                await OffersApi.addPhoto('offer-1');
                if (context.mounted) snack(context, 'JPG · PNG ≤ 5 MB');
                return;
              }
              if (_data.photos.length >= 5) return;
              final f = await pickFile(pdf: false);
              if (f == null || !context.mounted) return;
              if (f.bytes.length > 5 * 1024 * 1024) {
                snack(context, 'JPG · PNG ≤ 5 MB');
                return;
              }
              setState(() => _data.photos.add(f));
            }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Confirm a draft (FR-AIDIE-03, 04)
// ---------------------------------------------------------------------------

class DraftScreen extends StatefulWidget {
  /// false: "Arabic bread" (quantity and expiry unclear); true: "Croissants"
  /// (quantity found, expiry unclear: "tomorrow" isn't a date).
  final bool ready;
  /// Live: the Draft's id; its fields come from the server.
  final String? id;
  const DraftScreen({super.key, this.ready = false, this.id});

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen> with LiveLoad {
  DateTime? _until; // availability end, from _OfferExtras
  OfferExtrasData _extras = OfferExtrasData();
  Map _draft = const {};
  String _words = '';
  String _nameText = '';
  String? _next; // the next Draft of the same description, once this one is published
  bool _filled = false;

  @override
  Future<void> fetch() async {
    if (_done || _filled) return;
    final r = await OffersApi.draft(widget.id!);
    final d = r['draft'] as Map;
    _draft = d;
    _words = '${r['description_text'] ?? ''}';
    _nameText = '${d['item_name'] ?? ''}';
    _qty = d['quantity'] == null ? '' : qty(d['quantity']);
    _cat = d['category'] == null ? null : catIndex(d['category']);
    _unit = unitIndex(d['unit']);
    _expiry = parseDate(d['expiry_date']);
    _extras = OfferExtrasData.of(d);
    _until = _extras.until;
    _windows
      ..clear()
      ..addAll(windowsOf(d['collection_windows']));
    _filled = true;
  }

  bool _hint(String field) => (_draft['field_hints'] as Map? ?? const {})[field] == 'AI_FILLED';
  bool _unclear(String field) {
    final h = (_draft['field_hints'] as Map? ?? const {})[field];
    return h == 'NOT_STATED' || h == 'AMBIGUOUS';
  }

  /// Collection times must fall inside availability and, for food, by expiry.
  DateTime? _lastDay(DateTime? expiry) {
    if (_until == null) return expiry;
    if (expiry == null) return _until;
    return _until!.isBefore(expiry) ? _until : expiry;
  }

  late String _qty = widget.ready ? '2' : '';
  DateTime? _expiry;
  int? _cat = 1; // Packaged food (suggested by AI)
  late int _unit = widget.ready ? 2 : 1;
  bool _catChanged = false, _unitChanged = false;
  final List<TimeWindow> _windows = [TimeWindow()];
  String? _availErr;
  bool _tried = false;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    final live = Backend.live;
    final name = live ? _nameText.trim() : (widget.ready ? 'Croissants' : 'Arabic bread');
    if (_done) {
      return AppPage(
        title: tr(context, 'Published', 'تم النشر'),
        children: [
          Done(tr(context, 'Offer is live', 'العرض متاح الآن')),
          if (live ? _next != null : !widget.ready)
            Btn(tr(context, 'Next draft', 'المسودة التالية'),
                onTap: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute(builder: (_) => live ? DraftScreen(id: _next) : const DraftScreen(ready: true)))),
          Btn(tr(context, 'View offer', 'عرض العرض'),
              kind: BtnKind.outline, onTap: () => go(context, live ? OfferDetailScreen(id: widget.id) : OfferDetailScreen(item: name))),
        ],
      );
    }
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Draft', 'مسودة'), children: wait);
    final food = _cat != null && _cat! < 3;
    final catBad = _cat == null;
    final nameBad = live && name.length < 2;
    final qErr = qtyError(context, _qty, _unit);
    final expBad = food && _expiry == null;
    bool winBad() => windowErrors(context, _windows, last: _lastDay(food ? _expiry : null)).any((e) => e != null);
    return AppPage(
      title: name.isEmpty ? tr(context, 'Draft', 'مسودة') : name,
      kicker: live
          ? tr(context, 'Draft ${_draft['position'] ?? ''}', 'مسودة ${_draft['position'] ?? ''}')
          : (widget.ready ? tr(context, 'Draft 2 of 2', 'مسودة 2 من 2') : tr(context, 'Draft 1 of 2', 'مسودة 1 من 2')),
      children: [
        Panel(
          color: C.goldSoft,
          border: const Color(0xFFE9D3A8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Label(tr(context, 'Your words', 'وصفك')),
              const SizedBox(height: 6),
              Text(live ? '"$_words"' : '"About 60 or 70 loaves of Arabic bread and 2 boxes of croissants. They expire tomorrow."',
                  style: F.body(context, size: 13, color: C.goldInk)),
            ],
          ),
        ),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(tr(context, 'Item', 'العنصر'), style: F.body(context, w: FontWeight.w500)),
          if (!live || _hint('item_name')) aiTag(context),
        ]),
        Field(
          need: Need.required,
          label: tr(context, 'Name', 'الاسم'),
          initial: name,
          maxLength: 100,
          onChanged: (v) => setState(() => _nameText = v),
          error: _tried && nameBad ? tr(context, '2 to 100 characters', 'من 2 إلى 100 حرف') : null,
        ),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
          if (!_catChanged && (!live || _hint('category'))) aiTag(context),
        ]),
        Choices(
            items: categories(context),
            selected: {if (_cat != null) _cat!},
            onTap: (i) => setState(() {
                  _cat = i;
                  _catChanged = true;
                })),
        if (_tried && catBad) Text(tr(context, 'Choose a category', 'اختر فئة'), style: F.body(context, size: 12, color: C.alert)),
        if (live && _unclear('quantity') && _qty.trim().isEmpty)
          Notice(tr(context, 'The quantity isn’t clear in your description. How much?', 'الكمية غير واضحة في وصفك. كم الكمية؟'),
              tone: Tone.alert, icon: Icons.help_outline_rounded),
        if (!live && !widget.ready)
          Notice(tr(context, '“60 or 70” isn’t clear. How much?', '«60 أو 70» غير واضح. كم الكمية؟'),
              tone: Tone.alert, icon: Icons.help_outline_rounded),
        Field(
          label: tr(context, 'Quantity', 'الكمية'),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          initial: _qty,
          onChanged: (v) => setState(() => _qty = v),
          error: _tried ? qErr : null,
          need: Need.required,
        ),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FieldTitle(tr(context, 'Unit', 'الوحدة'), need: Need.required),
          if (!_unitChanged && (!live || _hint('unit'))) aiTag(context),
        ]),
        Choices(
            items: units(context),
            selected: {_unit},
            onTap: (i) => setState(() {
                  _unit = i;
                  _unitChanged = true;
                })),
        if (food) ...[
          if (live && _expiry == null)
            Notice(tr(context, 'No clear expiry date in your description. Pick one.', 'لا يوجد تاريخ انتهاء واضح في وصفك. اختر تاريخاً.'),
                tone: Tone.alert, icon: Icons.help_outline_rounded),
          if (!live)
            Notice(tr(context, '“Tomorrow” isn’t a date. Pick one.', '«غداً» ليس تاريخاً. اختر تاريخاً.'),
                tone: Tone.alert, icon: Icons.help_outline_rounded),
          DateField(
            label: tr(context, 'Expiry date', 'تاريخ الانتهاء'),
            initial: _expiry,
            onPicked: (d) => setState(() => _expiry = d),
            need: Need.required,
            error: _tried && expBad ? tr(context, 'Required for food', 'مطلوب للطعام') : null,
          ),
        ],
        _OfferExtras(
          data: _extras,
          windows: _windows,
          showErrors: _tried,
          expiry: food ? _expiry : null,
          onAvailabilityError: (e) => _availErr = e,
          onUntil: (d) => _until = d,
        ),
        Btn(
          tr(context, 'Confirm & publish', 'تأكيد ونشر'),
          onTap: () async {
            if (qErr != null || expBad || catBad || nameBad || winBad() || _availErr != null || _extras.bad) {
              setState(() => _tried = true);
              return;
            }
            final ok = await confirmSheet(context,
                title: tr(context, 'Publish this offer?', 'نشر هذا العرض؟'),
                body: '$name · ${normalizeDigits(_qty)} ${units(context)[_unit]}',
                ok: tr(context, 'Publish', 'نشر'));
            if (!ok || !context.mounted) return;
            if (!live) {
              await OffersApi.confirmDraft('draft-1', {'quantity': normalizeDigits(_qty)});
              if (mounted) setState(() => _done = true);
              return;
            }
            final sent = await attempt(context, () async {
              await OffersApi.confirmDraft(widget.id!, {
                'expected_version': _draft['version'],
                'item_name': name,
                'category': catCodes[_cat!],
                'quantity': normalizeDigits(_qty.trim()),
                'unit': unitCodes[_unit],
                'expiry_date': food && _expiry != null ? isoDate(_expiry!) : null,
                ..._extras.json(),
                'collection_windows': windowsJson(_windows),
              });
            });
            if (!sent || !context.mounted) return;
            _done = true;
            await attempt(context, () => _extras.sendPhotos(widget.id!));
            try {
              final rest = await OffersApi.drafts();
              _next = [for (final d in rest) if (d['ai_source_id'] == _draft['ai_source_id']) '${d['id']}'].firstOrNull;
            } on ApiError {
              _next = null;
            }
            if (mounted) setState(() {});
          },
        ),
        Btn(tr(context, 'Delete draft', 'حذف المسودة'), kind: BtnKind.ghost, onTap: () async {
          final ok = await confirmSheet(context,
              title: tr(context, 'Delete draft?', 'حذف المسودة؟'), ok: tr(context, 'Delete', 'حذف'), danger: true);
          if (!ok || !context.mounted) return;
          _filled = true;
          if (!await attempt(context, () => OffersApi.deleteDraft(widget.id ?? 'draft-1'))) return;
          if (context.mounted) Navigator.of(context).maybePop();
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Manual offer form (FR-DCM-01, 02, 03) — also used to edit an Available offer
// ---------------------------------------------------------------------------

class OfferFormScreen extends StatefulWidget {
  final bool edit;
  /// Live: the offer being edited.
  final String? id;
  const OfferFormScreen({super.key, this.edit = false, this.id});

  @override
  State<OfferFormScreen> createState() => _OfferFormScreenState();
}

class _OfferFormScreenState extends State<OfferFormScreen> with LiveLoad {
  DateTime? _until; // availability end, from _OfferExtras
  OfferExtrasData _extras = OfferExtrasData();
  Map _offer = const {};
  String? _savedId;
  bool _filled = false;

  @override
  Future<void> fetch() async {
    if (widget.id == null || _filled) return;
    final o = await OffersApi.detail(widget.id!);
    _offer = o;
    _name = '${o['item_name'] ?? ''}';
    _qty = qty(o['quantity']);
    _cat = catIndex(o['category']);
    _unit = unitIndex(o['unit']);
    _expiry = parseDate(o['expiry_date']);
    _extras = OfferExtrasData.of(o);
    _until = _extras.until;
    _windows
      ..clear()
      ..addAll(windowsOf(o['collection_windows']));
    _filled = true;
  }

  /// Collection times must fall inside availability and, for food, by expiry.
  DateTime? _lastDay(DateTime? expiry) {
    if (_until == null) return expiry;
    if (expiry == null) return _until;
    return _until!.isBefore(expiry) ? _until : expiry;
  }

  late String _name = widget.edit ? "Za'atar manakeesh" : '';
  late String _qty = widget.edit ? '3' : '';
  late int? _cat = widget.edit ? 0 : null;
  late int _unit = widget.edit ? 2 : 0;
  late DateTime? _expiry = widget.edit ? DateTime(2026, 12, 2) : null;
  late final List<TimeWindow> _windows = [
    widget.edit
        ? TimeWindow(date: DateTime(2026, 12, 2), start: const TimeOfDay(hour: 18, minute: 0), end: const TimeOfDay(hour: 20, minute: 0))
        : TimeWindow(),
  ];
  String? _availErr;
  bool _tried = false;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    final food = _cat != null && _cat! < 3;
    final nameBad = _name.trim().length < 2;
    final qErr = qtyError(context, _qty, _unit);
    final catBad = _cat == null;
    final expBad = food && _expiry == null;
    bool winBad() => windowErrors(context, _windows, last: _lastDay(food ? _expiry : null)).any((e) => e != null);

    if (_done) {
      return AppPage(
        title: widget.edit ? tr(context, 'Saved', 'تم الحفظ') : tr(context, 'Published', 'تم النشر'),
        children: [
          Done(
              widget.edit ? tr(context, 'Changes saved', 'تم حفظ التغييرات') : tr(context, 'Offer is live', 'العرض متاح الآن'),
              sub: widget.edit
                  ? tr(context, 'Waiting matches were replaced; the AI is looking again.', 'استُبدلت الاقتراحات المعلّقة، ويبحث الذكاء الاصطناعي من جديد.')
                  : null),
          Btn(tr(context, 'View offer', 'عرض العرض'),
              onTap: () => go(context, Backend.live ? OfferDetailScreen(id: _savedId) : OfferDetailScreen(item: _name.trim()))),
        ],
      );
    }
    final wait = widget.id == null ? null : busy(context);
    if (wait != null) return AppPage(center: true, title: tr(context, 'Edit offer', 'تعديل العرض'), children: wait);
    return AppPage(
      center: true,
      title: widget.edit ? tr(context, 'Edit offer', 'تعديل العرض') : tr(context, 'New offer', 'عرض جديد'),
      children: [
        if (!widget.edit) const NewOfferTabs(index: 1),
        Field(
          label: tr(context, 'Item name', 'اسم العنصر'),
          maxLength: 100,
          need: Need.required,
          initial: _name,
          onChanged: (v) => setState(() => _name = v),
          error: _tried && nameBad ? tr(context, '2 to 100 characters', 'من 2 إلى 100 حرف') : null,
        ),
        FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
        Choices(items: categories(context), selected: {if (_cat != null) _cat!}, onTap: (i) => setState(() => _cat = i)),
        if (_tried && catBad) Text(tr(context, 'Choose a category', 'اختر فئة'), style: F.body(context, size: 12, color: C.alert)),
        Field(
          label: tr(context, 'Quantity', 'الكمية'),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          initial: _qty,
          onChanged: (v) => setState(() => _qty = v),
          error: _tried ? qErr : null,
          need: Need.required,
        ),
        FieldTitle(tr(context, 'Unit', 'الوحدة'), need: Need.required),
        Choices(items: units(context), selected: {_unit}, onTap: (i) => setState(() => _unit = i)),
        if (food)
          DateField(
            label: tr(context, 'Expiry date', 'تاريخ الانتهاء'),
            initial: _expiry,
            onPicked: (d) => setState(() => _expiry = d),
            error: _tried && expBad ? tr(context, 'Required for food', 'مطلوب للطعام') : null,
            need: Need.required,
          ),
        _OfferExtras(
          data: _extras,
          windows: _windows,
          showErrors: _tried,
          expiry: food ? _expiry : null,
          onAvailabilityError: (e) => _availErr = e,
          onUntil: (d) => _until = d,
        ),
        Btn(widget.edit ? tr(context, 'Save changes', 'حفظ التغييرات') : tr(context, 'Publish', 'نشر'), onTap: () async {
          if (nameBad || qErr != null || catBad || expBad || winBad() || _availErr != null || _extras.bad) {
            setState(() => _tried = true);
            return;
          }
          final fields = <String, Object?>{
            'item_name': _name.trim(),
            'category': catCodes[_cat!],
            'quantity': normalizeDigits(_qty.trim()),
            'unit': unitCodes[_unit],
            'expiry_date': food && _expiry != null ? isoDate(_expiry!) : null,
            ..._extras.json(),
            'collection_windows': windowsJson(_windows),
          };
          final sent = await attempt(context, () async {
            if (widget.edit) {
              _savedId = widget.id ?? 'offer-1';
              await OffersApi.updateOffer(_savedId!, {'expected_version': _offer['version'], ...fields});
            } else {
              _savedId ??= await OffersApi.createOffer(fields);
            }
            if (Backend.live) await _extras.sendPhotos(_savedId!);
          });
          if (sent && mounted) setState(() => _done = true);
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Offer detail (PFR-DCM-01): fields, times, photos, status, allowed actions,
// open-match count, history
// ---------------------------------------------------------------------------

class OfferDetailScreen extends StatefulWidget {
  final String item;
  /// 0 Available, 1 Matched, 2 Collected, 3 Completed, 4 Cancelled, 5 Expired, 6 Under Review
  final int status;
  /// Live: the offer's id; everything else is read from the server.
  final String? id;
  const OfferDetailScreen({super.key, this.item = "Za'atar manakeesh", this.status = 0, this.id});

  @override
  State<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends State<OfferDetailScreen> with LiveLoad {
  late int _status = widget.status;
  Map<String, dynamic> _o = const {};
  Map<String, dynamic> _history = const {};

  @override
  Future<void> fetch() async {
    final r = await Future.wait([OffersApi.detail(widget.id!), OffersApi.history(widget.id!)]);
    _o = r[0];
    _history = r[1];
    _status = OffersApi.statusIndex(_o['status']);
  }

  bool _can(String action) => (_o['allowed_actions'] as List? ?? const []).contains(action);

  String _yesNo(BuildContext c, Object? v) => v == null ? '–' : (v == true ? tr(c, 'Yes', 'نعم') : tr(c, 'No', 'لا'));

  Widget _photos(BuildContext context) {
    final photos = (_o['photos'] as List? ?? const []).cast<Map>();
    return SizedBox(
      height: 96,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final p in photos)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Stack(children: [
              FutureBuilder(
                future: serverImage('${p['url']}'),
                builder: (context, snap) => ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: snap.data == null
                      ? Container(width: 110, height: 96, color: C.mist, child: const Icon(Icons.image_outlined, color: C.line2))
                      : Image.memory(snap.data!, width: 110, height: 96, fit: BoxFit.cover),
                ),
              ),
              if (_can('REMOVE_PHOTO'))
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: IconButton(
                    tooltip: tr(context, 'Remove', 'إزالة'),
                    icon: const CircleAvatar(radius: 11, backgroundColor: C.white, child: Icon(Icons.close_rounded, size: 14, color: C.navy)),
                    onPressed: () => attempt(context, () => OffersApi.removePhoto(widget.id!, '${p['id']}')),
                  ),
                ),
            ]),
          ),
        if (_can('ADD_PHOTO') && photos.length < 5)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final f = await pickFile(pdf: false);
              if (f == null || !context.mounted) return;
              await attempt(context, () => OffersApi.addPhoto(widget.id!, f));
            },
            child: Container(
              width: 110,
              height: 96,
              decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.add_a_photo_outlined, color: C.goldInk),
            ),
          ),
      ]),
    );
  }

  (String, Tone) _pill(BuildContext c) => switch (_status) {
        1 => (tr(c, 'Accepted', 'مقبول'), Tone.gold),
        2 => (tr(c, 'Picked up', 'تم استلامه'), Tone.gold),
        3 => (tr(c, 'Done', 'تم'), Tone.green),
        4 => (tr(c, 'Cancelled', 'ملغى'), Tone.mist),
        5 => (tr(c, 'Expired', 'منتهي'), Tone.mist),
        6 => (tr(c, 'Under review', 'قيد المراجعة'), Tone.alert),
        _ => (tr(c, 'Posted', 'منشور'), Tone.sky),
      };

  @override
  Widget build(BuildContext context) {
    final live = Backend.live;
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Your offer', 'عرضك'), children: wait);
    final p = _pill(context);
    final available = _status == 0;
    final matched = _status == 1;
    final pending = (_o['pending_proposals_count'] as num?)?.toInt() ?? 0;
    return AppPage(
      title: live ? '${_o['item_name']}' : widget.item,
      kicker: tr(context, 'Your offer', 'عرضك'),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: Pill(p.$1, tone: p.$2)),
        if (live && available && pending > 0)
          RowCard(
            leading: const Icon(Icons.handshake_outlined, color: C.goldInk),
            title: pending == 1
                ? tr(context, '1 suggested match is open', 'مطابقة مقترحة واحدة مفتوحة')
                : tr(context, '$pending suggested matches are open', '$pending مطابقات مقترحة مفتوحة'),
            onTap: () => go(context, const DonationsScreen(donor: true, back: true, start: 1)),
          ),
        if (live && _o['match_id'] != null)
          RowCard(
            leading: const Icon(Icons.volunteer_activism_outlined, color: C.goldInk),
            title: tr(context, 'Open the donation', 'افتح التبرع'),
            onTap: () => openMatch(context, '${_o['match_id']}', donor: true),
          ),
        if (live) ...[
          if ((_o['photos'] as List? ?? const []).isNotEmpty || _can('ADD_PHOTO')) _photos(context),
          KvList([
            (tr(context, 'Quantity', 'الكمية'), '${qty(_o['quantity'])} ${units(context)[unitIndex(_o['unit'])]}'),
            (tr(context, 'Category', 'الفئة'), categories(context)[catIndex(_o['category'])]),
            if (_o['expiry_date'] != null) (tr(context, 'Expires', 'ينتهي'), dayText(context, _o['expiry_date'], year: true)),
            if (_o['availability_start'] != null || _o['availability_end'] != null)
              (tr(context, 'Available', 'متاح'), '${dayText(context, _o['availability_start'])} – ${dayText(context, _o['availability_end'])}'),
            (tr(context, 'Collection times', 'أوقات الاستلام'), windowsText(context, _o['collection_windows'])),
            (tr(context, 'Pickup location', 'موقع الاستلام'), '${_o['pickup_address_text'] ?? '–'}'),
            (tr(context, 'Refrigerated', 'مبرّد'), _yesNo(context, (_o['handling'] as Map?)?['refrigerated'])),
            (tr(context, 'Sealed packaging', 'تغليف محكم'), _yesNo(context, (_o['handling'] as Map?)?['sealed_packaging'])),
            (tr(context, 'Fits a passenger car', 'يتسع في سيارة ركاب'), _yesNo(context, (_o['handling'] as Map?)?['fits_passenger_car'])),
            if (_o['notes'] != null) (tr(context, 'Notes', 'ملاحظات'), '${_o['notes']}'),
          ]),
          Label(tr(context, 'History', 'السجل')),
          Timeline(historyLines(context, _history)),
        ],
        if (!live && available)
          RowCard(
            leading: const Icon(Icons.handshake_outlined, color: C.goldInk),
            title: tr(context, '1 match waiting for your reply', 'مطابقة بانتظار ردك'),
            onTap: () => go(context, const DonationsScreen(donor: true, back: true, start: 1)),
          ),
        if (!live && (_status >= 1 && _status <= 3 || _status == 6))
          RowCard(
            leading: const Icon(Icons.volunteer_activism_outlined, color: C.goldInk),
            title: tr(context, 'Donation with ${Demo.charity}', 'تبرع مع ${Demo.charityAr}'),
            onTap: () => go(
                context,
                DonationScreen(
                  donor: true,
                  item: widget.item,
                  arr: _status == 1 ? 0 : 2,
                  hand: switch (_status) { 2 => 1, 3 => 2, 6 => 3, _ => 0 },
                )),
          ),
        if (!live) SizedBox(
          height: 96,
          child: Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.image_outlined, color: C.line2),
                ),
              ),
            ],
          ]),
        ),
        if (!live) KvList([
          (tr(context, 'Quantity', 'الكمية'), '3 ${tr(context, 'boxes', 'صناديق')}'),
          (tr(context, 'Category', 'الفئة'), tr(context, 'Cooked food', 'طعام مطبوخ')),
          (tr(context, 'Expires', 'ينتهي'), tr(context, '2 Dec 2026', '2 ديسمبر 2026')),
          (tr(context, 'Available', 'متاح'), tr(context, '1 Dec – 2 Dec', '1 ديسمبر – 2 ديسمبر')),
          (tr(context, 'Collection times', 'أوقات الاستلام'), tr(context, '1 Dec · 6:00–8:00 PM', '1 ديسمبر · 6:00–8:00 م')),
          (tr(context, 'Pickup location', 'موقع الاستلام'), tr(context, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان')),
          (tr(context, 'Refrigerated', 'مبرّد'), tr(context, 'No', 'لا')),
          (tr(context, 'Sealed packaging', 'تغليف محكم'), tr(context, 'Yes', 'نعم')),
          (tr(context, 'Fits a passenger car', 'يتسع في سيارة ركاب'), tr(context, 'Yes', 'نعم')),
          (tr(context, 'Notes', 'ملاحظات'), tr(context, 'Ring the side door.', 'اطرق الباب الجانبي.')),
        ]),
        if (!live) Label(tr(context, 'History', 'السجل')),
        if (!live) Timeline([
          (tr(context, 'Posted', 'نُشر'), tr(context, 'Today, 3:40 PM', 'اليوم، 3:40 م')),
          (tr(context, 'Edited · quantity 4 → 3', 'عُدّل · الكمية 4 ← 3'), tr(context, 'Today, 3:55 PM', 'اليوم، 3:55 م')),
          if (_status >= 1 && _status <= 3 || _status == 6) (tr(context, 'Accepted by both', 'قبله الطرفان'), tr(context, 'Today, 4:20 PM', 'اليوم، 4:20 م')),
          if (_status == 2 || _status == 3) (tr(context, 'Picked up', 'تم الاستلام'), tr(context, 'Today, 6:34 PM', 'اليوم، 6:34 م')),
          if (_status == 3) (tr(context, 'Done', 'تم'), tr(context, 'Today, 6:50 PM', 'اليوم، 6:50 م')),
          if (_status == 4) (tr(context, 'Cancelled', 'أُلغي'), tr(context, 'Now', 'الآن')),
          if (_status == 5) (tr(context, 'Expired', 'انتهى'), tr(context, 'End of availability', 'نهاية مدة الإتاحة')),
        ]),
        if (_status == 5)
          Notice(tr(context, 'Expired offers can’t be posted again. Make a new offer instead.', 'لا يمكن إعادة نشر عرض منتهٍ. أنشئ عرضاً جديداً بدلاً منه.'),
              tone: Tone.mist),
        if (matched)
          Text(tr(context, 'To change an accepted offer, cancel it and post a new one.', 'لتغيير عرض مقبول، ألغِه وانشر عرضاً جديداً.'),
              textAlign: TextAlign.center, style: F.body(context, size: 12, color: C.muted)),
        // Edit only while Available; cancel while Available or Matched (FR-DCM-04).
        if (live ? (_can('EDIT') || _can('CANCEL')) : (available || matched))
          Row(children: [
            if (live ? _can('EDIT') : available) ...[
              Expanded(
                child: Btn(tr(context, 'Edit offer', 'تعديل العرض'), kind: BtnKind.outline, onTap: () async {
                  final ok = await confirmSheet(context,
                      title: tr(context, 'Edit this offer?', 'تعديل هذا العرض؟'),
                      body: tr(context, 'Suggested matches still waiting for an answer will be replaced with new ones after you save.',
                          'الاقتراحات التي لم يُرد عليها بعد ستُستبدل باقتراحات جديدة بعد الحفظ.'),
                      ok: tr(context, 'Edit', 'تعديل'),
                      back: tr(context, 'Not now', 'ليس الآن'));
                  if (ok && context.mounted) go(context, OfferFormScreen(edit: true, id: widget.id));
                }),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Btn(tr(context, 'Cancel offer', 'إلغاء العرض'), kind: BtnKind.danger, onTap: () async {
                final r = await reasonSheet(context,
                    title: tr(context, 'Cancel this offer?', 'إلغاء هذا العرض؟'),
                    body: matched
                        ? (live
                            ? tr(context, 'It can’t be undone. The donation is cancelled too, and the charity sees your reason.',
                                'لا يمكن التراجع. يُلغى التبرع أيضاً، وترى الجمعية السبب.')
                            : tr(context, 'It can’t be undone. The donation with ${Demo.charity} is cancelled too, and they see your reason.',
                                'لا يمكن التراجع. يُلغى التبرع مع ${Demo.charityAr} أيضاً، ويرون السبب.'))
                        : tr(context, 'It can’t be undone. Matches waiting for an answer are cancelled.',
                            'لا يمكن التراجع. تُلغى المطابقات التي لم يُرد عليها.'),
                    ok: tr(context, 'Cancel offer', 'إلغاء العرض'),
                    back: tr(context, 'Keep it', 'أبقه'),
                    required: false);
                if (r == null || !context.mounted) return;
                if (!await attempt(context, () => OffersApi.cancelOffer(widget.id ?? 'offer-1', r))) return;
                if (mounted && !live) setState(() => _status = 4);
              }),
            ),
          ]),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// History lines from the server (offers and requests share the shape)
// ---------------------------------------------------------------------------

String _fieldName(BuildContext c, Object? f) => switch ('$f') {
      'item_name' => tr(c, 'name', 'الاسم'),
      'category' => tr(c, 'category', 'الفئة'),
      'quantity' => tr(c, 'quantity', 'الكمية'),
      'unit' => tr(c, 'unit', 'الوحدة'),
      'expiry_date' => tr(c, 'expiry date', 'تاريخ الانتهاء'),
      'availability_start' => tr(c, 'available from', 'متاح من'),
      'availability_end' => tr(c, 'available until', 'متاح حتى'),
      'notes' => tr(c, 'notes', 'الملاحظات'),
      'collection_windows' => tr(c, 'collection times', 'أوقات الاستلام'),
      'photo' => tr(c, 'photo', 'صورة'),
      'urgency' => tr(c, 'urgency', 'الاستعجال'),
      'needed_by' => tr(c, 'needed by', 'مطلوب قبل'),
      'open_until' => tr(c, 'open until', 'مفتوح حتى'),
      'pickup_address_text' || 'address_text' => tr(c, 'location', 'الموقع'),
      'pickup_latitude' || 'pickup_longitude' || 'latitude' || 'longitude' => tr(c, 'map pin', 'الموقع على الخريطة'),
      _ => tr(c, 'details', 'التفاصيل'),
    };

String _statusName(BuildContext c, Object? s) => switch ('$s') {
      'AVAILABLE' || 'OPEN' => tr(c, 'Posted', 'نُشر'),
      'MATCHED' => tr(c, 'Accepted by both', 'قبله الطرفان'),
      'COLLECTED' => tr(c, 'Picked up', 'تم الاستلام'),
      'COMPLETED' => tr(c, 'Done', 'تم'),
      'FULFILLED' => tr(c, 'Fulfilled', 'اكتمل'),
      'CANCELLED' => tr(c, 'Cancelled', 'أُلغي'),
      'CLOSED' => tr(c, 'Closed', 'أُغلق'),
      'EXPIRED' => tr(c, 'Expired', 'انتهى'),
      'UNDER_REVIEW' => tr(c, 'Under review', 'قيد المراجعة'),
      _ => '$s',
    };

String _shown(Object? field, Object? v) => v == null ? '–' : (field == 'quantity' ? qty(v) : '$v');

/// Status changes and edits, oldest first, as the Timeline shows them.
List<(String, String)> historyLines(BuildContext c, Map history) {
  final rows = <(String, String, String)>[];
  for (final h in (history['status_history'] as List? ?? const [])) {
    final m = h as Map;
    final reason = m['reason'] == null ? '' : ' · ${m['reason']}';
    rows.add(('${m['at']}', '${_statusName(c, m['to_status'])}$reason', whenText(c, m['at'])));
  }
  for (final e in (history['edit_history'] as List? ?? const [])) {
    final m = e as Map;
    final changes = (m['changes'] as List? ?? const []).cast<Map>();
    final simple = changes.length == 1 && const {'quantity', 'item_name', 'expiry_date', 'needed_by', 'open_until'}.contains(changes[0]['field']);
    final what = simple
        ? '${_fieldName(c, changes[0]['field'])} ${_shown(changes[0]['field'], changes[0]['old_value'])} ${isAr(c) ? '←' : '→'} ${_shown(changes[0]['field'], changes[0]['new_value'])}'
        : {for (final ch in changes) _fieldName(c, ch['field'])}.join(isAr(c) ? '، ' : ', ');
    rows.add(('${m['at']}', '${tr(c, 'Edited', 'عُدّل')} · $what', whenText(c, m['at'])));
  }
  rows.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final r in rows) (r.$2, r.$3)];
}
