import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/accounts_api.dart';
import '../accounts/start_screens.dart';
import '../donations/donations_api.dart';
import '../../core/backend.dart';
import 'admin_api.dart';
import 'admin_live.dart';
import 'admin_tools.dart';

Widget _logout(BuildContext c) => RoundIcon(
      icon: Icons.logout_rounded,
      label: tr(c, 'Log out', 'تسجيل الخروج'),
      onTap: () {
        AccountsApi.logout(); // TODO(backend)
        goFresh(c, const WelcomeScreen());
      },
    );

// ---------------------------------------------------------------------------
// Overview
// ---------------------------------------------------------------------------

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  // Organization search filters (FR-AM-01): type, category, status.
  int _type = 0, _status = 0;
  int? _cat;

  bool get _filtered => _type != 0 || _status != 0 || _cat != null;

  Future<void> _filters() async {
    var type = _type, status = _status;
    var cat = _cat;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(
        builder: (s, set) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr(s, 'Filter organizations', 'تصفية الجهات'), style: F.display(s, size: 24)),
              const SizedBox(height: 14),
              FieldTitle(tr(s, 'Type', 'النوع')),
              const SizedBox(height: 8),
              Choices(
                items: [tr(s, 'All', 'الكل'), tr(s, 'Business', 'شركة'), tr(s, 'Charity', 'جمعية'), tr(s, 'Volunteer provider', 'مقدم تطوع')],
                selected: {type},
                onTap: (i) => set(() => type = i),
              ),
              const SizedBox(height: 14),
              FieldTitle(tr(s, 'Category', 'الفئة')),
              const SizedBox(height: 8),
              Choices(
                items: [
                  tr(s, 'All', 'الكل'),
                  tr(s, 'Business', 'شركة'),
                  tr(s, 'Charity', 'جمعية'),
                  tr(s, 'School / University', 'مدرسة / جامعة'),
                  tr(s, 'Independent volunteer', 'متطوع مستقل'),
                ],
                selected: {cat == null ? 0 : cat! + 1},
                onTap: (i) => set(() => cat = i == 0 ? null : i - 1),
              ),
              const SizedBox(height: 14),
              FieldTitle(tr(s, 'Status', 'الحالة')),
              const SizedBox(height: 8),
              Choices(
                items: [
                  tr(s, 'All', 'الكل'),
                  tr(s, 'Pending', 'معلّق'),
                  tr(s, 'Approved', 'مقبول'),
                  tr(s, 'Rejected', 'مرفوض'),
                  tr(s, 'Suspended', 'موقوف'),
                  tr(s, 'Deactivated', 'معطّل'),
                ],
                selected: {status},
                onTap: (i) => set(() => status = i),
              ),
              const SizedBox(height: 18),
              Btn(tr(s, 'Show results', 'عرض النتائج'), onTap: () => Navigator.pop(s, true)),
            ]),
          ),
        ),
      ),
    );
    if (ok == true && mounted) {
      // TODO(backend): GET /admin/organizations?q=…&type=…&category=…&status=…
      setState(() {
        _type = type;
        _cat = cat;
        _status = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveAdminHome();
    final actions = [
      (tr(context, 'Approved registration', 'موافقة على تسجيل'), 'Sahtain Restaurant · 10 min'),
      (tr(context, 'Resolved report', 'حل بلاغ'), '#NE-1031 · 1 h'),
      (tr(context, 'Changed settings', 'تعديل الإعدادات'), tr(context, 'Min score 50 → 55', 'الحد الأدنى 50 ← 55')),
      (tr(context, 'Suspended account', 'إيقاف حساب'), 'Olive Tree Café · 12 Nov'),
    ];
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Overview', 'نظرة عامة'),
      trailing: _logout(context),
      children: [
        Row(children: [
          Expanded(
            child: TextField(
              style: F.body(context),
              decoration: fieldDeco(
                hint: tr(context, 'Search organizations (Arabic or English)', 'ابحث عن جهة (عربي أو إنجليزي)'),
                suffix: const Icon(Icons.search_rounded, color: C.goldInk),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: tr(context, 'Filter', 'تصفية'),
            onPressed: _filters,
            style: IconButton.styleFrom(side: BorderSide(color: _filtered ? C.gold : C.goldLine)),
            icon: const Icon(Icons.tune_rounded, color: C.navy),
          ),
        ]),
        Tiles([
          Tile('3', tr(context, 'Registrations', 'تسجيلات'), highlight: true, onTap: () => ShellScope.tab(context, 1)),
          Tile('1', tr(context, 'Changes', 'تعديلات'), onTap: () => ShellScope.tab(context, 1)),
          Tile('2', tr(context, 'Reports', 'بلاغات'), onTap: () => ShellScope.tab(context, 2)),
        ]),
        Label(tr(context, 'Under review · 2', 'قيد المراجعة · 2')),
        RowCard(
          attention: true,
          leading: const Icon(Icons.priority_high_rounded, color: C.alert),
          title: 'Mujaddara · 3 boxes',
          sub: tr(context, 'Sahtain → ${Demo.charity} · 6 days', 'Sahtain ← ${Demo.charityAr} · 6 أيام'),
          onTap: () => go(context, const AdminUnderReviewScreen()),
        ),
        RowCard(
          leading: const Icon(Icons.schedule_rounded, color: C.goldInk),
          title: 'Lentil soup · 12 litres',
          sub: tr(context, 'Green Basket → Dar Al-Hanan · 2 days', 'Green Basket ← Dar Al-Hanan · يومان'),
          onTap: () => go(context, const AdminUnderReviewScreen()),
        ),
        Label(tr(context, 'Active donations · 18', 'تبرعات نشطة · 18')),
        KvList([
          (tr(context, 'Accepted, pickup being arranged', 'مقبولة، يُرتّب الاستلام'), '11'),
          (tr(context, 'Picked up, waiting for the charity', 'تم استلامها، بانتظار الجمعية'), '5'),
          (tr(context, 'Under review', 'قيد المراجعة'), '2'),
        ]),
        StatBand([
          ('112', tr(context, 'active accounts', 'حسابات نشطة')),
          ('55', tr(context, 'completed', 'مكتملة')),
          ('79%', tr(context, 'completion', 'نسبة الإنجاز')),
        ], caption: tr(context, 'This month', 'هذا الشهر')),
        Label(tr(context, 'Admin tools', 'أدوات المسؤول')),
        for (final t in [
          (Icons.monitor_heart_outlined, tr(context, 'Monitoring', 'المتابعة'), const AdminMonitoringScreen()),
          (Icons.folder_open_outlined, tr(context, 'All records', 'كل السجلات'), const AdminRecordsScreen()),
          (Icons.handshake_outlined, tr(context, 'All matches', 'كل المطابقات'), const AdminMatchesScreen()),
          (Icons.sell_outlined, tr(context, 'Tags', 'الوسوم'), const AdminTagsScreen()),
          (Icons.eco_outlined, tr(context, 'Impact factors', 'معاملات الأثر'), const AdminFactorsScreen()),
          (Icons.receipt_long_outlined, tr(context, 'Action log', 'سجل الإجراءات'), const AdminLogScreen()),
        ])
          RowCard(leading: Icon(t.$1, color: C.goldInk), title: t.$2, onTap: () => go(context, t.$3)),
        Label(tr(context, 'Latest actions', 'آخر الإجراءات')),
        KvList(actions),
        Btn(tr(context, 'See the last 20', 'عرض آخر 20'), kind: BtnKind.ghost, onTap: () => go(context, const AdminLogScreen())),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Accounts: registrations, change requests, organizations
// ---------------------------------------------------------------------------

class AdminAccounts extends StatefulWidget {
  const AdminAccounts({super.key});

  @override
  State<AdminAccounts> createState() => _AdminAccountsState();
}

class _AdminAccountsState extends State<AdminAccounts> {
  int _tab = 0;
  int _open = 0;
  final Map<int, int> _reg = {0: 0, 1: 0, 2: 0}; // 0 pending, 1 approved, 2 rejected
  int _change = 0; // 0 pending, 1 approved, 2 rejected
  final Map<int, int> _org = {0: 0, 1: 0, 2: 1}; // 0 approved, 1 suspended, 2 deactivated

  Pill _regPill(BuildContext c, int s) => switch (s) {
        1 => Pill(tr(c, 'Approved', 'مقبول'), tone: Tone.sky),
        2 => Pill(tr(c, 'Rejected', 'مرفوض'), tone: Tone.alert),
        _ => Pill(tr(c, 'Pending', 'معلّق'), tone: Tone.gold),
      };

  Pill _orgPill(BuildContext c, int s) => switch (s) {
        1 => Pill(tr(c, 'Suspended', 'موقوف'), tone: Tone.alert),
        2 => Pill(tr(c, 'Deactivated', 'معطّل'), tone: Tone.mist),
        _ => Pill(tr(c, 'Approved', 'مقبول'), tone: Tone.sky),
      };

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveAdminAccounts();
    final regs = [
      ('Olive Tree Café', tr(context, 'Business', 'شركة'), tr(context, '3 days', '3 أيام')),
      ('Dar Al-Hanan', tr(context, 'Charity', 'جمعية'), tr(context, '1 day', 'يوم')),
      ('Helping Hands Group', tr(context, 'Independent', 'مستقل'), tr(context, '4 h', '4 س')),
    ];
    final orgs = [
      ('Al-Reef Bakery', tr(context, 'Business', 'شركة')),
      (Demo.charity, tr(context, 'Charity', 'جمعية')),
      ('Green Basket Market', tr(context, 'Business', 'شركة')),
    ];
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Accounts', 'الحسابات'),
      trailing: _logout(context),
      children: [
        Seg(
          items: [tr(context, 'New · 3', 'جديد · 3'), tr(context, 'Changes · 1', 'تعديلات · 1'), tr(context, 'All', 'الكل')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (_tab == 0)
          for (var i = 0; i < regs.length; i++)
            Panel(
              onTap: () => setState(() => _open = _open == i ? -1 : i),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(regs[i].$1, style: F.body(context, w: FontWeight.w600)),
                          Text('${regs[i].$2} · ${regs[i].$3}', style: F.body(context, size: 12.5, color: C.muted)),
                        ],
                      ),
                    ),
                    _regPill(context, _reg[i] ?? 0),
                  ]),
                  if (_open == i) ...[
                    const SizedBox(height: 10),
                    KvList([
                      (tr(context, 'Email', 'البريد'), 'info@example.org'),
                      (tr(context, 'Phone', 'الهاتف'), '[phone]'),
                      (tr(context, 'Registration no.', 'رقم التسجيل'), '[number]'),
                    ]),
                    const SizedBox(height: 10),
                    Btn(tr(context, 'Open document', 'فتح الوثيقة'),
                        kind: BtnKind.outline, icon: Icons.description_outlined,
                        onTap: () {}), // TODO(backend): open GET /admin/accounts/{id}/document
                    if ((_reg[i] ?? 0) == 0) ...[
                      const SizedBox(height: 10),
                      BtnPair(
                        Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
                          final r = await reasonSheet(context,
                              title: tr(context, 'Reject registration?', 'رفض التسجيل؟'), ok: tr(context, 'Reject', 'رفض'));
                          if (r == null) return;
                          await AdminApi.rejectAccount('account-$i', r); // TODO(backend)
                          if (mounted) setState(() => _reg[i] = 2);
                        }),
                        Btn(tr(context, 'Approve', 'قبول'), onTap: () async {
                          await AdminApi.approveAccount('account-$i'); // TODO(backend)
                          if (mounted) setState(() => _reg[i] = 1);
                        }),
                      ),
                    ],
                  ],
                ],
              ),
            ),
        if (_tab == 1)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(tr(context, 'Name change', 'تغيير الاسم'), style: F.body(context, w: FontWeight.w600))),
                  _regPill(context, _change),
                ]),
                const SizedBox(height: 10),
                Tiles([
                  Panel(
                    color: C.mist,
                    border: C.mist,
                    padding: const EdgeInsets.all(12),
                    child: Text(Demo.charity, style: F.body(context, size: 13)),
                  ),
                  Panel(
                    color: C.goldSoft,
                    border: C.goldSoft,
                    padding: const EdgeInsets.all(12),
                    child: Text('${Demo.charity} Food Bank', style: F.body(context, size: 13, w: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 10),
                Btn(tr(context, 'Open document', 'فتح الوثيقة'),
                    kind: BtnKind.outline, icon: Icons.description_outlined,
                    onTap: () {}), // TODO(backend): open GET /admin/change-requests/{id}/document
                if (_change == 0) ...[
                  const SizedBox(height: 10),
                  BtnPair(
                    Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
                      final r = await reasonSheet(context,
                          title: tr(context, 'Reject change?', 'رفض التعديل؟'), ok: tr(context, 'Reject', 'رفض'));
                      if (r == null) return;
                      await AdminApi.rejectChangeRequest('change-1', r); // TODO(backend)
                      if (mounted) setState(() => _change = 2);
                    }),
                    Btn(tr(context, 'Approve', 'قبول'), onTap: () async {
                      await AdminApi.approveChangeRequest('change-1'); // TODO(backend)
                      if (mounted) setState(() => _change = 1);
                    }),
                  ),
                ],
              ],
            ),
          ),
        if (_tab == 2)
          for (var i = 0; i < orgs.length; i++)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(orgs[i].$1, style: F.body(context, w: FontWeight.w600)),
                          Text(orgs[i].$2, style: F.body(context, size: 12.5, color: C.muted)),
                        ],
                      ),
                    ),
                    _orgPill(context, _org[i] ?? 0),
                  ]),
                  if ((_org[i] ?? 0) != 2) ...[
                    const SizedBox(height: 12),
                    BtnPair(
                      (_org[i] ?? 0) == 0
                          ? Btn(tr(context, 'Suspend', 'إيقاف'), kind: BtnKind.outline, onTap: () async {
                              final r = await reasonSheet(context,
                                  title: tr(context, 'Suspend?', 'إيقاف؟'),
                                  body: tr(context, 'Open proposals are cancelled.', 'تُلغى الاقتراحات المفتوحة.'),
                                  ok: tr(context, 'Suspend', 'إيقاف'));
                              if (r == null) return;
                              await AdminApi.suspendAccount('org-$i', r); // TODO(backend)
                              if (mounted) setState(() => _org[i] = 1);
                            })
                          : Btn(tr(context, 'Reactivate', 'إعادة تفعيل'), onTap: () async {
                              await AdminApi.reactivateAccount('org-$i'); // TODO(backend)
                              if (mounted) setState(() => _org[i] = 0);
                            }),
                      Btn(tr(context, 'Deactivate', 'تعطيل'), kind: BtnKind.danger, onTap: () async {
                        final r = await reasonSheet(context,
                            title: tr(context, 'Deactivate?', 'تعطيل؟'),
                            body: tr(context, 'This is permanent.', 'هذا نهائي.'),
                            ok: tr(context, 'Deactivate', 'تعطيل'));
                        if (r == null) return;
                        await AdminApi.deactivateAccount('org-$i', r); // TODO(backend)
                        if (mounted) setState(() => _org[i] = 2);
                      }),
                    ),
                    Btn(tr(context, 'Revoke a tag', 'سحب وسم'), kind: BtnKind.ghost, onTap: () async {
                      final r = await reasonSheet(context,
                          title: tr(context, 'Revoke tag?', 'سحب الوسم؟'), ok: tr(context, 'Revoke', 'سحب'));
                      if (r == null) return;
                      await AdminApi.revokeTag('org-$i', '[tag code]', r); // TODO(backend)
                      if (context.mounted) snack(context, tr(context, 'Tag revoked', 'تم سحب الوسم'));
                    }),
                  ],
                ],
              ),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

