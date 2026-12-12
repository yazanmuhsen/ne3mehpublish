import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'volunteering_api.dart';

// ---------------------------------------------------------------------------
// Charity: my opportunities + post a new one
// ---------------------------------------------------------------------------

/// "Sat 5 Dec · 9:00 AM–1:00 PM" from an opportunity the server sent.
String oppWhen(BuildContext c, Map o) =>
    '${dayText(c, o['date'])} · ${clockText(c, o['start_time'])}–${clockText(c, o['end_time'])}';

/// The end time has passed (by this device's clock; the server decides).
bool oppEnded(Map o) {
  final d = parseDate(o['date']), t = parseTime(o['end_time']);
  if (d == null || t == null) return false;
  return !DateTime(d.year, d.month, d.day, t.hour, t.minute).isAfter(DateTime.now());
}

Pill oppPill(BuildContext c, Object? status) => switch ('$status') {
      'FILLED' => Pill(tr(c, 'Filled', 'مكتملة العدد'), tone: Tone.gold),
      'COMPLETED' => Pill(tr(c, 'Completed', 'منجزة'), tone: Tone.green),
      'CANCELLED' => Pill(tr(c, 'Cancelled', 'ملغاة'), tone: Tone.mist),
      _ => Pill(tr(c, 'Open', 'مفتوحة'), tone: Tone.sky),
    };

class _LiveVolunteering extends StatefulWidget {
  final bool back;
  const _LiveVolunteering({required this.back});

  @override
  State<_LiveVolunteering> createState() => _LiveVolunteeringState();
}

class _LiveVolunteeringState extends State<_LiveVolunteering> with LiveLoad {
  List<Map<String, dynamic>> _mine = const [];

  @override
  Future<void> fetch() async => _mine = await VolunteeringApi.mine();

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    return AppPage(
      back: widget.back,
      center: true,
      title: tr(context, 'Volunteers', 'التطوع'),
      children: [
        Btn(tr(context, 'Ask for volunteers', 'اطلب متطوعين'),
            icon: Icons.add_rounded, strong: true, onTap: () => go(context, const NewOpportunityScreen())),
        Label(tr(context, 'Your posts', 'منشوراتك')),
        if (wait != null) ...wait,
        if (wait == null && _mine.isEmpty) EmptyBox(tr(context, 'No volunteer posts yet', 'لا منشورات تطوع بعد')),
        if (wait == null)
          for (final o in _mine)
            RowCard(
              title: '${o['title']}',
              sub: oppWhen(context, o),
              note: (o['status'] == 'OPEN' || o['status'] == 'FILLED') && oppEnded(o)
                  ? tr(context, 'Record who came', 'سجّل الحضور')
                  : tr(context, '${o['accepted_participants']} of ${o['volunteers_needed']} accepted',
                      '${o['accepted_participants']} من ${o['volunteers_needed']} مقبولون'),
              pill: oppPill(context, o['status']),
              onTap: () => go(context, OpportunityScreen(id: '${o['id']}')),
            ),
      ],
    );
  }
}

class VolunteeringScreen extends StatelessWidget {
  final bool back;
  const VolunteeringScreen({super.key, this.back = true});

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return _LiveVolunteering(back: back);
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
  /// Live: the opportunity being edited.
  final String? id;
  const NewOpportunityScreen({super.key, this.edit = false, this.accepted = 0, this.id});

  @override
  State<NewOpportunityScreen> createState() => _NewOpportunityScreenState();
}

class _NewOpportunityScreenState extends State<NewOpportunityScreen> with LiveLoad {
  Map _o = const {};
  final Place? _place = Backend.live ? Place.mine() : null;
  final _skills = TextEditingController();
  String? _savedId;
  bool _filled = false;

