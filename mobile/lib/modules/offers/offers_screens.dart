import 'dart:async';

import 'package:flutter/material.dart';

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

List<Widget> offerDraftsAndAttention(BuildContext context) => [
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
  const DescribeScreen({super.key});

  @override
  State<DescribeScreen> createState() => _DescribeScreenState();
}

class _DescribeScreenState extends State<DescribeScreen> {
  final _ctl = TextEditingController();
  int _step = 0; // 0 write, 1 processing, 2 ready
  bool _tried = false;
  Timer? _timer;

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
    setState(() => _step = 1);
    // TODO(backend): the result arrives later (notification / GET /ai-extractions/{id}).
    // The timer below only fakes that wait.
    OffersApi.startExtraction(_ctl.text.trim());
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _step = 2);
    });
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
        if (_step == 2) ...[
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

class _OfferExtras extends StatefulWidget {
  final List<TimeWindow> windows;
  final bool showErrors;
  /// Food: availability must end on or before the expiry date.
  final DateTime? expiry;
  final ValueChanged<String?>? onAvailabilityError;
  final ValueChanged<DateTime?>? onUntil;
  const _OfferExtras({required this.windows, this.showErrors = false, this.expiry, this.onAvailabilityError, this.onUntil});

  @override
  State<_OfferExtras> createState() => _OfferExtrasState();
}

class _OfferExtrasState extends State<_OfferExtras> {
  // Unanswered = No for matching (FR-DCM-02, CR-082).
  bool? _fridge;
  bool? _sealed;
  bool? _car;
  DateTime? _from, _until;

  String? _availError(BuildContext c) {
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
              need: Need.optional,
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
              need: Need.optional,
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
        Field(label: tr(context, 'Notes', 'ملاحظات'), maxLines: 3, maxLength: 500, need: Need.optional),
        const SizedBox(height: 8),
        FieldTitle(tr(context, 'Photos', 'الصور'), need: Need.optional),
        const SizedBox(height: 8),
        Btn(tr(context, 'Add photos (up to 5)', 'أضف صوراً (حتى 5)'),
            kind: BtnKind.outline,
            icon: Icons.photo_camera_outlined,
            onTap: () async {
              await OffersApi.addPhoto('offer-1'); // TODO(backend): image picker + upload
              if (context.mounted) snack(context, 'JPG · PNG ≤ 5 MB');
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
  const DraftScreen({super.key, this.ready = false});

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen> {
  DateTime? _until; // availability end, from _OfferExtras

  /// Collection times must fall inside availability and, for food, by expiry.
  DateTime? _lastDay(DateTime? expiry) {
    if (_until == null) return expiry;
    if (expiry == null) return _until;
    return _until!.isBefore(expiry) ? _until : expiry;
  }

  late String _qty = widget.ready ? '2' : '';
  DateTime? _expiry;
  int _cat = 1; // Packaged food (suggested by AI)
  late int _unit = widget.ready ? 2 : 1;
  bool _catChanged = false, _unitChanged = false;
  final List<TimeWindow> _windows = [TimeWindow()];
  String? _availErr;
  bool _tried = false;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    final name = widget.ready ? 'Croissants' : 'Arabic bread';
    if (_done) {
      return AppPage(
        title: tr(context, 'Published', 'تم النشر'),
        children: [
          Done(tr(context, 'Offer is live', 'العرض متاح الآن')),
          if (!widget.ready)
            Btn(tr(context, 'Next draft', 'المسودة التالية'),
                onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const DraftScreen(ready: true)))),
          Btn(tr(context, 'View offer', 'عرض العرض'),
              kind: BtnKind.outline, onTap: () => go(context, OfferDetailScreen(item: name))),
        ],
      );
    }
    final food = _cat < 3;
    final qErr = qtyError(context, _qty, _unit);
    final expBad = food && _expiry == null;
    bool winBad() => windowErrors(context, _windows, last: _lastDay(food ? _expiry : null)).any((e) => e != null);
    return AppPage(
      title: name,
      kicker: widget.ready ? tr(context, 'Draft 2 of 2', 'مسودة 2 من 2') : tr(context, 'Draft 1 of 2', 'مسودة 1 من 2'),
      children: [
        Panel(
          color: C.goldSoft,
          border: const Color(0xFFE9D3A8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Label(tr(context, 'Your words', 'وصفك')),
              const SizedBox(height: 6),
              Text('"About 60 or 70 loaves of Arabic bread and 2 boxes of croissants. They expire tomorrow."',
                  style: F.body(context, size: 13, color: C.goldInk)),
            ],
          ),
        ),
        Row(children: [Text(tr(context, 'Item', 'العنصر'), style: F.body(context, w: FontWeight.w500)), const SizedBox(width: 8), aiTag(context)]),
        Field(need: Need.required, label: tr(context, 'Name', 'الاسم'), initial: name, maxLength: 100),
        Row(children: [
          FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
          const SizedBox(width: 8),
          if (!_catChanged) aiTag(context),
        ]),
        Choices(
            items: categories(context),
            selected: {_cat},
            onTap: (i) => setState(() {
                  _cat = i;
                  _catChanged = true;
                })),
        if (!widget.ready)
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
        Row(children: [
          FieldTitle(tr(context, 'Unit', 'الوحدة'), need: Need.required),
          const SizedBox(width: 8),
          if (!_unitChanged) aiTag(context),
        ]),
        Choices(
            items: units(context),
            selected: {_unit},
            onTap: (i) => setState(() {
                  _unit = i;
                  _unitChanged = true;
                })),
        if (food) ...[
          Notice(tr(context, '“Tomorrow” isn’t a date. Pick one.', '«غداً» ليس تاريخاً. اختر تاريخاً.'),
              tone: Tone.alert, icon: Icons.help_outline_rounded),
          DateField(
            label: tr(context, 'Expiry date', 'تاريخ الانتهاء'),
            onPicked: (d) => setState(() => _expiry = d),
            need: Need.required,
            error: _tried && expBad ? tr(context, 'Required for food', 'مطلوب للطعام') : null,
          ),
        ],
        _OfferExtras(
          windows: _windows,
          showErrors: _tried,
          expiry: food ? _expiry : null,
          onAvailabilityError: (e) => _availErr = e,
          onUntil: (d) => _until = d,
        ),
        Btn(
          tr(context, 'Confirm & publish', 'تأكيد ونشر'),
          onTap: () async {
            if (qErr != null || expBad || winBad() || _availErr != null) {
              setState(() => _tried = true);
              return;
            }
            final ok = await confirmSheet(context,
                title: tr(context, 'Publish this offer?', 'نشر هذا العرض؟'),
                body: '$name · ${normalizeDigits(_qty)} ${units(context)[_unit]}',
                ok: tr(context, 'Publish', 'نشر'));
            if (!ok) return;
            await OffersApi.confirmDraft('draft-1', {'quantity': normalizeDigits(_qty)}); // TODO(backend): send every field
            if (mounted) setState(() => _done = true);
          },
        ),
        Btn(tr(context, 'Delete draft', 'حذف المسودة'), kind: BtnKind.ghost, onTap: () async {
          final ok = await confirmSheet(context,
              title: tr(context, 'Delete draft?', 'حذف المسودة؟'), ok: tr(context, 'Delete', 'حذف'), danger: true);
          if (!ok) return;
          await OffersApi.deleteDraft('draft-1'); // TODO(backend)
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
  const OfferFormScreen({super.key, this.edit = false});

  @override
  State<OfferFormScreen> createState() => _OfferFormScreenState();
}

class _OfferFormScreenState extends State<OfferFormScreen> {
  DateTime? _until; // availability end, from _OfferExtras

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
          Btn(tr(context, 'View offer', 'عرض العرض'), onTap: () => go(context, OfferDetailScreen(item: _name.trim()))),
        ],
      );
    }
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
          windows: _windows,
          showErrors: _tried,
          expiry: food ? _expiry : null,
          onAvailabilityError: (e) => _availErr = e,
          onUntil: (d) => _until = d,
        ),
        Btn(widget.edit ? tr(context, 'Save changes', 'حفظ التغييرات') : tr(context, 'Publish', 'نشر'), onTap: () async {
          if (nameBad || qErr != null || catBad || expBad || winBad() || _availErr != null) {
            setState(() => _tried = true);
            return;
          }
          if (widget.edit) {
            await OffersApi.updateOffer('offer-1', {}); // TODO(backend): send the changed fields
          } else {
            await OffersApi.createOffer({}); // TODO(backend): send the form fields
          }
          if (mounted) setState(() => _done = true);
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
  const OfferDetailScreen({super.key, this.item = "Za'atar manakeesh", this.status = 0});

  @override
  State<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends State<OfferDetailScreen> {
  late int _status = widget.status;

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
    final p = _pill(context);
    final available = _status == 0;
    final matched = _status == 1;
    return AppPage(
      title: widget.item,
      kicker: tr(context, 'Your offer', 'عرضك'),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: Pill(p.$1, tone: p.$2)),
        if (available)
          RowCard(
            leading: const Icon(Icons.handshake_outlined, color: C.goldInk),
            title: tr(context, '1 match waiting for your reply', 'مطابقة بانتظار ردك'),
            onTap: () => go(context, const DonationsScreen(donor: true, back: true, start: 1)),
          ),
        if (_status >= 1 && _status <= 3 || _status == 6)
          RowCard(
            leading: const Icon(Icons.volunteer_activism_outlined, color: C.goldInk),
            title: tr(context, 'Donation with Tkiyet Um Ali', 'تبرع مع Tkiyet Um Ali'),
            onTap: () => go(
                context,
                DonationScreen(
                  donor: true,
                  item: widget.item,
                  arr: _status == 1 ? 0 : 2,
                  hand: switch (_status) { 2 => 1, 3 => 2, 6 => 3, _ => 0 },
                )),
          ),
        SizedBox(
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
        KvList([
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
        Label(tr(context, 'History', 'السجل')),
        Timeline([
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
        if (available || matched)
          Row(children: [
            if (available) ...[
              Expanded(
                child: Btn(tr(context, 'Edit offer', 'تعديل العرض'), kind: BtnKind.outline, onTap: () async {
                  final ok = await confirmSheet(context,
                      title: tr(context, 'Edit this offer?', 'تعديل هذا العرض؟'),
                      body: tr(context, 'Suggested matches still waiting for an answer will be replaced with new ones after you save.',
                          'الاقتراحات التي لم يُرد عليها بعد ستُستبدل باقتراحات جديدة بعد الحفظ.'),
                      ok: tr(context, 'Edit', 'تعديل'),
                      back: tr(context, 'Not now', 'ليس الآن'));
                  if (ok && context.mounted) go(context, const OfferFormScreen(edit: true));
                }),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Btn(tr(context, 'Cancel offer', 'إلغاء العرض'), kind: BtnKind.danger, onTap: () async {
                final r = await reasonSheet(context,
                    title: tr(context, 'Cancel this offer?', 'إلغاء هذا العرض؟'),
                    body: matched
                        ? tr(context, 'It can’t be undone. The donation with Tkiyet Um Ali is cancelled too, and they see your reason.',
                            'لا يمكن التراجع. يُلغى التبرع مع Tkiyet Um Ali أيضاً، ويرون السبب.')
                        : tr(context, 'It can’t be undone. Matches waiting for an answer are cancelled.',
                            'لا يمكن التراجع. تُلغى المطابقات التي لم يُرد عليها.'),
                    ok: tr(context, 'Cancel offer', 'إلغاء العرض'),
                    back: tr(context, 'Keep it', 'أبقه'),
                    required: false);
                if (r == null) return;
                await OffersApi.cancelOffer('offer-1', r); // TODO(backend)
                if (mounted) setState(() => _status = 4);
              }),
            ),
          ]),
      ],
    );
  }
}