class AdminReports extends StatefulWidget {
  const AdminReports({super.key});

  @override
  State<AdminReports> createState() => _AdminReportsState();
}

class _AdminReportsState extends State<AdminReports> {
  int _tab = 0;
  int _st = 0; // 0 open, 1 investigating, 2 resolved
  bool _underReview = false;
  final List<String> _notes = ['Called the charity, no answer.'];
  final List<String> _adminMsgs = [];
  final _note = TextEditingController();
  final _msg = TextEditingController();
  final _resolution = TextEditingController();
  bool _tried = false;
  int _review = 0; // 0 open, 1 kept, 2 removed

  @override
  void dispose() {
    _note.dispose();
    _msg.dispose();
    _resolution.dispose();
    super.dispose();
  }

  Pill _pill(BuildContext c) => switch (_st) {
        2 => Pill(tr(c, 'Resolved', 'محلول'), tone: Tone.sky),
        1 => Pill(tr(c, 'Investigating', 'قيد التحقيق'), tone: Tone.gold),
        _ => Pill(tr(c, 'Open', 'مفتوح'), tone: Tone.alert),
      };

  Widget _inputRow(BuildContext c, TextEditingController ctl, String hint, String btn, VoidCallback onTap) {
    return Row(children: [
      Expanded(child: TextField(controller: ctl, style: F.body(c, size: 13), decoration: fieldDeco(hint: hint))),
      const SizedBox(width: 8),
      SizedBox(width: 84, child: Btn(btn, kind: BtnKind.outline, onTap: onTap)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveAdminReports();
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Reports', 'البلاغات'),
      trailing: _logout(context),
      children: [
        Seg(
          items: [tr(context, 'Donations · 1', 'تبرعات · 1'), tr(context, 'Reviews · 1', 'تقييمات · 1')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (_tab == 0) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(tr(context, 'No-show · #NE-1048', 'عدم حضور · #NE-1048'),
                        style: F.body(context, size: 15, w: FontWeight.w600)),
                  ),
                  _pill(context),
                ]),
                Text('Al-Reef Bakery → ${Demo.charity}', style: F.body(context, size: 12.5, color: C.muted)),
                const SizedBox(height: 8),
                Text('"The van didn\'t come."', style: F.body(context, size: 13)),
                const SizedBox(height: 8),
                Row(children: [
                  Text(tr(context, 'Donation: ', 'التبرع: '), style: F.body(context, size: 12.5, color: C.muted)),
                  _underReview
                      ? Pill(tr(context, 'Under review', 'قيد المراجعة'), tone: Tone.alert)
                      : Pill(tr(context, 'Accepted', 'مقبول'), tone: Tone.gold),
                ]),
                if (_underReview)
                  Btn(tr(context, 'Extend, complete or cancel it', 'مدّده أو أكمله أو ألغه'),
                      kind: BtnKind.ghost, onTap: () => go(context, const AdminUnderReviewScreen())),
              ],
            ),
          ),
          Label(tr(context, 'Messages', 'الرسائل')),
          Panel(
            color: C.paper,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Demo.charity}: This evening works?', style: F.body(context, size: 12.5)),
                Text('Al-Reef Bakery: Yes, after 6.', style: F.body(context, size: 12.5)),
                for (final m in _adminMsgs)
                  Text('${tr(context, 'Administrator', 'المسؤول')}: $m',
                      style: F.body(context, size: 12.5, color: C.goldInk, w: FontWeight.w600)),
                const SizedBox(height: 10),
                _inputRow(context, _msg, tr(context, 'Post as Administrator', 'انشر كمسؤول'), tr(context, 'Post', 'نشر'), () {
                  if (_msg.text.trim().isEmpty) return;
                  DonationsApi.sendMessage('donation-1', _msg.text.trim()); // TODO(backend): posts as Administrator
                  setState(() {
                    _adminMsgs.add(_msg.text.trim());
                    _msg.clear();
                  });
                }),
              ],
            ),
          ),
          Label(tr(context, 'Internal notes', 'ملاحظات داخلية')),
          for (final n in _notes) Notice(n, tone: Tone.mist),
          _inputRow(context, _note, tr(context, 'Add note', 'أضف ملاحظة'), tr(context, 'Add', 'إضافة'), () {
            if (_note.text.trim().isEmpty) return;
            AdminApi.addReportNote('report-1', _note.text.trim()); // TODO(backend)
            setState(() {
              _notes.add(_note.text.trim());
              _note.clear();
            });
          }),
          if (_st < 2) ...[
            BtnPair(
              Btn(tr(context, 'Investigate', 'تحقيق'),
                  kind: BtnKind.outline,
                  onTap: _st == 0
                      ? () async {
                          await AdminApi.investigateReport('report-1'); // TODO(backend)
                          if (mounted) setState(() => _st = 1);
                        }
                      : null),
              Btn(tr(context, 'Under review', 'قيد المراجعة'), kind: BtnKind.danger, onTap: _underReview
                  ? null
                  : () async {
                      final r = await reasonSheet(context,
                          title: tr(context, 'Move to under review?', 'نقل إلى المراجعة؟'), ok: tr(context, 'Move', 'نقل'));
                      if (r == null) return;
                      await AdminApi.donationUnderReview('donation-1', r); // TODO(backend)
                      if (mounted) {
                        setState(() {
                          _underReview = true;
                          if (_st == 0) _st = 1;
                        });
                      }
                    }),
            ),
            Field(need: Need.required, 
              label: tr(context, 'Resolution', 'القرار'),
              controller: _resolution,
              maxLines: 2,
              maxLength: 500,
              error: _tried && _resolution.text.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null,
            ),
            Btn(tr(context, 'Resolve', 'حل البلاغ'), onTap: () async {
              if (_resolution.text.trim().isEmpty) {
                setState(() => _tried = true);
                return;
              }
              await AdminApi.resolveReport('report-1', _resolution.text.trim()); // TODO(backend)
              if (mounted) setState(() => _st = 2);
            }),
          ],
          if (_st == 2) Notice(tr(context, 'Resolved. Both notified.', 'تم الحل وإبلاغ الطرفين.'), tone: Tone.sky),
        ],
        if (_tab == 1) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(tr(context, 'Reported review', 'تقييم مُبلغ عنه'), style: F.body(context, w: FontWeight.w600))),
                  _review == 0
                      ? Pill(tr(context, 'Open', 'مفتوح'), tone: Tone.alert)
                      : _review == 1
                          ? Pill(tr(context, 'Kept', 'أُبقي'), tone: Tone.sky)
                          : Pill(tr(context, 'Removed', 'حُذف'), tone: Tone.mist),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Text('Dar Al-Hanan → Al-Reef Bakery', style: F.body(context, size: 12.5, color: C.muted)),
                  const Spacer(),
                  const Stars(value: 1, size: 14),
                ]),
                const SizedBox(height: 6),
                Text(tr(context, '"Worst bakery ever, never again."', '«أسوأ مخبز، لن نكرر التجربة.»'), style: F.body(context, size: 13)),
                if (_review == 0) ...[
                  const SizedBox(height: 12),
                  BtnPair(
                    Btn(tr(context, 'Keep', 'إبقاء'), kind: BtnKind.outline, onTap: () async {
                      final r = await reasonSheet(context, title: tr(context, 'Keep review?', 'إبقاء التقييم؟'), ok: tr(context, 'Keep', 'إبقاء'), danger: false);
                      if (r == null) return;
                      await AdminApi.keepReview('review-1', r); // TODO(backend)
                      if (mounted) setState(() => _review = 1);
                    }),
                    Btn(tr(context, 'Remove', 'حذف'), kind: BtnKind.danger, onTap: () async {
                      final r = await reasonSheet(context, title: tr(context, 'Remove review?', 'حذف التقييم؟'), ok: tr(context, 'Remove', 'حذف'));
                      if (r == null) return;
                      await AdminApi.removeReview('review-1', r); // TODO(backend)
                      if (mounted) setState(() => _review = 2);
                    }),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings: matching weights and rules, featured spots
// ---------------------------------------------------------------------------

class AdminSettings extends StatefulWidget {
  const AdminSettings({super.key});

  @override
  State<AdminSettings> createState() => _AdminSettingsState();
}

/// One editable number with its allowed range (Part I §6).
class _Setting {
  final String en, ar;
  int value;
  final int min, max;
  _Setting(this.en, this.ar, this.value, this.min, this.max);
  bool get bad => value < min || value > max;
}

class _AdminSettingsState extends State<AdminSettings> {
  final List<int> _w = [30, 20, 20, 15, 15];
  final List<int> _rw = [30, 30, 20, 20]; // ranking weights
  int _near = 10;
  int _max = 50;
  bool _saved = false;
  bool _tried = false;
  // (organization, initials, Featured/Sponsored, start, end)
  final List<(String, String, bool, String, String)> _spots = [
    ('Al-Reef Bakery', 'AR', false, '1 Dec', '7 Dec'),
    ('Green Basket Market', 'GB', true, '1 Dec', '14 Dec'),
  ];

  late final List<_Setting> _rules = [
    _Setting('Minimum match score', 'أدنى درجة مطابقة', 50, 1, 100),
    _Setting('Reply window (hours)', 'مهلة الرد (ساعات)', 24, 1, 168),
    _Setting('Minimum time overlap (minutes)', 'أدنى تداخل للوقت (دقائق)', 30, 5, 240),
    _Setting('Pickup reminder 1 (hours before)', 'تذكير الاستلام 1 (ساعات قبل)', 24, 1, 72),
    _Setting('Pickup reminder 2 (hours before)', 'تذكير الاستلام 2 (ساعات قبل)', 2, 1, 72),
    _Setting('Remind the missing side after (hours)', 'تذكير الطرف المتأخر بعد (ساعات)', 24, 1, 168),
    _Setting('Under review after (hours)', 'قيد المراجعة بعد (ساعات)', 48, 1, 168),
    _Setting('No confirmation after pickup (hours)', 'لا تأكيد بعد الاستلام (ساعات)', 48, 24, 720),
    _Setting('No pickup agreed after (days)', 'لا اتفاق على الاستلام بعد (أيام)', 7, 1, 30),
    _Setting('Highlight under review after (days)', 'تمييز «قيد المراجعة» بعد (أيام)', 5, 1, 30),
    _Setting('Top donors shown (N)', 'عدد أكبر المتبرعين (N)', 10, 1, 50),
    _Setting('Maximum active spots', 'أقصى عدد للمساحات النشطة', 5, 1, 20),
  ];

  Widget _numRow(BuildContext c, String label, int value, ValueChanged<int> onChanged, {String? range, bool bad = false}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: F.body(c, size: 13)),
            if (range != null) Text(range, style: F.body(c, size: 11, color: bad && _tried ? C.alert : C.muted)),
          ]),
        ),
        SizedBox(
          width: 72,
          child: TextFormField(
            initialValue: '$value',
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: F.body(c, w: FontWeight.w600),
            decoration: fieldDeco(),
            onChanged: (v) => onChanged(int.tryParse(normalizeDigits(v)) ?? -1),
          ),
        ),
      ]),
    ]);
  }

  Future<void> _addSpot() async {
    final maxSpots = _rules[11].value;
    if (_spots.length >= maxSpots) {
      snack(context, tr(context, 'Already $maxSpots active spots (the maximum)', 'يوجد $maxSpots مساحات نشطة (الحد الأقصى)'));
      return;
    }
    var org = 0;
    var sponsored = false;
    DateTime? start, end;
    var tried = false;
    const orgs = [('Sahtain Restaurant', 'SR'), ('Olive Tree Café', 'OT'), ('Zaytoun Kitchen', 'ZK'), ('Al-Wadi Dairy', 'AW')];
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(builder: (s, set) {
        final datesBad = start == null || end == null || end!.isBefore(start!);
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 20 + MediaQuery.of(s).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr(s, 'New spot', 'مساحة جديدة'), style: F.display(s, size: 24)),
              const SizedBox(height: 14),
              FieldTitle(tr(s, 'Business (approved)', 'الشركة (مقبولة)'), need: Need.required),
              const SizedBox(height: 8),
              Choices(items: [for (final o in orgs) o.$1], selected: {org}, onTap: (i) => set(() => org = i)),
              const SizedBox(height: 14),
              FieldTitle(tr(s, 'Label', 'التسمية'), need: Need.required),
              const SizedBox(height: 8),
              Seg(
                items: [tr(s, 'Featured', 'مُميَّز'), tr(s, 'Sponsored', 'برعاية')],
                index: sponsored ? 1 : 0,
                onChanged: (i) => set(() => sponsored = i == 1),
              ),
              const SizedBox(height: 6),
              Text(tr(s, 'Sponsored spots never affect rankings or tags. No payment.', 'المساحات برعاية لا تؤثر في الترتيب أو الوسوم، ولا دفع.'),
                  style: F.body(s, size: 11.5, color: C.muted)),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: DateField(need: Need.required, label: tr(s, 'Start', 'البداية'), onPicked: (d) => set(() => start = d))),
                const SizedBox(width: 10),
                Expanded(child: DateField(need: Need.required, label: tr(s, 'End', 'النهاية'), onPicked: (d) => set(() => end = d))),
              ]),
              if (tried && datesBad)
                Text(tr(s, 'Pick a start and an end on or after it', 'اختر بداية ونهاية في يومها أو بعده'),
                    style: F.body(s, size: 12, color: C.alert)),
              const SizedBox(height: 18),
              Btn(tr(s, 'Add spot', 'أضف المساحة'), onTap: () {
                if (datesBad) {
                  set(() => tried = true);
                  return;
                }
                Navigator.pop(s, true);
              }),
            ]),
          ),
        );
      }),
    );
    if (ok != true || !mounted) return;
    await AdminApi.createPlacement({'organization': orgs[org].$1, 'label': sponsored ? 'SPONSORED' : 'FEATURED'}); // TODO(backend): start, end
    if (!mounted) return;
    setState(() => _spots.add((orgs[org].$1, orgs[org].$2, sponsored, fmtDate(start!), fmtDate(end!))));
  }

  @override
  Widget build(BuildContext context) {
    if (Backend.live) return const LiveAdminSettings();
    final total = _w.fold<int>(0, (a, b) => a + b);
    final rTotal = _rw.fold<int>(0, (a, b) => a + b);
    final okW = total == 100;
    final okR = rTotal == 100;
    final okD = _near < _max && _near > 0;
    final okRules = _rules.every((r) => !r.bad) && _rules[3].value != _rules[4].value && _rules[6].value > _rules[5].value;
    final names = [
      tr(context, 'Same item', 'نفس النوع'),
      tr(context, 'Quantity', 'الكمية'),
      tr(context, 'Distance', 'المسافة'),
      tr(context, 'Time overlap', 'تداخل الوقت'),
      tr(context, 'Urgency', 'الاستعجال'),
    ];
    final rNames = [
      tr(context, 'Completed donations', 'التبرعات المكتملة'),
      tr(context, 'Estimated kg', 'الكغ التقديرية'),
      tr(context, 'Giving every week', 'الانتظام الأسبوعي'),
      tr(context, 'Rating', 'التقييم'),
    ];
    final maxSpots = _rules[11].value;
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Settings', 'الإعدادات'),
      trailing: _logout(context),
      gap: 12,
      children: [
        Label(tr(context, 'Match weights', 'أوزان المطابقة')),
        for (var i = 0; i < 5; i++)
          _numRow(context, names[i], _w[i], (v) => setState(() {
                _w[i] = v;
                _saved = false;
              })),
        Notice(
          okW ? tr(context, 'Total 100', 'المجموع 100') : tr(context, 'Total $total · must be 100', 'المجموع $total · يجب أن يكون 100'),
          tone: okW ? Tone.sky : Tone.alert,
        ),
        Label(tr(context, 'Distance', 'المسافة')),
        _numRow(context, tr(context, 'Near (km)', 'قريب (كم)'), _near, (v) => setState(() => _near = v)),
        _numRow(context, tr(context, 'Max distance (km)', 'أقصى مسافة (كم)'), _max, (v) => setState(() => _max = v)),
        if (!okD) Text(tr(context, 'Near must be above 0 and less than max.', 'يجب أن يكون «قريب» أكبر من 0 وأقل من الحد الأقصى.'), style: F.body(context, size: 12, color: C.alert)),
        Label(tr(context, 'Rules and timers', 'القواعد والمؤقتات')),
        for (final r in _rules)
          _numRow(context, tr(context, r.en, r.ar), r.value, (v) => setState(() {
                r.value = v;
                _saved = false;
              }),
              range: tr(context, '${r.min}–${r.max}', '${r.min}–${r.max}'), bad: r.bad),
        if (_tried && _rules[6].value <= _rules[5].value)
          Text(tr(context, '"Under review after" must be longer than the reminder.', 'يجب أن تكون مدة «قيد المراجعة» أطول من التذكير.'),
              style: F.body(context, size: 12, color: C.alert)),
        Label(tr(context, 'Top donors ranking weights', 'أوزان ترتيب أكبر المتبرعين')),
        for (var i = 0; i < 4; i++)
          _numRow(context, rNames[i], _rw[i], (v) => setState(() {
                _rw[i] = v;
                _saved = false;
              })),
        Notice(
          okR ? tr(context, 'Total 100', 'المجموع 100') : tr(context, 'Total $rTotal · must be 100', 'المجموع $rTotal · يجب أن يكون 100'),
          tone: okR ? Tone.sky : Tone.alert,
        ),
        Text(tr(context, 'kg per meal and other factors are under Overview → Impact factors.', 'كغ لكل وجبة وبقية المعاملات في نظرة عامة ← معاملات الأثر.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        Btn(tr(context, 'Save', 'حفظ'), onTap: () async {
          if (!(okW && okD && okR && okRules)) {
            setState(() => _tried = true);
            return;
          }
          await AdminApi.saveMatchingSettings({'weights': _w, 'near_km': _near, 'max_km': _max}); // TODO(backend)
          await AdminApi.saveSettings({for (final r in _rules) r.en: r.value, 'ranking_weights': _rw}); // TODO(backend): use the API's keys
          if (mounted) setState(() => _saved = true);
        }),
        if (_tried && !(okW && okD && okR && okRules))
          Text(tr(context, 'Fix the values in red first.', 'صحّح القيم الحمراء أولاً.'), style: F.body(context, size: 12, color: C.alert)),
        if (_saved) Notice(tr(context, 'Saved and logged with old and new values.', 'تم الحفظ والتسجيل بالقيم القديمة والجديدة.'), tone: Tone.sky),
        Label(tr(context, 'Featured spots · ${_spots.length} / $maxSpots', 'المساحات المميزة · ${_spots.length} / $maxSpots')),
        for (var i = 0; i < _spots.length; i++)
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            child: Row(children: [
              LogoRing(size: 32, initials: _spots[i].$2),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_spots[i].$1, style: F.body(context, w: FontWeight.w600)),
                  Text('${_spots[i].$4} – ${_spots[i].$5}', style: F.body(context, size: 12, color: C.muted)),
                ]),
              ),
              Pill(_spots[i].$3 ? tr(context, 'Sponsored', 'برعاية') : tr(context, 'Featured', 'مُميَّز'),
                  tone: _spots[i].$3 ? Tone.mist : Tone.navy),
              IconButton(
                tooltip: tr(context, 'Remove', 'إزالة'),
                onPressed: () async {
                  await AdminApi.deletePlacement('placement-$i'); // TODO(backend)
                  if (mounted) setState(() => _spots.removeAt(i));
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ]),
          ),
        Btn(tr(context, 'Add spot', 'أضف مساحة'), kind: BtnKind.outline, icon: Icons.add_rounded, onTap: _addSpot),
        // Suggestions: last completed month's top donors (FR-ORA-09.1).
        Label(tr(context, 'Suggested: top donors of November', 'مقترح: أكبر المتبرعين في نوفمبر')),
        for (final t in const [('Sahtain Restaurant', 'SR', 1), ('Green Basket Market', 'GB', 2), ('Olive Tree Café', 'OT', 3)])
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Row(children: [
              Text('${t.$3}', style: F.number(context, size: 18, color: C.gold)),
              const SizedBox(width: 10),
              LogoRing(size: 30, initials: t.$2),
              const SizedBox(width: 10),
              Expanded(child: Text(t.$1, style: F.body(context, w: FontWeight.w600))),
              TextButton(
                onPressed: _addSpot,
                child: Text(tr(context, 'Feature', 'ميّزه'), style: F.body(context, size: 13, w: FontWeight.w600, color: C.goldInk)),
              ),
            ]),
          ),
      ],
    );
  }
}
