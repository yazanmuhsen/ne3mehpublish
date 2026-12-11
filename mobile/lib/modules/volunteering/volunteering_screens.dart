import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'volunteering_api.dart';

// ---------------------------------------------------------------------------
// Charity: my opportunities + post a new one
// ---------------------------------------------------------------------------

class VolunteeringScreen extends StatelessWidget {
  final bool back;
  const VolunteeringScreen({super.key, this.back = true});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      back: back,
      center: true,
      title: tr(context, 'Volunteers', 'التطوع'),
      children: [
        Btn(tr(context, 'Ask for volunteers', 'اطلب متطوعين'),
            icon: Icons.add_rounded, strong: true, onTap: () => go(context, const NewOpportunityScreen())),
        Label(tr(context, 'Your posts', 'منشوراتك')),
        RowCard(
          title: tr(context, 'Food box packing', 'تعبئة صناديق الطعام'),
          sub: tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م'),
          note: tr(context, '12 of 20 accepted · 2 waiting', '12 من 20 مقبولون · 2 بانتظار'),
          pill: Pill(tr(context, 'Open', 'مفتوحة'), tone: Tone.sky),
          onTap: () => go(context, const OpportunityScreen()),
        ),
        RowCard(
          title: tr(context, 'Kitchen help', 'مساعدة في المطبخ'),
          sub: tr(context, 'Fri 11 Dec · 10 AM–2 PM', 'الجمعة 11 ديسمبر · 10 ص–2 م'),
          note: tr(context, '10 of 10 accepted', '10 من 10 مقبولون'),
          pill: Pill(tr(context, 'Filled', 'مكتملة العدد'), tone: Tone.gold),
          onTap: () => go(context, const OpportunityScreen(title: 'Kitchen help', filled: true)),
        ),
        RowCard(
          title: tr(context, 'Winter clothes drive', 'حملة ملابس الشتاء'),
          sub: tr(context, 'Mon 30 Nov · ended', 'الاثنين 30 نوفمبر · انتهت'),
          note: tr(context, 'Record who came', 'سجّل الحضور'),
          pill: Pill(tr(context, 'Filled', 'مكتملة العدد'), tone: Tone.gold),
          onTap: () => go(context, const OpportunityScreen(title: 'Winter clothes drive', ended: true, filled: true)),
        ),
        RowCard(
          title: tr(context, 'Clothing sort', 'فرز الملابس'),
          sub: tr(context, 'Sat 7 Nov · 14 attended', 'السبت 7 نوفمبر · حضر 14'),
          pill: Pill(tr(context, 'Completed', 'منجزة'), tone: Tone.green),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Charity: ask for volunteers / edit (FR-USVR-01, 02, 09)
// ---------------------------------------------------------------------------

class NewOpportunityScreen extends StatefulWidget {
  /// Editing an existing Open or Filled opportunity before its date.
  final bool edit;
  /// Accepted participants so far; volunteers needed can't go below it.
  final int accepted;
  const NewOpportunityScreen({super.key, this.edit = false, this.accepted = 0});

  @override
  State<NewOpportunityScreen> createState() => _NewOpportunityScreenState();
}

class _NewOpportunityScreenState extends State<NewOpportunityScreen> {
  late String _title = widget.edit ? 'Food box packing' : '';
  late String _what = widget.edit ? 'Pack food boxes for 150 families.' : '';
  late String _resp = widget.edit ? 'Packing, labelling, loading the van.' : '';
  late String _needed = widget.edit ? '20' : '';
  late DateTime? _date = widget.edit ? DateTime(2026, 12, 5) : null;
  late TimeOfDay? _start = widget.edit ? const TimeOfDay(hour: 9, minute: 0) : null;
  late TimeOfDay? _end = widget.edit ? const TimeOfDay(hour: 13, minute: 0) : null;
  String _age = '';
  bool _tried = false;
  bool _posted = false;

  @override
  Widget build(BuildContext context) {
    if (_posted) {
      return AppPage(
        title: widget.edit ? tr(context, 'Saved', 'تم الحفظ') : tr(context, 'Posted', 'تم النشر'),
        children: [
          Done(widget.edit ? tr(context, 'Changes saved', 'تم حفظ التغييرات') : tr(context, 'Posted', 'تم النشر'),
              sub: widget.edit
                  ? tr(context, 'Groups that applied were told about any change of date, time or place.',
                      'تم إبلاغ المجموعات المتقدمة بأي تغيير في التاريخ أو الوقت أو المكان.')
                  : tr(context, 'Universities, schools and groups can now apply.', 'يمكن للجامعات والمدارس والمجموعات التقدم الآن.')),
          Btn(tr(context, 'View', 'عرض'), onTap: () => go(context, const OpportunityScreen())),
        ],
      );
    }
    final t = _title.trim().length;
    final titleBad = t < 5 || t > 100;
    final whatBad = _what.trim().isEmpty;
    final respBad = _resp.trim().isEmpty;
    final n = int.tryParse(normalizeDigits(_needed.trim()));
    final min = widget.accepted < 1 ? 1 : widget.accepted;
    final neededBad = n == null || n < min || n > 500;
    final dateBad = _date == null;
    final timeBad = _start == null || _end == null || (_end!.hour * 60 + _end!.minute) <= (_start!.hour * 60 + _start!.minute);
    final ageN = _age.trim().isEmpty ? null : int.tryParse(normalizeDigits(_age.trim()));
    final ageBad = _age.trim().isNotEmpty && (ageN == null || ageN < 5 || ageN > 99);
    String? err(bool bad, String en, String ar) => _tried && bad ? tr(context, en, ar) : null;

    return AppPage(
      center: true,
      title: widget.edit ? tr(context, 'Edit opportunity', 'تعديل الفرصة') : tr(context, 'Ask for volunteers', 'اطلب متطوعين'),
      children: [
        if (widget.edit)
          Notice(
              tr(context, 'If you change the date, time or place, every group that applied is told.',
                  'إذا غيّرت التاريخ أو الوقت أو المكان، تُبلَّغ كل مجموعة متقدمة.'),
              icon: Icons.info_outline_rounded),
        Field(
          label: tr(context, 'Title', 'العنوان'),
          maxLength: 100,
          need: Need.required,
          initial: _title,
          onChanged: (v) => setState(() => _title = v),
          error: err(titleBad, '5 to 100 characters', 'من 5 إلى 100 حرف'),
        ),
        Field(
          label: tr(context, 'What volunteers do', 'ماذا يفعل المتطوعون'),
          maxLines: 3,
          maxLength: 1000,
          need: Need.required,
          initial: _what,
          onChanged: (v) => setState(() => _what = v),
          error: err(whatBad, 'Describe the activity', 'صِف النشاط'),
        ),
        Field(
          label: tr(context, 'Responsibilities', 'المسؤوليات'),
          maxLines: 3,
          maxLength: 1000,
          need: Need.required,
          initial: _resp,
          onChanged: (v) => setState(() => _resp = v),
          error: err(respBad, 'List the responsibilities', 'اذكر المسؤوليات'),
        ),
        Field(
          label: tr(context, 'Volunteers needed', 'عدد المتطوعين'),
          keyboard: TextInputType.number,
          need: Need.required,
          initial: _needed,
          onChanged: (v) => setState(() => _needed = v),
          help: widget.accepted > 0
              ? tr(context, '${widget.accepted} already accepted, so at least ${widget.accepted}', 'قُبل ${widget.accepted} بالفعل، لذا ${widget.accepted} على الأقل')
              : tr(context, '1 to 500', 'من 1 إلى 500'),
          error: err(neededBad, '$min to 500', 'من $min إلى 500'),
        ),
        DateField(
          label: tr(context, 'Date', 'التاريخ'),
          need: Need.required,
          initial: _date,
          onPicked: (d) => setState(() => _date = d),
          error: err(dateBad, 'Pick a date', 'اختر التاريخ'),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TimeField(
              label: tr(context, 'Start', 'البداية'),
              need: Need.required,
              initial: _start,
              onPicked: (v) => setState(() => _start = v),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TimeField(
              label: tr(context, 'End', 'النهاية'),
              need: Need.required,
              initial: _end,
              onPicked: (v) => setState(() => _end = v),
            ),
          ),
        ]),
        if (_tried && timeBad)
          Text(tr(context, 'Pick a start and an end after it, on the same day', 'اختر بداية ونهاية بعدها في اليوم نفسه'),
              style: F.body(context, size: 12, color: C.alert)),
        LocationField(label: tr(context, 'Location', 'الموقع')),
        Field(label: tr(context, 'Skills', 'المهارات'), maxLines: 2, maxLength: 300, need: Need.optional),
        Field(
          label: tr(context, 'Minimum age', 'الحد الأدنى للعمر'),
          keyboard: TextInputType.number,
          need: Need.optional,
          onChanged: (v) => setState(() => _age = v),
          error: err(ageBad, '5 to 99', 'من 5 إلى 99'),
        ),
        Btn(widget.edit ? tr(context, 'Save changes', 'حفظ التغييرات') : tr(context, 'Post', 'نشر'), onTap: () async {
          if (titleBad || whatBad || respBad || neededBad || dateBad || timeBad || ageBad) {
            setState(() => _tried = true);
            return;
          }
          if (widget.edit) {
            await VolunteeringApi.updateOpportunity('opportunity-1', {}); // TODO(backend): send the changed fields
          } else {
            await VolunteeringApi.createOpportunity({}); // TODO(backend): send the form fields
          }
          if (mounted) setState(() => _posted = true);
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Charity: applications and attendance (FR-USVR-07, 09, 10)
// ---------------------------------------------------------------------------

class OpportunityScreen extends StatefulWidget {
  final String title;
  /// The end time has passed: attendance can be recorded.
  final bool ended;
  final bool filled;
  const OpportunityScreen({super.key, this.title = 'Food box packing', this.ended = false, this.filled = false});

  @override
  State<OpportunityScreen> createState() => _OpportunityScreenState();
}

class _OpportunityScreenState extends State<OpportunityScreen> {
  late final int _needed = widget.filled ? 10 : 20;
  // name, kind, participants
  late final List<(String, int, int)> _apps = widget.filled
      ? const [('Amman Valley University', 0, 5), ('Helping Hands Group', 1, 5)]
      : const [
          ('Amman Valley University', 0, 6),
          ('Helping Hands Group', 1, 5),
          ('Al-Yasmeen School', 2, 8),
          ('Northgate College', 0, 4),
        ];
  // 0 pending, 1 accepted, 2 rejected
  late final Map<int, int> _st = widget.filled ? {0: 1, 1: 1} : {0: 0, 1: 0, 2: 1, 3: 1};
  late final Map<int, String> _attended = {
    for (var i = 0; i < _apps.length; i++) i: '${_apps[i].$3}',
  };
  bool _completed = false;
  bool _tried = false;

  int get _accepted {
    var n = 0;
    for (var i = 0; i < _apps.length; i++) {
      if (_st[i] == 1) n += _apps[i].$3;
    }
    return n;
  }

  String _kind(BuildContext c, int k) => switch (k) {
        0 => tr(c, 'University', 'جامعة'),
        1 => tr(c, 'Independent group', 'مجموعة مستقلة'),
        _ => tr(c, 'School', 'مدرسة'),
      };

  Future<void> _accept(int i) async {
    if (_accepted + _apps[i].$3 > _needed) {
      final ok = await confirmSheet(context,
          title: tr(context, 'More than you need', 'أكثر من العدد المطلوب'),
          body: tr(context, 'This makes ${_accepted + _apps[i].$3} people for $_needed places.',
              'سيصبح العدد ${_accepted + _apps[i].$3} لـ $_needed مكاناً.'),
          ok: tr(context, 'Accept anyway', 'اقبل على أي حال'));
      if (!ok) return;
    }
    await VolunteeringApi.acceptApplication('application-$i'); // TODO(backend)
    if (mounted) setState(() => _st[i] = 1);
  }

  @override
  Widget build(BuildContext context) {
    final filled = _accepted >= _needed;
    final status = _completed
        ? Pill(tr(context, 'Completed', 'منجزة'), tone: Tone.green)
        : filled
            ? Pill(tr(context, 'Filled', 'مكتملة العدد'), tone: Tone.gold)
            : Pill(tr(context, 'Open', 'مفتوحة'), tone: Tone.sky);
    final when = widget.ended
        ? tr(context, 'Mon 30 Nov · 9 AM–1 PM', 'الاثنين 30 نوفمبر · 9 ص–1 م')
        : widget.filled
            ? tr(context, 'Fri 11 Dec · 10 AM–2 PM', 'الجمعة 11 ديسمبر · 10 ص–2 م')
            : tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م');
    bool attBad(int i) {
      final v = int.tryParse(normalizeDigits(_attended[i] ?? ''));
      return v == null || v < 0 || v > _apps[i].$3;
    }

    return AppPage(
      title: widget.title,
      kicker: when,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: status),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(tr(context, 'Accepted', 'المقبولون'), style: F.body(context))),
                Text('$_accepted / $_needed', style: F.number(context, size: 18)),
              ]),
              const SizedBox(height: 10),
              Bar(_accepted / _needed > 1 ? 1 : _accepted / _needed, height: 8),
            ],
          ),
        ),
        if (!widget.ended) ...[
          Label(tr(context, 'Applications', 'الطلبات')),
          for (var i = 0; i < _apps.length; i++)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_apps[i].$1, style: F.body(context, w: FontWeight.w600)),
                          Text('${_kind(context, _apps[i].$2)} · ${tr(context, '${_apps[i].$3} people', '${_apps[i].$3} أشخاص')}',
                              style: F.body(context, size: 12.5, color: C.muted)),
                        ],
                      ),
                    ),
                    Pill(
                      _st[i] == 1
                          ? tr(context, 'Accepted', 'مقبول')
                          : _st[i] == 2
                              ? tr(context, 'Rejected', 'مرفوض')
                              : tr(context, 'Pending', 'قيد الانتظار'),
                      tone: _st[i] == 1 ? Tone.sky : (_st[i] == 2 ? Tone.mist : Tone.gold),
                    ),
                  ]),
                  if (_st[i] == 1) ...[
                    const SizedBox(height: 6),
                    Text(tr(context, 'Contact: Lina Saleh · +962 79 555 0142', 'التواصل: لينا صالح · ‎+962 79 555 0142'),
                        style: F.body(context, size: 12.5, color: C.skyInk)),
                  ],
                  if (_st[i] == 0) ...[
                    const SizedBox(height: 12),
                    BtnPair(
                      Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
                        final r = await reasonSheet(context,
                            title: tr(context, 'Reject this application?', 'رفض هذا الطلب؟'),
                            ok: tr(context, 'Reject', 'رفض'),
                            required: false);
                        if (r == null) return;
                        await VolunteeringApi.rejectApplication('application-$i', r); // TODO(backend)
                        if (mounted) setState(() => _st[i] = 2);
                      }),
                      Btn(tr(context, 'Accept', 'قبول'), onTap: () => _accept(i)),
                    ),
                  ],
                ],
              ),
            ),
          Text(tr(context, 'Attendance can be recorded after it ends.', 'يمكن تسجيل الحضور بعد انتهائها.'),
              textAlign: TextAlign.center, style: F.body(context, size: 12, color: C.muted)),
          BtnPair(
            Btn(tr(context, 'Edit', 'تعديل'),
                kind: BtnKind.outline, onTap: () => go(context, NewOpportunityScreen(edit: true, accepted: _accepted))),
            Btn(tr(context, 'Cancel it', 'إلغاء'), kind: BtnKind.danger, onTap: () async {
              final r = await reasonSheet(context,
                  title: tr(context, 'Cancel this opportunity?', 'إلغاء هذه الفرصة؟'),
                  body: tr(context, 'Every group that applied is told, with your reason.', 'تُبلَّغ كل مجموعة متقدمة بالسبب.'),
                  ok: tr(context, 'Cancel it', 'ألغِها'),
                  back: tr(context, 'Keep it', 'أبقها'));
              if (r == null) return;
              await VolunteeringApi.cancelOpportunity('opportunity-1', r); // TODO(backend)
              if (context.mounted) Navigator.of(context).maybePop();
            }),
          ),
        ],
        if (widget.ended && !_completed) ...[
          Label(tr(context, 'Who came?', 'من حضر؟')),
          for (var i = 0; i < _apps.length; i++)
            if (_st[i] == 1)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_apps[i].$1, style: F.body(context, w: FontWeight.w600)),
                        Text(tr(context, 'Offered ${_apps[i].$3}', 'عرضوا ${_apps[i].$3}'),
                            style: F.body(context, size: 12, color: C.muted)),
                      ]),
                    ),
                    SizedBox(
                      width: 80,
                      child: TextFormField(
                        initialValue: _attended[i],
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (v) => setState(() => _attended[i] = v),
                        decoration: fieldDeco(),
                      ),
                    ),
                  ]),
                  if (_tried && attBad(i))
                    Text(tr(context, '0 to ${_apps[i].$3}', 'من 0 إلى ${_apps[i].$3}'),
                        style: F.body(context, size: 12, color: C.alert)),
                ]),
              ),
          Btn(tr(context, 'Mark completed', 'تحديد كمنجزة'), onTap: () async {
            final bad = [for (var i = 0; i < _apps.length; i++) if (_st[i] == 1 && attBad(i)) i];
            if (bad.isNotEmpty) {
              setState(() => _tried = true);
              return;
            }
            await VolunteeringApi.completeOpportunity('opportunity-1', {
              for (var i = 0; i < _apps.length; i++)
                if (_st[i] == 1) 'application-$i': int.parse(normalizeDigits(_attended[i]!)),
            }); // TODO(backend)
            if (mounted) setState(() => _completed = true);
          }),
        ],
        if (_completed) Done(tr(context, 'Completed', 'منجزة'), sub: tr(context, 'Attendance saved.', 'تم حفظ الحضور.')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Volunteer provider: browse + my applications (FR-USVR-04, 11)
// ---------------------------------------------------------------------------

class OpportunitiesScreen extends StatefulWidget {
  const OpportunitiesScreen({super.key});

  @override
  State<OpportunitiesScreen> createState() => _OpportunitiesScreenState();
}

class _OpportunitiesScreenState extends State<OpportunitiesScreen> {
  int _tab = 0;
  DateTime? _from, _to;
  int _km = 0; // 0 any distance, else the limit in km

  bool get _filtered => _from != null || _to != null || _km > 0;

  Future<void> _openFilters() async {
    DateTime? from = _from, to = _to;
    var km = _km;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(
        builder: (s, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(s, 'Filter', 'تصفية'), style: F.display(s, size: 24)),
                const SizedBox(height: 14),
                FieldTitle(tr(s, 'Dates', 'التواريخ'), need: Need.optional),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: DateField(label: tr(s, 'From', 'من'), initial: from, onPicked: (d) => from = d)),
                  const SizedBox(width: 10),
                  Expanded(child: DateField(label: tr(s, 'To', 'إلى'), initial: to, onPicked: (d) => to = d)),
                ]),
                const SizedBox(height: 14),
                FieldTitle(tr(s, 'Distance from your pin', 'المسافة من موقعك'), need: Need.optional),
                const SizedBox(height: 8),
                Choices(
                  items: [tr(s, 'Any', 'أي مسافة'), tr(s, '5 km', '5 كم'), tr(s, '10 km', '10 كم'), tr(s, '25 km', '25 كم')],
                  selected: {[0, 5, 10, 25].indexOf(km)},
                  onTap: (i) => set(() => km = [0, 5, 10, 25][i]),
                ),
                const SizedBox(height: 18),
                Btn(tr(s, 'Show results', 'عرض النتائج'), onTap: () => Navigator.pop(s, true)),
                Btn(tr(s, 'Clear', 'مسح'), kind: BtnKind.ghost, onTap: () {
                  from = null;
                  to = null;
                  km = 0;
                  Navigator.pop(s, true);
                }),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      // TODO(backend): GET /opportunities?q=…&from=…&to=…&maxKm=…  (soonest first)
      setState(() {
        _from = from;
        _to = to;
        _km = km;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // (title, charity, km, date, spots left)
    final all = [
      (tr(context, 'Food box packing', 'تعبئة صناديق الطعام'), 'Tkiyet Um Ali', 3, tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م'), 8),
      (tr(context, 'Iftar meal serving', 'تقديم وجبات'), 'Dar Al-Hanan', 9, tr(context, 'Thu 10 Dec · 4–8 PM', 'الخميس 10 ديسمبر · 4–8 م'), 15),
      (tr(context, 'Toy sorting', 'فرز الألعاب'), 'Al-Amal Society', 6, tr(context, 'Sat 19 Dec · 10 AM–1 PM', 'السبت 19 ديسمبر · 10 ص–1 م'), 6),
    ];
    final shown = all.where((o) => _km == 0 || o.$3 <= _km).toList();
    final summary = [
      if (_from != null || _to != null) '${_from == null ? '…' : fmtDate(_from!)} – ${_to == null ? '…' : fmtDate(_to!)}',
      if (_km > 0) tr(context, 'within $_km km', 'ضمن $_km كم'),
    ].join(' · ');
    return AppPage(
      back: false,
      center: true,
      title: tr(context, 'Volunteer', 'التطوع'),
      children: [
        Seg(
          items: [tr(context, 'Opportunities', 'الفرص'), tr(context, 'My applications', 'طلباتي')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (_tab == 0) ...[
          TextField(
            style: F.body(context),
            decoration: fieldDeco(
              hint: tr(context, 'Search', 'بحث'),
              suffix: const Icon(Icons.search_rounded, color: C.goldInk),
            ),
          ),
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
              child: Text(_filtered ? summary : tr(context, 'Soonest first', 'الأقرب موعداً أولاً'),
                  style: F.body(context, size: 12.5, color: C.muted)),
            ),
          ]),
          if (shown.isEmpty) EmptyBox(tr(context, 'No opportunities match', 'لا توجد فرص مطابقة')),
          for (final o in shown)
            RowCard(
              title: o.$1,
              sub: '${o.$2} · ~${o.$3} ${tr(context, 'km', 'كم')}',
              note: '${o.$4} · ${tr(context, '${o.$5} spots left', 'بقي ${o.$5} أماكن')}',
              onTap: () => go(context, ApplyScreen(title: o.$1, org: o.$2)),
            ),
        ],
        if (_tab == 1) ...[
          RowCard(
            title: tr(context, 'Food box packing', 'تعبئة صناديق الطعام'),
            sub: tr(context, 'Tkiyet Um Ali · 6 people', 'Tkiyet Um Ali · 6 أشخاص'),
            pill: Pill(tr(context, 'Pending', 'قيد الانتظار'), tone: Tone.gold),
            onTap: () => go(context, const ApplyScreen(state: 1)),
          ),
          RowCard(
            title: tr(context, 'Kitchen help', 'مساعدة في المطبخ'),
            sub: tr(context, 'Tkiyet Um Ali · 5 people', 'Tkiyet Um Ali · 5 أشخاص'),
            pill: Pill(tr(context, 'Accepted', 'مقبول'), tone: Tone.sky),
            onTap: () => go(context, const ApplyScreen(state: 2, title: 'Kitchen help')),
          ),
          RowCard(
            title: tr(context, 'Clothing sort', 'فرز الملابس'),
            sub: tr(context, 'Tkiyet Um Ali · attended 6 of 6', 'Tkiyet Um Ali · حضر 6 من 6'),
            pill: Pill(tr(context, 'Completed', 'منجزة'), tone: Tone.green),
            onTap: () => go(context, const ApplyScreen(state: 5, title: 'Clothing sort')),
          ),
          RowCard(
            title: tr(context, 'Park clean-up', 'تنظيف الحديقة'),
            sub: tr(context, 'Dar Al-Hanan · cancelled: bad weather', 'Dar Al-Hanan · أُلغيت: سوء الطقس'),
            pill: Pill(tr(context, 'Cancelled', 'ملغاة'), tone: Tone.mist),
            onTap: () => go(context, const ApplyScreen(state: 4, title: 'Park clean-up', org: 'Dar Al-Hanan')),
          ),
          RowCard(
            title: tr(context, 'Library painting', 'طلاء المكتبة'),
            sub: tr(context, 'Al-Amal Society · reason: spots filled', 'Al-Amal Society · السبب: اكتمل العدد'),
            pill: Pill(tr(context, 'Rejected', 'مرفوض'), tone: Tone.mist),
            onTap: () => go(context, const ApplyScreen(state: 3, title: 'Library painting', org: 'Al-Amal Society')),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Volunteer provider: apply, or see an application (FR-USVR-06, 07)
// ---------------------------------------------------------------------------

class ApplyScreen extends StatefulWidget {
  /// 0 not applied, 1 pending, 2 accepted, 3 rejected, 4 cancelled by the charity, 5 completed
  final int state;
  final String title;
  final String org;
  const ApplyScreen({super.key, this.state = 0, this.title = 'Food box packing', this.org = 'Tkiyet Um Ali'});

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  static const _needed = 20;
  late int _state = widget.state;
  String _count = demoProviderIndependent() ? '5' : '6';
  bool _declared = false;
  bool _tried = false;

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(normalizeDigits(_count.trim())) ?? 0;
    // Institutional: 1 to volunteers needed. Independent: at least 5 and no
    // more than the account's participant count (FR-USVR-06).
    final max = demoProviderIndependent()
        ? (demoProviderParticipants() < _needed ? demoProviderParticipants() : _needed)
        : _needed;
    final minN = demoProviderIndependent() ? 5 : 1;
    final countBad = n < minN || n > max;
    final (String, Tone)? pill = switch (_state) {
      1 => (tr(context, 'Pending', 'قيد الانتظار'), Tone.gold),
      2 => (tr(context, 'Accepted', 'مقبول'), Tone.sky),
      3 => (tr(context, 'Rejected', 'مرفوض'), Tone.mist),
      4 => (tr(context, 'Cancelled', 'ملغاة'), Tone.mist),
      5 => (tr(context, 'Completed', 'منجزة'), Tone.green),
      _ => null,
    };
    return AppPage(
      title: widget.title,
      kicker: '${widget.org} · ~3 ${tr(context, 'km', 'كم')}',
      children: [
        if (pill != null) Align(alignment: AlignmentDirectional.centerStart, child: Pill(pill.$1, tone: pill.$2)),
        KvList([
          (
            tr(context, 'When', 'متى'),
            widget.title == 'Kitchen help'
                ? tr(context, 'Fri 11 Dec · 10 AM–2 PM', 'الجمعة 11 ديسمبر · 10 ص–2 م')
                : tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م')
          ),
          (tr(context, 'Spots left', 'الأماكن المتبقية'), widget.title == 'Kitchen help' ? '0 / 10' : '8 / $_needed'),
          (tr(context, 'Minimum age', 'الحد الأدنى للعمر'), '16'),
          (tr(context, 'Skills', 'المهارات'), tr(context, 'None', 'لا يوجد')),
        ]),
        Text(tr(context, 'Pack food boxes and load them for delivery.', 'تعبئة صناديق الطعام وتحميلها للتوصيل.'),
            style: F.body(context, color: C.muted)),
        if (_state == 0 || _state == 1)
          Notice(tr(context, 'You’ll see the charity’s contact once they accept.', 'ستظهر جهة تواصل الجمعية بعد القبول.'),
              tone: Tone.mist, icon: Icons.lock_outline_rounded),
        if (_state == 1) ...[
          KvList([
            (tr(context, 'You offered', 'عرضتم'), tr(context, '6 people', '6 أشخاص')),
            (tr(context, 'Applied', 'تاريخ التقديم'), tr(context, '28 Nov', '28 نوفمبر')),
          ]),
          Notice(tr(context, 'Waiting for the charity to answer.', 'بانتظار رد الجمعية.'), tone: Tone.gold),
        ],
        if (_state == 2) ...[
          Label(tr(context, 'Charity contact', 'تواصل الجمعية')),
          KvList([
            (tr(context, 'Name', 'الاسم'), 'Huda Khalil'),
            (tr(context, 'Phone', 'الهاتف'), '+962 79 555 0199'),
            (tr(context, 'You offered', 'عرضتم'), tr(context, '5 people', '5 أشخاص')),
          ]),
        ],
        if (_state == 1 || _state == 2)
          Btn(tr(context, 'Withdraw', 'سحب الطلب'), kind: BtnKind.danger, onTap: () async {
            final ok = await confirmSheet(context,
                title: tr(context, 'Withdraw your application?', 'سحب طلبك؟'),
                body: tr(context, 'You can withdraw until it starts.', 'يمكنك السحب حتى موعد البدء.'),
                ok: tr(context, 'Withdraw', 'سحب'),
                back: tr(context, 'Keep it', 'أبقه'),
                danger: true);
            if (!ok) return;
            await VolunteeringApi.withdraw('application-1'); // TODO(backend)
            if (mounted) setState(() => _state = 0);
          }),
        if (_state == 3)
          Notice(tr(context, 'Not accepted. Reason: spots filled.', 'لم يُقبل. السبب: اكتمل العدد.'), tone: Tone.mist),
        if (_state == 4)
          Notice(tr(context, 'The charity cancelled it. Reason: bad weather.', 'ألغتها الجمعية. السبب: سوء الطقس.'),
              tone: Tone.mist, icon: Icons.event_busy_outlined),
        if (_state == 5) Done(tr(context, 'Attended 6 of 6', 'حضر 6 من 6')),
        if (_state == 0) ...[
          Field(
            need: Need.required,
            label: tr(context, 'How many people are coming?', 'كم شخصاً سيحضر؟'),
            initial: _count,
            keyboard: TextInputType.number,
            onChanged: (v) => setState(() => _count = v),
            help: demoProviderIndependent()
                ? tr(context, 'At least 5, up to $max', '5 على الأقل، حتى $max')
                : tr(context, '1 to $max', 'من 1 إلى $max'),
            error: _tried && countBad ? tr(context, '$minN to $max', 'من $minN إلى $max') : null,
          ),
          Field(label: tr(context, 'Note', 'ملاحظة'), maxLines: 2, maxLength: 500, need: Need.optional),
          Row(children: [
            Expanded(child: Field(need: Need.required, label: tr(context, 'Contact', 'التواصل'), initial: 'Lina Saleh')),
            const SizedBox(width: 10),
            Expanded(
                child: Field(
                    need: Need.required,
                    label: tr(context, 'Phone', 'الهاتف'),
                    initial: '+962 79 555 0142',
                    keyboard: TextInputType.phone)),
          ]),
          Panel(
            border: _tried && !_declared ? C.alert : C.goldLine,
            padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
            child: Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                value: _declared,
                onChanged: (v) => setState(() => _declared = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: C.navy,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr(context, 'Everyone meets the age and skills, and we hold any consents needed.',
                      'جميع المشاركين يستوفون العمر والمهارات، ولدينا الموافقات اللازمة.'),
                  style: F.body(context, size: 13),
                ),
              ),
            ),
          ),
          Btn(tr(context, 'Apply', 'تقديم'), onTap: () async {
            if (countBad || !_declared) {
              setState(() => _tried = true);
              return;
            }
            await VolunteeringApi.apply('opportunity-1', {'participants': n}); // TODO(backend): note, contact, phone, declaration
            if (mounted) setState(() => _state = 1);
          }),
        ],
      ],
    );
  }
}