  @override
  Future<void> fetch() async {
    if (widget.id == null || _filled) return;
    final o = await VolunteeringApi.detail(widget.id!);
    _o = o;
    _title = '${o['title'] ?? ''}';
    _what = '${o['activity_description'] ?? ''}';
    _resp = '${o['responsibilities'] ?? ''}';
    _needed = '${o['volunteers_needed'] ?? ''}';
    _date = parseDate(o['date']);
    _start = parseTime(o['start_time']);
    _end = parseTime(o['end_time']);
    _age = o['minimum_age'] == null ? '' : '${o['minimum_age']}';
    _skills.text = '${o['required_skills'] ?? ''}';
    final p = Place.of(o);
    _place!
      ..address.text = p.address.text
      ..lat = p.lat
      ..lng = p.lng;
    _filled = true;
  }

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
          Btn(tr(context, 'View', 'عرض'),
              onTap: () => go(context, Backend.live ? OpportunityScreen(id: _savedId) : const OpportunityScreen())),
        ],
      );
    }
    final wait = widget.id == null ? null : busy(context);
    if (wait != null) return AppPage(center: true, title: tr(context, 'Edit opportunity', 'تعديل الفرصة'), children: wait);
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
        LocationField(label: tr(context, 'Location', 'الموقع'), place: _place, showErrors: _tried),
        Field(label: tr(context, 'Skills', 'المهارات'), controller: _skills, maxLines: 2, maxLength: 300, need: Need.optional),
        Field(
          label: tr(context, 'Minimum age', 'الحد الأدنى للعمر'),
          keyboard: TextInputType.number,
          need: Need.optional,
          initial: _age,
          onChanged: (v) => setState(() => _age = v),
          error: err(ageBad, '5 to 99', 'من 5 إلى 99'),
        ),
        Btn(widget.edit ? tr(context, 'Save changes', 'حفظ التغييرات') : tr(context, 'Post', 'نشر'), onTap: () async {
          if (titleBad || whatBad || respBad || neededBad || dateBad || timeBad || ageBad || (_place != null && !_place.complete)) {
            setState(() => _tried = true);
            return;
          }
          final fields = <String, Object?>{
            'title': _title.trim(),
            'activity_description': _what.trim(),
            'responsibilities': _resp.trim(),
            'volunteers_needed': n,
            ...?_place?.json(),
            'date': isoDate(_date!),
            'start_time': hhmm(_start!),
            'end_time': hhmm(_end!),
            'required_skills': _skills.text.trim().isEmpty ? null : _skills.text.trim(),
            'minimum_age': ageN,
          };
          final sent = await attempt(context, () async {
            if (widget.edit) {
              _savedId = widget.id ?? 'opportunity-1';
              await VolunteeringApi.updateOpportunity(_savedId!, {'expected_version': _o['version'], ...fields});
            } else {
              _savedId = await VolunteeringApi.createOpportunity(fields);
            }
          });
          if (sent && mounted) setState(() => _posted = true);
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
  /// Live: the opportunity's id; everything else is read from the server.
  final String? id;
  const OpportunityScreen({super.key, this.title = 'Food box packing', this.ended = false, this.filled = false, this.id});

  @override
  State<OpportunityScreen> createState() => _OpportunityScreenState();
}

class _OpportunityScreenState extends State<OpportunityScreen> with LiveLoad {
  Map<String, dynamic> _o = const {};
  List<Map<String, dynamic>> _liveApps = const [];
  bool get _ended => Backend.live ? oppEnded(_o) : widget.ended;
  bool get _over => _o['status'] == 'CANCELLED' || _o['status'] == 'COMPLETED';

  @override
  Future<void> fetch() async {
    final r = await Future.wait<Object>([VolunteeringApi.detail(widget.id!), VolunteeringApi.applications(widget.id!)]);
    _o = r[0] as Map<String, dynamic>;
    _liveApps = r[1] as List<Map<String, dynamic>>;
    _needed = (_o['volunteers_needed'] as num).toInt();
    _apps = [
      for (final a in _liveApps)
        ('${(a['provider'] as Map)['name']}', (a['provider'] as Map)['kind'] == 'INDEPENDENT' ? 1 : 3, (a['participant_count'] as num).toInt()),
    ];
    _st = {
      for (var i = 0; i < _liveApps.length; i++)
        i: switch ('${_liveApps[i]['status']}') { 'PENDING' => 0, 'ACCEPTED' => 1, 'REJECTED' => 2, _ => 3 },
    };
    _attended = {
      for (var i = 0; i < _apps.length; i++) i: _attended[i] ?? '${_liveApps[i]['attended_count'] ?? _apps[i].$3}',
    };
    _completed = _o['status'] == 'COMPLETED';
  }

  late int _needed = widget.filled ? 10 : 20;
  // name, kind, participants
  late List<(String, int, int)> _apps = widget.filled
      ? const [('Amman Valley University', 0, 5), ('Helping Hands Group', 1, 5)]
      : const [
          ('Amman Valley University', 0, 6),
          ('Helping Hands Group', 1, 5),
          ('Al-Yasmeen School', 2, 8),
          ('Northgate College', 0, 4),
        ];
  // 0 pending, 1 accepted, 2 rejected
  late Map<int, int> _st = widget.filled ? {0: 1, 1: 1} : {0: 0, 1: 0, 2: 1, 3: 1};
  late Map<int, String> _attended = {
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
        3 => tr(c, 'University or school', 'جامعة أو مدرسة'),
        _ => tr(c, 'School', 'مدرسة'),
      };

  Future<void> _accept(int i) async {
    final over = _accepted + _apps[i].$3 > _needed;
    if (over) {
      final ok = await confirmSheet(context,
          title: tr(context, 'More than you need', 'أكثر من العدد المطلوب'),
          body: tr(context, 'This makes ${_accepted + _apps[i].$3} people for $_needed places.',
              'سيصبح العدد ${_accepted + _apps[i].$3} لـ $_needed مكاناً.'),
          ok: tr(context, 'Accept anyway', 'اقبل على أي حال'));
      if (!ok) return;
    }
    if (!mounted) return;
    final id = Backend.live ? '${_liveApps[i]['id']}' : 'application-$i';
    if (!await attempt(context, () => VolunteeringApi.acceptApplication(id, overCapacity: over))) return;
    if (mounted) setState(() => _st[i] = 1);
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Volunteers', 'التطوع'), children: wait);
    final live = Backend.live;
    final filled = _accepted >= _needed;
    final status = live
        ? oppPill(context, _o['status'])
        : _completed
        ? Pill(tr(context, 'Completed', 'منجزة'), tone: Tone.green)
        : filled
            ? Pill(tr(context, 'Filled', 'مكتملة العدد'), tone: Tone.gold)
            : Pill(tr(context, 'Open', 'مفتوحة'), tone: Tone.sky);
    final when = live
        ? oppWhen(context, _o)
        : widget.ended
        ? tr(context, 'Mon 30 Nov · 9 AM–1 PM', 'الاثنين 30 نوفمبر · 9 ص–1 م')
        : widget.filled
            ? tr(context, 'Fri 11 Dec · 10 AM–2 PM', 'الجمعة 11 ديسمبر · 10 ص–2 م')
            : tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م');
    bool attBad(int i) {
      final v = int.tryParse(normalizeDigits(_attended[i] ?? ''));
      return v == null || v < 0 || v > _apps[i].$3;
    }

    return AppPage(
      title: live ? '${_o['title']}' : widget.title,
      kicker: when,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: status),
        if (live && _o['status'] == 'CANCELLED' && _o['cancel_reason'] != null)
          Notice('${tr(context, 'Cancelled. Reason:', 'أُلغيت. السبب:')} ${_o['cancel_reason']}', tone: Tone.mist, icon: Icons.event_busy_outlined),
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
        if (!_ended || (live && _over)) ...[
          Label(tr(context, 'Applications', 'الطلبات')),
          if (live && _apps.isEmpty) EmptyBox(tr(context, 'No applications yet', 'لا طلبات بعد')),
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
                              : _st[i] == 3
                                  ? switch ('${_liveApps[i]['status']}') {
                                      'WITHDRAWN' => tr(context, 'Withdrawn', 'مسحوب'),
                                      'CANCELLED' => tr(context, 'Cancelled', 'ملغى'),
                                      _ => tr(context, 'Closed', 'مغلق'),
                                    }
                                  : tr(context, 'Pending', 'قيد الانتظار'),
                      tone: _st[i] == 1 ? Tone.sky : (_st[i] == 2 || _st[i] == 3 ? Tone.mist : Tone.gold),
                    ),
                  ]),
                  if (live && _liveApps[i]['note'] != null) ...[
                    const SizedBox(height: 6),
                    Text('${_liveApps[i]['note']}', style: F.body(context, size: 12.5, color: C.muted)),
                  ],
                  if (live && _completed && _liveApps[i]['attended_count'] != null) ...[
                    const SizedBox(height: 6),
                    Text(tr(context, 'Attended ${_liveApps[i]['attended_count']} of ${_apps[i].$3}', 'حضر ${_liveApps[i]['attended_count']} من ${_apps[i].$3}'),
                        style: F.body(context, size: 12.5, color: C.muted)),
                  ],
                  if (_st[i] == 1 && (!live || _liveApps[i]['counterpart_contact'] != null)) ...[
                    const SizedBox(height: 6),
                    Text(
                        live
                            ? '${tr(context, 'Contact:', 'التواصل:')} ${(_liveApps[i]['counterpart_contact'] as Map)['name']} · \u200E${(_liveApps[i]['counterpart_contact'] as Map)['phone']}'
                            : tr(context, 'Contact: Lina Saleh · +962 79 555 0142', 'التواصل: لينا صالح · ‎+962 79 555 0142'),
                        style: F.body(context, size: 12.5, color: C.skyInk)),
                  ],
                  if (_st[i] == 0 && !(live && _over)) ...[
                    const SizedBox(height: 12),
                    BtnPair(
                      Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
                        final r = await reasonSheet(context,
                            title: tr(context, 'Reject this application?', 'رفض هذا الطلب؟'),
                            ok: tr(context, 'Reject', 'رفض'),
                            required: false);
                        if (r == null || !context.mounted) return;
                        final id = live ? '${_liveApps[i]['id']}' : 'application-$i';
                        if (!await attempt(context, () => VolunteeringApi.rejectApplication(id, r))) return;
                        if (mounted) setState(() => _st[i] = 2);
                      }),
                      Btn(tr(context, 'Accept', 'قبول'), onTap: () => _accept(i)),
                    ),
                  ],
                ],
              ),
            ),
          if (!(live && _over)) Text(tr(context, 'Attendance can be recorded after it ends.', 'يمكن تسجيل الحضور بعد انتهائها.'),
              textAlign: TextAlign.center, style: F.body(context, size: 12, color: C.muted)),
          if (!(live && _over)) BtnPair(
            Btn(tr(context, 'Edit', 'تعديل'),
                kind: BtnKind.outline, onTap: () => go(context, NewOpportunityScreen(edit: true, accepted: _accepted, id: widget.id))),
            Btn(tr(context, 'Cancel it', 'إلغاء'), kind: BtnKind.danger, onTap: () async {
              final r = await reasonSheet(context,
                  title: tr(context, 'Cancel this opportunity?', 'إلغاء هذه الفرصة؟'),
                  body: tr(context, 'Every group that applied is told, with your reason.', 'تُبلَّغ كل مجموعة متقدمة بالسبب.'),
                  ok: tr(context, 'Cancel it', 'ألغِها'),
                  back: tr(context, 'Keep it', 'أبقها'));
              if (r == null || !context.mounted) return;
              if (!await attempt(context, () => VolunteeringApi.cancelOpportunity(widget.id ?? 'opportunity-1', r))) return;
              if (context.mounted) Navigator.of(context).maybePop();
            }),
          ),
        ],
        if (_ended && !_completed && !(live && _over)) ...[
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
            final sent = await attempt(context, () => VolunteeringApi.completeOpportunity(widget.id ?? 'opportunity-1', {
              for (var i = 0; i < _apps.length; i++)
                if (_st[i] == 1) (live ? '${_liveApps[i]['id']}' : 'application-$i'): int.parse(normalizeDigits(_attended[i]!)),
            }));
            if (sent && mounted) setState(() => _completed = true);
          }),
        ],
        if (_completed && !live) Done(tr(context, 'Completed', 'منجزة'), sub: tr(context, 'Attendance saved.', 'تم حفظ الحضور.')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Volunteer provider: browse + my applications (FR-USVR-04, 11)
// ---------------------------------------------------------------------------

class OpportunitiesScreen extends StatefulWidget {
  final bool back;
  /// Open on "My applications".
  final bool mine;
  const OpportunitiesScreen({super.key, this.back = false, this.mine = false});

  @override
  State<OpportunitiesScreen> createState() => _OpportunitiesScreenState();
}

class _OpportunitiesScreenState extends State<OpportunitiesScreen> with LiveLoad {
  late int _tab = widget.mine ? 1 : 0;
  DateTime? _from, _to;
  int _km = 0; // 0 any distance, else the limit in km
  String _q = '';
  List<Map<String, dynamic>> _open = const [], _mine = const [];

  @override
  Future<void> fetch() async {
    final r = await Future.wait([
      VolunteeringApi.browse(q: _q, from: _from, to: _to, maxKm: _km),
      VolunteeringApi.myApplications(),
    ]);
    _open = r[0];
    _mine = r[1];
  }

  (String, Tone) _appPill(BuildContext c, Map a) => switch ('${a['status']}') {
        'ACCEPTED' => a['attended_count'] != null
            ? (tr(c, 'Completed', 'منجزة'), Tone.green)
            : (tr(c, 'Accepted', 'مقبول'), Tone.sky),
        'REJECTED' => (tr(c, 'Rejected', 'مرفوض'), Tone.mist),
        'WITHDRAWN' => (tr(c, 'Withdrawn', 'مسحوب'), Tone.mist),
        'CANCELLED' => (tr(c, 'Cancelled', 'ملغاة'), Tone.mist),
        'CLOSED' => (tr(c, 'Closed', 'مغلق'), Tone.mist),
        _ => (tr(c, 'Pending', 'قيد الانتظار'), Tone.gold),
      };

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
      setState(() {
        _from = from;
        _to = to;
        _km = km;
      });
      if (Backend.live) reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    // (title, charity, km, date, spots left)
    final all = [
      (tr(context, 'Food box packing', 'تعبئة صناديق الطعام'), Demo.charity, 3, tr(context, 'Sat 5 Dec · 9 AM–1 PM', 'السبت 5 ديسمبر · 9 ص–1 م'), 8),
      (tr(context, 'Iftar meal serving', 'تقديم وجبات'), 'Dar Al-Hanan', 9, tr(context, 'Thu 10 Dec · 4–8 PM', 'الخميس 10 ديسمبر · 4–8 م'), 15),
      (tr(context, 'Toy sorting', 'فرز الألعاب'), 'Al-Amal Society', 6, tr(context, 'Sat 19 Dec · 10 AM–1 PM', 'السبت 19 ديسمبر · 10 ص–1 م'), 6),
    ];
    final shown = all.where((o) => _km == 0 || o.$3 <= _km).toList();
    final summary = [
      if (_from != null || _to != null) '${_from == null ? '…' : fmtDate(_from!)} – ${_to == null ? '…' : fmtDate(_to!)}',
      if (_km > 0) tr(context, 'within $_km km', 'ضمن $_km كم'),
    ].join(' · ');
    final live = Backend.live;
    final wait = busy(context);
    return AppPage(
      back: widget.back,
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
            textInputAction: TextInputAction.search,
            onSubmitted: (v) {
              _q = v;
              if (live) reload();
            },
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
          if (live) ...[
            if (wait != null) ...wait,
            if (wait == null && _open.isEmpty) EmptyBox(tr(context, 'No opportunities match', 'لا توجد فرص مطابقة')),
            if (wait == null)
              for (final o in _open)
                RowCard(
                  title: '${o['title']}',
                  sub: '${(o['charity'] as Map)['name']}${o['approx_distance_km'] == null ? '' : ' · ~${o['approx_distance_km']} ${tr(context, 'km', 'كم')}'}',
                  note: '${oppWhen(context, o)} · ${tr(context, '${(o['volunteers_needed'] as num) - (o['accepted_participants'] as num)} spots left', 'بقي ${(o['volunteers_needed'] as num) - (o['accepted_participants'] as num)} أماكن')}',
                  pill: o['my_application_id'] == null ? null : Pill(tr(context, 'Applied', 'تقدّمتم'), tone: Tone.gold),
                  onTap: () => go(context, ApplyScreen(id: '${o['id']}')),
                ),
          ],
          if (!live && shown.isEmpty) EmptyBox(tr(context, 'No opportunities match', 'لا توجد فرص مطابقة')),
          if (!live) for (final o in shown)
            RowCard(
              title: o.$1,
              sub: '${o.$2} · ~${o.$3} ${tr(context, 'km', 'كم')}',
              note: '${o.$4} · ${tr(context, '${o.$5} spots left', 'بقي ${o.$5} أماكن')}',
              onTap: () => go(context, ApplyScreen(title: o.$1, org: o.$2)),
            ),
        ],
        if (_tab == 1 && live) ...[
          if (wait != null) ...wait,
          if (wait == null && _mine.isEmpty) EmptyBox(tr(context, 'No applications yet', 'لا طلبات بعد')),
          if (wait == null)
            for (final a in _mine)
              RowCard(
                title: '${a['opportunity_title']}',
                sub: a['attended_count'] != null
                    ? tr(context, 'Attended ${a['attended_count']} of ${a['participant_count']}', 'حضر ${a['attended_count']} من ${a['participant_count']}')
                    : (a['decision_reason'] != null
                        ? '${tr(context, 'Reason:', 'السبب:')} ${a['decision_reason']}'
                        : tr(context, '${a['participant_count']} people', '${a['participant_count']} أشخاص')),
                pill: Pill(_appPill(context, a).$1, tone: _appPill(context, a).$2),
                onTap: () => go(context, ApplyScreen(id: '${a['opportunity_id']}')),
              ),
        ],
        if (_tab == 1 && !live) ...[
          RowCard(
            title: tr(context, 'Food box packing', 'تعبئة صناديق الطعام'),
            sub: tr(context, '${Demo.charity} · 6 people', '${Demo.charityAr} · 6 أشخاص'),
            pill: Pill(tr(context, 'Pending', 'قيد الانتظار'), tone: Tone.gold),
            onTap: () => go(context, const ApplyScreen(state: 1)),
          ),
          RowCard(
            title: tr(context, 'Kitchen help', 'مساعدة في المطبخ'),
            sub: tr(context, '${Demo.charity} · 5 people', '${Demo.charityAr} · 5 أشخاص'),
            pill: Pill(tr(context, 'Accepted', 'مقبول'), tone: Tone.sky),
            onTap: () => go(context, const ApplyScreen(state: 2, title: 'Kitchen help')),
          ),
          RowCard(
            title: tr(context, 'Clothing sort', 'فرز الملابس'),
            sub: tr(context, '${Demo.charity} · attended 6 of 6', '${Demo.charityAr} · حضر 6 من 6'),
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
  /// Live: the opportunity's id; the provider's own application is found from it.
  final String? id;
  const ApplyScreen({super.key, this.state = 0, this.title = 'Food box packing', this.org = 'Tkiyet Um Ali', this.id});

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> with LiveLoad {
  Map<String, dynamic> _o = const {};
  Map<String, dynamic>? _app;
  final _note = TextEditingController();
  late final _contact = TextEditingController(text: Backend.live ? '${Backend.me?['contact_person_name'] ?? ''}' : 'Lina Saleh');
  late final _phone = TextEditingController(text: Backend.live ? '${Backend.me?['phone'] ?? ''}' : '+962 79 555 0142');

  @override
  Future<void> fetch() async {
    final o = await VolunteeringApi.detail(widget.id!);
    Map<String, dynamic>? app;
    if (o['my_application_id'] != null) {
      final mine = await VolunteeringApi.myApplications();
      app = mine.where((a) => a['id'] == o['my_application_id']).firstOrNull;
    }
    _o = o;
    _app = app;
    _needed = (o['volunteers_needed'] as num).toInt();
    _state = switch ('${app?['status']}') {
      'PENDING' => 1,
      'ACCEPTED' => app?['attended_count'] != null ? 5 : 2,
      'REJECTED' => 3,
      'CANCELLED' => 4,
      'WITHDRAWN' || 'CLOSED' => 6,
      _ => 0,
    };
  }

  bool get _independent => Backend.live ? Backend.independent : demoProviderIndependent();
  int get _participants =>
      Backend.live ? ((Backend.me?['participant_count'] as num?)?.toInt() ?? _needed) : demoProviderParticipants();

  int _needed = 20;
  late int _state = widget.state;
  late String _count = Backend.live ? (_independent ? '5' : '1') : (demoProviderIndependent() ? '5' : '6');
  bool _declared = false;
  bool _tried = false;

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(normalizeDigits(_count.trim())) ?? 0;
    // Institutional: 1 to volunteers needed. Independent: at least 5 and no
    // more than the account's participant count (FR-USVR-06).
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Volunteer', 'التطوع'), children: wait);
    final live = Backend.live;
    final max = _independent ? (_participants < _needed ? _participants : _needed) : _needed;
    final minN = _independent ? 5 : 1;
    final countBad = n < minN || n > max;
    final (String, Tone)? pill = switch (_state) {
      1 => (tr(context, 'Pending', 'قيد الانتظار'), Tone.gold),
      2 => (tr(context, 'Accepted', 'مقبول'), Tone.sky),
      3 => (tr(context, 'Rejected', 'مرفوض'), Tone.mist),
      4 => (tr(context, 'Cancelled', 'ملغاة'), Tone.mist),
      5 => (tr(context, 'Completed', 'منجزة'), Tone.green),
      6 => (_app?['status'] == 'CLOSED' ? tr(context, 'Closed', 'مغلق') : tr(context, 'Withdrawn', 'مسحوب'), Tone.mist),
      _ => null,
    };
    final charity = _o['charity'] as Map? ?? const {};
    final contact = _app?['counterpart_contact'] as Map?;
    final left = live ? _needed - ((_o['accepted_participants'] as num?)?.toInt() ?? 0) : 0;
    final canApply = !live || (_o['status'] == 'OPEN' && !oppEnded(_o));
    return AppPage(
      title: live ? '${_o['title']}' : widget.title,
      kicker: live
          ? '${charity['name']}${_o['approx_distance_km'] == null ? '' : ' · ~${_o['approx_distance_km']} ${tr(context, 'km', 'كم')}'}'
          : '${widget.org} · ~3 ${tr(context, 'km', 'كم')}',
      children: [
        if (pill != null) Align(alignment: AlignmentDirectional.centerStart, child: Pill(pill.$1, tone: pill.$2)),
        if (live) ...[
          KvList([
            (tr(context, 'When', 'متى'), oppWhen(context, _o)),
            (tr(context, 'Where', 'أين'), '${_o['address_text'] ?? '–'}'),
            (tr(context, 'Spots left', 'الأماكن المتبقية'), '${left < 0 ? 0 : left} / $_needed'),
            (tr(context, 'Minimum age', 'الحد الأدنى للعمر'), '${_o['minimum_age'] ?? tr(context, 'None', 'لا يوجد')}'),
            (tr(context, 'Skills', 'المهارات'), '${_o['required_skills'] ?? tr(context, 'None', 'لا يوجد')}'),
          ]),
          Text('${_o['activity_description'] ?? ''}', style: F.body(context, color: C.muted)),
          Text('${_o['responsibilities'] ?? ''}', style: F.body(context, color: C.muted)),
          if (_o['status'] == 'CANCELLED')
            Notice('${tr(context, 'The charity cancelled it. Reason:', 'ألغتها الجمعية. السبب:')} ${_o['cancel_reason'] ?? '–'}',
                tone: Tone.mist, icon: Icons.event_busy_outlined),
          if (_state == 0 && !canApply && _o['status'] != 'CANCELLED')
            Notice(tr(context, 'This opportunity is not taking applications now.', 'هذه الفرصة لا تستقبل طلبات الآن.'), tone: Tone.mist),
          if (_state == 1) ...[
            KvList([
              (tr(context, 'You offered', 'عرضتم'), tr(context, '${_app?['participant_count']} people', '${_app?['participant_count']} أشخاص')),
              (tr(context, 'Applied', 'تاريخ التقديم'), dayText(context, _app?['created_at'])),
            ]),
            Notice(tr(context, 'Waiting for the charity to answer.', 'بانتظار رد الجمعية.'), tone: Tone.gold),
          ],
          if (_state == 2) ...[
            Label(tr(context, 'Charity contact', 'تواصل الجمعية')),
            KvList([
              (tr(context, 'Name', 'الاسم'), '${contact?['name'] ?? '–'}'),
              (tr(context, 'Phone', 'الهاتف'), '${contact?['phone'] ?? '–'}'),
              (tr(context, 'You offered', 'عرضتم'), tr(context, '${_app?['participant_count']} people', '${_app?['participant_count']} أشخاص')),
            ]),
          ],
          if (_state == 3)
            Notice('${tr(context, 'Not accepted.', 'لم يُقبل.')}${_app?['decision_reason'] == null ? '' : ' ${tr(context, 'Reason:', 'السبب:')} ${_app?['decision_reason']}'}',
                tone: Tone.mist),
          if (_state == 5)
            Done(tr(context, 'Attended ${_app?['attended_count']} of ${_app?['participant_count']}', 'حضر ${_app?['attended_count']} من ${_app?['participant_count']}')),
          if (_state == 6)
            Notice(
                _app?['status'] == 'CLOSED'
                    ? tr(context, 'The opportunity finished before your application was answered.', 'انتهت الفرصة قبل الرد على طلبكم.')
                    : tr(context, 'You withdrew this application.', 'سحبتم هذا الطلب.'),
                tone: Tone.mist),
        ],
        if (!live) KvList([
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
        if (!live) Text(tr(context, 'Pack food boxes and load them for delivery.', 'تعبئة صناديق الطعام وتحميلها للتوصيل.'),
            style: F.body(context, color: C.muted)),
        if ((_state == 0 && canApply) || _state == 1)
          Notice(tr(context, 'You’ll see the charity’s contact once they accept.', 'ستظهر جهة تواصل الجمعية بعد القبول.'),
              tone: Tone.mist, icon: Icons.lock_outline_rounded),
        if (!live && _state == 1) ...[
          KvList([
            (tr(context, 'You offered', 'عرضتم'), tr(context, '6 people', '6 أشخاص')),
            (tr(context, 'Applied', 'تاريخ التقديم'), tr(context, '28 Nov', '28 نوفمبر')),
          ]),
          Notice(tr(context, 'Waiting for the charity to answer.', 'بانتظار رد الجمعية.'), tone: Tone.gold),
        ],
        if (!live && _state == 2) ...[
          Label(tr(context, 'Charity contact', 'تواصل الجمعية')),
          KvList([
            (tr(context, 'Name', 'الاسم'), 'Huda Khalil'),
            (tr(context, 'Phone', 'الهاتف'), '+962 79 555 0199'),
            (tr(context, 'You offered', 'عرضتم'), tr(context, '5 people', '5 أشخاص')),
          ]),
        ],
        if ((_state == 1 || _state == 2) && !(live && oppEnded(_o)))
          Btn(tr(context, 'Withdraw', 'سحب الطلب'), kind: BtnKind.danger, onTap: () async {
            final ok = await confirmSheet(context,
                title: tr(context, 'Withdraw your application?', 'سحب طلبك؟'),
                body: tr(context, 'You can withdraw until it starts.', 'يمكنك السحب حتى موعد البدء.'),
                ok: tr(context, 'Withdraw', 'سحب'),
                back: tr(context, 'Keep it', 'أبقه'),
                danger: true);
            if (!ok || !context.mounted) return;
            if (!await attempt(context, () => VolunteeringApi.withdraw('${_app?['id'] ?? 'application-1'}'))) return;
            if (mounted && !live) setState(() => _state = 0);
          }),
        if (!live && _state == 3)
          Notice(tr(context, 'Not accepted. Reason: spots filled.', 'لم يُقبل. السبب: اكتمل العدد.'), tone: Tone.mist),
        if (!live && _state == 4)
          Notice(tr(context, 'The charity cancelled it. Reason: bad weather.', 'ألغتها الجمعية. السبب: سوء الطقس.'),
              tone: Tone.mist, icon: Icons.event_busy_outlined),
        if (!live && _state == 5) Done(tr(context, 'Attended 6 of 6', 'حضر 6 من 6')),
        if (_state == 0 && canApply) ...[
          Field(
            need: Need.required,
            label: tr(context, 'How many people are coming?', 'كم شخصاً سيحضر؟'),
            initial: _count,
            keyboard: TextInputType.number,
            onChanged: (v) => setState(() => _count = v),
            help: _independent
                ? tr(context, 'At least 5, up to $max', '5 على الأقل، حتى $max')
                : tr(context, '1 to $max', 'من 1 إلى $max'),
            error: _tried && countBad ? tr(context, '$minN to $max', 'من $minN إلى $max') : null,
          ),
          Field(label: tr(context, 'Note', 'ملاحظة'), controller: _note, maxLines: 2, maxLength: 500, need: Need.optional),
          Row(children: [
            Expanded(child: Field(need: Need.required, label: tr(context, 'Contact', 'التواصل'), controller: _contact)),
            const SizedBox(width: 10),
            Expanded(
                child: Field(
                    need: Need.required,
                    label: tr(context, 'Phone', 'الهاتف'),
                    controller: _phone,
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
            final sent = await attempt(context, () => VolunteeringApi.apply(widget.id ?? 'opportunity-1', {
                  'participant_count': n,
                  'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
                  'contact_name': _contact.text.trim(),
                  'contact_phone': normalizeDigits(_phone.text).replaceAll(' ', ''),
                  'declaration_accepted': true,
                }));
            if (sent && mounted && !live) setState(() => _state = 1);
          }),
        ],
      ],
    );
  }
}
