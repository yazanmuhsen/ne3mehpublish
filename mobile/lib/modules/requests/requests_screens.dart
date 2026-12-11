import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../donations/donations_screens.dart';
import '../offers/offers_screens.dart';
import 'requests_api.dart';

// ---------------------------------------------------------------------------
// New request / edit (FR-CNM-02, 03, 04, 06; PFR-CNM-03)
// ---------------------------------------------------------------------------

class NewRequestScreen extends StatefulWidget {
  final bool edit;
  /// A confirmed donation exists: item, category and unit are locked and the
  /// quantity can't go below what's already matched (FR-CNM-04).
  final int matched;
  const NewRequestScreen({super.key, this.edit = false, this.matched = 0});

  @override
  State<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends State<NewRequestScreen> {
  late int? _cat = widget.edit ? 0 : null;
  late int _unit = widget.edit ? 2 : 0;
  late int _urg = widget.edit ? 2 : 0;
  late String _qty = widget.edit ? '5' : '';
  String _name = '';
  late DateTime? _neededBy = widget.edit ? DateTime(2026, 12, 4) : null;
  late DateTime? _openUntil = widget.edit ? DateTime(2026, 12, 3) : null;
  final Set<int> _handling = {};
  late final List<TimeWindow> _windows = [
    widget.edit
        ? TimeWindow(date: DateTime(2026, 12, 2), start: const TimeOfDay(hour: 17, minute: 0), end: const TimeOfDay(hour: 20, minute: 0))
        : TimeWindow(),
  ];
  bool _tried = false;
  bool _done = false;

  bool get _locked => widget.edit && widget.matched > 0;

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return AppPage(
        title: widget.edit ? tr(context, 'Saved', 'تم الحفظ') : tr(context, 'Posted', 'تم النشر'),
        children: [
          Done(widget.edit ? tr(context, 'Changes saved', 'تم حفظ التغييرات') : tr(context, 'Request is posted', 'تم نشر الطلب'),
              sub: tr(context, 'The AI is looking for offers that fit.', 'يبحث الذكاء الاصطناعي عن عروض مناسبة.')),
          Btn(tr(context, 'View request', 'عرض الطلب'), onTap: () => go(context, const RequestDetailScreen())),
        ],
      );
    }
    final min = widget.matched > 0 ? widget.matched.toDouble() : null;
    var qErr = qtyError(context, _qty, _unit);
    final q = double.tryParse(normalizeDigits(_qty.trim()));
    if (qErr == null && min != null && q != null && q < min) {
      qErr = tr(context, 'At least ${widget.matched} (already matched)', '${widget.matched} على الأقل (مطابَق بالفعل)');
    }
    final n = _name.trim().length;
    final nameBad = n > 0 && n < 2;
    final nbBad = _urg == 2 && _neededBy == null;
    final ouMissing = _openUntil == null;
    final ouAfterNb = _openUntil != null && _neededBy != null && _openUntil!.isAfter(_neededBy!);
    bool winBad() => windowErrors(context, _windows, last: _neededBy).any((e) => e != null);
    String? err(bool bad, String en, String ar) => _tried && bad ? tr(context, en, ar) : null;
    return AppPage(
      center: true,
      title: widget.edit ? tr(context, 'Edit request', 'تعديل الطلب') : tr(context, 'New request', 'طلب جديد'),
      children: [
        if (_locked)
          Notice(
              tr(context, 'A donation is already confirmed, so item, category and unit are locked, and the quantity can’t go below ${widget.matched}.',
                  'يوجد تبرع مؤكد، لذا العنصر والفئة والوحدة مقفلة، ولا يمكن أن تقل الكمية عن ${widget.matched}.'),
              icon: Icons.lock_outline_rounded),
        FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
        if (_locked)
          Text('🔒 ${categories(context)[_cat!]}', style: F.body(context, w: FontWeight.w600))
        else
          Choices(items: categories(context), selected: {if (_cat != null) _cat!}, onTap: (i) => setState(() => _cat = i)),
        if (_tried && _cat == null)
          Text(tr(context, 'Choose a category', 'اختر فئة'), style: F.body(context, size: 12, color: C.alert)),
        Field(
          label: tr(context, 'Item', 'العنصر'),
          maxLength: 100,
          need: Need.optional,
          initial: widget.edit ? 'Hot meals' : null,
          enabled: !_locked,
          onChanged: (v) => setState(() => _name = v),
          error: err(nameBad, '2 to 100 characters', 'من 2 إلى 100 حرف'),
        ),
        Field(
          label: tr(context, 'Quantity', 'الكمية'),
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          initial: _qty,
          onChanged: (v) => setState(() => _qty = v),
          error: _tried ? qErr : null,
          need: Need.required,
        ),
        FieldTitle(tr(context, 'Unit', 'الوحدة'), need: Need.required),
        if (_locked)
          Text('🔒 ${units(context)[_unit]}', style: F.body(context, w: FontWeight.w600))
        else
          Choices(items: units(context), selected: {_unit}, onTap: (i) => setState(() => _unit = i)),
        FieldTitle(tr(context, 'Urgency', 'الاستعجال'), need: Need.required),
        Seg(
          items: [tr(context, 'Low', 'منخفض'), tr(context, 'Medium', 'متوسط'), tr(context, 'High', 'عالٍ')],
          index: _urg,
          onChanged: (i) => setState(() => _urg = i),
        ),
        DateField(
          label: tr(context, 'Needed by', 'مطلوب قبل'),
          need: _urg == 2 ? Need.required : Need.optional,
          initial: _neededBy,
          key: ValueKey('nb${_urg == 2}'),
          onPicked: (d) => setState(() => _neededBy = d),
          error: err(nbBad, 'Required for High urgency', 'مطلوب للاستعجال العالي'),
        ),
        DateField(
          label: tr(context, 'Open until', 'مفتوح حتى'),
          need: Need.required,
          initial: _openUntil,
          last: _neededBy,
          help: tr(context, 'On or before the needed-by date. After it, the request expires.',
              'في تاريخ الحاجة أو قبله. بعده ينتهي الطلب.'),
          onPicked: (d) => setState(() => _openUntil = d),
          error: _tried && ouMissing
              ? tr(context, 'Pick a date', 'اختر التاريخ')
              : (_tried && ouAfterNb ? tr(context, 'Must be on or before needed-by', 'يجب أن يكون في تاريخ الحاجة أو قبله') : null),
        ),
        LocationField(label: tr(context, 'Delivery / collection location', 'موقع التسليم / الاستلام')),
        FieldTitle(tr(context, 'Collection times', 'أوقات الاستلام'), need: Need.required),
        WindowsEditor(windows: _windows, showErrors: _tried, last: _neededBy),
        FieldTitle(tr(context, 'We need', 'نحتاج'), need: Need.optional),
        Choices(
          items: [tr(context, 'Refrigerated', 'مبرّد'), tr(context, 'Sealed packaging', 'تغليف محكم'), tr(context, 'Fits a passenger car', 'يتسع في سيارة ركاب')],
          selected: _handling,
          onTap: (i) => setState(() => _handling.contains(i) ? _handling.remove(i) : _handling.add(i)),
        ),
        Text(tr(context, 'An offer meets a need only when the business answered Yes.', 'يستوفي العرض الشرط فقط إذا أجابت الشركة بنعم.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        Field(label: tr(context, 'Notes', 'ملاحظات'), maxLines: 3, maxLength: 500, need: Need.optional),
        Btn(widget.edit ? tr(context, 'Save changes', 'حفظ التغييرات') : tr(context, 'Post request', 'انشر الطلب'), onTap: () async {
          if (qErr != null || nbBad || _cat == null || nameBad || ouMissing || ouAfterNb || winBad()) {
            setState(() => _tried = true);
            return;
          }
          if (widget.edit) {
            await RequestsApi.updateRequest('request-1', {}); // TODO(backend): send the changed fields
          } else {
            await RequestsApi.createRequest({}); // TODO(backend): send the form fields
          }
          if (mounted) setState(() => _done = true);
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Request detail (PFR-CNM-01): requested / matched / remaining, confirmed
// donations, open-match count, history, allowed actions
// ---------------------------------------------------------------------------

class RequestDetailScreen extends StatefulWidget {
  final String item;
  /// 0 Open, 1 Matched, 2 Fulfilled, 3 Closed, 4 Expired
  final int status;
  const RequestDetailScreen({super.key, this.item = 'Hot meals', this.status = 0});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  late int _status = widget.status;

  @override
  Widget build(BuildContext context) {
    final breakfast = widget.item == 'Breakfast items';
    // (requested, matched, unit) per sample request
    final (int, int, String) q = switch (widget.item) {
      'Breakfast items' => (65, 65, tr(context, 'pieces', 'قطع')),
      'Rice & lentils' => (50, 0, tr(context, 'kg', 'كغ')),
      'Hygiene kits' => (20, 20, tr(context, 'pieces', 'قطع')),
      'School bags' => (15, 6, tr(context, 'pieces', 'قطع')),
      'Blankets' => (40, 10, tr(context, 'pieces', 'قطع')),
      _ => (5, 3, tr(context, 'boxes', 'صناديق')),
    };
    final (String, Tone) pill = switch (_status) {
      1 => (tr(context, 'Fully covered', 'مغطّى بالكامل'), Tone.gold),
      2 => (tr(context, 'Fulfilled', 'مكتمل'), Tone.green),
      3 => (tr(context, 'Closed', 'مغلق'), Tone.mist),
      4 => (tr(context, 'Expired', 'منتهي'), Tone.mist),
      _ => (tr(context, 'Posted', 'منشور'), Tone.sky),
    };
    final open = _status == 0;
    final canClose = _status == 0 || _status == 1;
    final hot = widget.item == 'Hot meals';
    return AppPage(
      title: widget.item,
      kicker: tr(context, 'Your request', 'طلبك'),
      children: [
        Row(children: [
          Pill(pill.$1, tone: pill.$2),
          const SizedBox(width: 8),
          if (hot) Pill(tr(context, 'High', 'عالٍ'), tone: Tone.alert) else Pill(tr(context, 'Medium', 'متوسط'), tone: Tone.gold),
        ]),
        Panel(
          child: Column(
            children: [
              Tiles([
                Tile('${q.$1}', tr(context, 'requested · ${q.$3}', 'مطلوب · ${q.$3}')),
                Tile('${q.$2}', tr(context, 'matched', 'مُطابَق')),
                Tile('${q.$1 - q.$2}', tr(context, 'still needed', 'متبقٍ'), highlight: open),
              ]),
              const SizedBox(height: 12),
              Bar(q.$1 == 0 ? 0 : q.$2 / q.$1, height: 8),
            ],
          ),
        ),
        if (open && hot)
          RowCard(
            leading: const Icon(Icons.handshake_outlined, color: C.goldInk),
            title: tr(context, '3 matches: 2 need your reply', '3 مطابقات: 2 بانتظار ردك'),
            onTap: () => go(context, const DonationsScreen(donor: false, back: true, start: 1)),
          ),
        if (q.$2 > 0) ...[
          Label(tr(context, 'Confirmed donations', 'التبرعات المؤكدة')),
          if (breakfast) ...[
            RowCard(
              title: 'Yogurt cups · 40',
              sub: 'Al-Reef Bakery',
              pill: Pill(tr(context, 'Picked up', 'تم الاستلام'), tone: Tone.gold),
              onTap: () => go(context, const DonationScreen(donor: false, item: 'Yogurt cups', offered: 40, unit: 1, arr: 2, hand: 4)),
            ),
            RowCard(
              title: 'Fresh bread · 25',
              sub: 'Green Basket Market',
              pill: Pill(tr(context, 'Accepted', 'مقبول'), tone: Tone.gold),
              onTap: () => go(context,
                  const DonationScreen(donor: false, item: 'Fresh bread', other: 'Green Basket Market', offered: 25, unit: 1, arr: 3)),
            ),
          ] else
            RowCard(
              title: hot ? 'Mujaddara · 3' : '${widget.item} · ${q.$2}',
              sub: hot ? 'Sahtain Restaurant' : 'Green Basket Market',
              pill: hot
                  ? Pill(tr(context, 'Under review', 'قيد المراجعة'), tone: Tone.alert)
                  : Pill(tr(context, 'Done', 'تم'), tone: Tone.green),
              onTap: () => go(
                  context,
                  hot
                      ? const DonationScreen(donor: false, item: 'Mujaddara', other: 'Sahtain Restaurant', arr: 2, hand: 3)
                      : DonationScreen(donor: false, item: widget.item, other: 'Green Basket Market', offered: q.$2, unit: 1, arr: 2, hand: 2, rated: true)),
            ),
        ],
        KvList([
          (tr(context, 'Category', 'الفئة'), hot ? tr(context, 'Cooked food', 'طعام مطبوخ') : tr(context, 'Packaged food', 'طعام معلّب')),
          (tr(context, 'Needed by', 'مطلوب قبل'), tr(context, '4 Dec', '4 ديسمبر')),
          (tr(context, 'Open until', 'مفتوح حتى'), tr(context, '3 Dec', '3 ديسمبر')),
          (tr(context, 'We need', 'نحتاج'), tr(context, 'Sealed packaging', 'تغليف محكم')),
          (tr(context, 'Collection times', 'أوقات الاستلام'), tr(context, '2 Dec · 5–8 PM', '2 ديسمبر · 5–8 م')),
          (tr(context, 'Location', 'الموقع'), tr(context, 'Tkiyet Um Ali, Al-Hashmi St', 'Tkiyet Um Ali، شارع الهاشمي')),
        ]),
        Label(tr(context, 'History', 'السجل')),
        Timeline([
          (tr(context, 'Posted', 'نُشر'), tr(context, '1 Dec · 9:15 AM', '1 ديسمبر · 9:15 ص')),
          if (q.$2 > 0) (tr(context, 'Donation confirmed · ${q.$2} counted', 'تأكيد تبرع · ${q.$2} محسوبة'), tr(context, '1 Dec · 1:42 PM', '1 ديسمبر · 1:42 م')),
          if (_status == 2) (tr(context, 'Fulfilled', 'اكتمل'), tr(context, '20 Nov', '20 نوفمبر')),
          if (_status == 3) (tr(context, 'Closed', 'أُغلق'), tr(context, 'Now', 'الآن')),
          if (_status == 4) (tr(context, 'Expired (open-until date passed)', 'انتهى (مضى تاريخ «مفتوح حتى»)'), tr(context, '25 Nov', '25 نوفمبر')),
        ]),
        if (_status == 1)
          Text(tr(context, 'Fully covered, so it can’t be edited. You can still close it.', 'مغطّى بالكامل، فلا يمكن تعديله. ما زال بإمكانك إغلاقه.'),
              textAlign: TextAlign.center, style: F.body(context, size: 12, color: C.muted)),
        // Edit only while Open; close from Open or Matched (FR-CNM-04).
        if (canClose)
          Row(children: [
            if (open) ...[
              Expanded(
                child: Btn(tr(context, 'Edit request', 'تعديل الطلب'), kind: BtnKind.outline, onTap: () async {
                  final ok = await confirmSheet(context,
                      title: tr(context, 'Edit this request?', 'تعديل هذا الطلب؟'),
                      body: tr(context, 'Suggested matches still waiting for an answer will be replaced with new ones after you save. Confirmed donations stay as they are.',
                          'الاقتراحات التي لم يُرد عليها بعد ستُستبدل باقتراحات جديدة بعد الحفظ. التبرعات المؤكدة تبقى كما هي.'),
                      ok: tr(context, 'Edit', 'تعديل'),
                      back: tr(context, 'Not now', 'ليس الآن'));
                  if (ok && context.mounted) go(context, NewRequestScreen(edit: true, matched: q.$2));
                }),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Btn(tr(context, 'Close request', 'إغلاق الطلب'), kind: BtnKind.danger, onTap: () async {
                final r = await reasonSheet(context,
                    title: tr(context, 'No longer need this?', 'لم تعد بحاجة لهذا؟'),
                    body: tr(context, 'The request closes for good and can’t be reopened. Donations already confirmed will still arrive.',
                        'سيُغلق الطلب نهائياً ولا يمكن إعادة فتحه. التبرعات المؤكدة ستصل كما هو متفق.'),
                    ok: tr(context, 'Close request', 'إغلاق الطلب'),
                    back: tr(context, 'Keep it open', 'أبقه مفتوحاً'),
                    required: false);
                if (r == null) return;
                await RequestsApi.closeRequest('request-1', r); // TODO(backend)
                if (mounted) setState(() => _status = 3);
              }),
            ),
          ]),
      ],
    );
  }
}
