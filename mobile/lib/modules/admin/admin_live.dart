import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/backend.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../accounts/accounts_api.dart';
import '../accounts/start_screens.dart';
import '../donations/donations_api.dart';
import '../impact/impact_api.dart';
import '../offers/offers_screens.dart';
import '../volunteering/volunteering_screens.dart';
import 'admin_api.dart';
import 'admin_tools.dart';

// The administrator's pages with the server's data. Each one keeps the layout
// of its sample twin in admin_screens.dart / admin_tools.dart; those open the
// page here when the app is connected (Backend.live).

Widget _logout(BuildContext c) => RoundIcon(
      icon: Icons.logout_rounded,
      label: tr(c, 'Log out', 'تسجيل الخروج'),
      onTap: () async {
        await AccountsApi.logout();
        if (c.mounted) goFresh(c, const WelcomeScreen());
      },
    );

String orgTypeName(BuildContext c, Object? t) => switch ('$t') {
      'DONATOR' => tr(c, 'Business', 'شركة'),
      'RECEIVER' => tr(c, 'Charity', 'جمعية'),
      _ => tr(c, 'Volunteer provider', 'مقدم تطوع'),
    };

String categoryName(BuildContext c, Object? t) => switch ('$t') {
      'BUSINESS' => tr(c, 'Business', 'شركة'),
      'CHARITY' => tr(c, 'Charity', 'جمعية'),
      'SCHOOL' => tr(c, 'School', 'مدرسة'),
      'UNIVERSITY' => tr(c, 'University', 'جامعة'),
      _ => tr(c, 'Independent volunteer', 'متطوع مستقل'),
    };

Pill accountPill(BuildContext c, Object? status) => switch ('$status') {
      'APPROVED' => Pill(tr(c, 'Approved', 'مقبول'), tone: Tone.sky),
      'REJECTED' => Pill(tr(c, 'Rejected', 'مرفوض'), tone: Tone.alert),
      'SUSPENDED' => Pill(tr(c, 'Suspended', 'موقوف'), tone: Tone.alert),
      'DEACTIVATED' => Pill(tr(c, 'Deactivated', 'معطّل'), tone: Tone.mist),
      _ => Pill(tr(c, 'Pending', 'معلّق'), tone: Tone.gold),
    };

/// "3 days" / "4 h" / "10 min" since a timestamp.
String ago(BuildContext c, Object? at) {
  final d = parseDate(at);
  if (d == null) return '';
  final diff = DateTime.now().toUtc().difference(d.toUtc());
  if (diff.inDays >= 1) return tr(c, '${diff.inDays} d', '${diff.inDays} ي');
  if (diff.inHours >= 1) return tr(c, '${diff.inHours} h', '${diff.inHours} س');
  final m = diff.inMinutes < 1 ? 1 : diff.inMinutes;
  return tr(c, '$m min', '$m د');
}

const _actions = <String, (String, String)>{
  'ACCOUNT_APPROVED': ('Approved registration', 'موافقة على تسجيل'),
  'ACCOUNT_REJECTED': ('Rejected registration', 'رفض تسجيل'),
  'ACCOUNT_SUSPENDED': ('Suspended account', 'إيقاف حساب'),
  'ACCOUNT_REACTIVATED': ('Reactivated account', 'إعادة تفعيل حساب'),
  'ACCOUNT_DEACTIVATED': ('Deactivated account', 'تعطيل حساب'),
  'CHANGE_REQUEST_APPROVED': ('Approved profile change', 'موافقة على تعديل ملف'),
  'CHANGE_REQUEST_REJECTED': ('Rejected profile change', 'رفض تعديل ملف'),
  'DONATION_CANCELLED': ('Cancelled donation', 'إلغاء تبرع'),
  'DONATION_COMPLETED': ('Completed donation', 'إكمال تبرع'),
  'DONATION_EXTENDED': ('Extended review', 'تمديد المراجعة'),
  'DONATION_MESSAGE': ('Posted a message', 'نشر رسالة'),
  'DONATION_UNDER_REVIEW': ('Moved donation to review', 'نقل تبرع إلى المراجعة'),
  'IMPACT_FACTOR_ADDED': ('Added impact factor', 'إضافة معامل أثر'),
  'MATCHING_SETTINGS_CHANGED': ('Changed matching settings', 'تعديل إعدادات المطابقة'),
  'SETTINGS_CHANGED': ('Changed settings', 'تعديل الإعدادات'),
  'PLACEMENT_CREATED': ('Added featured spot', 'إضافة مساحة مميزة'),
  'PLACEMENT_REMOVED': ('Removed featured spot', 'إزالة مساحة مميزة'),
  'PLACEMENT_UPDATED': ('Changed featured spot', 'تعديل مساحة مميزة'),
  'REPORT_INVESTIGATING': ('Started investigating a report', 'بدء التحقيق في بلاغ'),
  'REPORT_NOTE_ADDED': ('Added report note', 'إضافة ملاحظة على بلاغ'),
  'REPORT_RESOLVED': ('Resolved report', 'حل بلاغ'),
  'REVIEW_KEPT': ('Kept review', 'إبقاء تقييم'),
  'REVIEW_REMOVED': ('Removed review', 'حذف تقييم'),
  'TAG_RECOMMENDATION_APPROVED': ('Approved tag recommendation', 'موافقة على توصية وسم'),
  'TAG_RECOMMENDATION_DISMISSED': ('Dismissed tag recommendation', 'رفض توصية وسم'),
  'TAG_REVOKED': ('Revoked tag', 'سحب وسم'),
  'TAG_RE_ENABLED': ('Re-enabled tag', 'إعادة تفعيل وسم'),
  'TAG_UPDATED': ('Changed tag rules', 'تعديل قواعد وسم'),
};

String actionName(BuildContext c, Object? code) {
  final t = _actions['$code'];
  if (t != null) return tr(c, t.$1, t.$2);
  final s = '$code'.replaceAll('_', ' ').toLowerCase();
  return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// Saves a document the server holds (registration proof) through the device's save dialog.
Future<void> saveDocument(BuildContext c, String path, String name) async {
  await attempt(c, () async {
    final bytes = await Backend.download(path);
    final ext = bytes.length > 3 && bytes[0] == 0x25 && bytes[1] == 0x50
        ? 'pdf'
        : (bytes.length > 3 && bytes[0] == 0x89 ? 'png' : 'jpg');
    await FilePicker.saveFile(fileName: '$name.$ext', bytes: Uint8List.fromList(bytes));
  });
}

// ---------------------------------------------------------------------------
// Overview
// ---------------------------------------------------------------------------

class LiveAdminHome extends StatefulWidget {
  const LiveAdminHome({super.key});

  @override
  State<LiveAdminHome> createState() => _LiveAdminHomeState();
}

class _LiveAdminHomeState extends State<LiveAdminHome> with LiveLoad {
  int _type = 0, _status = 0;
  int? _cat;
  String _q = '';
  Map<String, dynamic> _d = const {}, _m = const {};
  List<Map<String, dynamic>>? _found;

  bool get _filtered => _type != 0 || _status != 0 || _cat != null;
  bool get _searching => _filtered || _q.trim().isNotEmpty;

  @override
  Future<void> fetch() async {
    final now = DateTime.now();
    final r = await Future.wait([AdminApi.dashboard(), AdminApi.monitoring(DateTime(now.year, now.month, 1), now)]);
    _d = r[0];
    _m = r[1];
    if (_searching) await _search();
  }

  Future<void> _search() async {
    _found = await AdminApi.accounts(
      q: _q,
      orgType: _type == 0 ? null : const ['DONATOR', 'RECEIVER', 'VOLUNTEER_PROVIDER'][_type - 1],
      category: _cat == null ? null : const ['BUSINESS', 'CHARITY', 'SCHOOL', 'UNIVERSITY', 'INDEPENDENT_VOLUNTEER'][_cat!],
      status: _status == 0 ? null : const ['PENDING', 'APPROVED', 'REJECTED', 'SUSPENDED', 'DEACTIVATED'][_status - 1],
    );
  }

  Future<void> _runSearch() async {
    if (!_searching) {
      setState(() => _found = null);
      return;
    }
    if (await attempt(context, _search) && mounted) setState(() {});
  }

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
                  tr(s, 'School', 'مدرسة'),
                  tr(s, 'University', 'جامعة'),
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
      setState(() {
        _type = type;
        _cat = cat;
        _status = status;
      });
      _runSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    final review = (_d['under_review_donations'] as List? ?? const []).cast<Map>();
    final recent = (_d['recent_actions'] as List? ?? const []).cast<Map>();
    final rate = ((_m['completion_rate'] as num? ?? 0) * 100).round();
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
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                _q = v;
                _runSearch();
              },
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
        if (_found != null) ...[
          Label(tr(context, 'Organizations · ${_found!.length}', 'الجهات · ${_found!.length}')),
          if (_found!.isEmpty) EmptyBox(tr(context, 'No organization matches', 'لا توجد جهة مطابقة')),
          for (final a in _found!)
            RowCard(
              title: '${a['name']}',
              sub: categoryName(context, a['category']),
              pill: accountPill(context, a['status']),
              onTap: () => go(context, AdminAccountScreen(id: '${a['id']}')),
            ),
        ],
        if (wait != null) ...wait,
        if (wait == null) ...[
          Tiles([
            Tile('${_d['pending_registrations'] ?? 0}', tr(context, 'Registrations', 'تسجيلات'),
                highlight: (_d['pending_registrations'] ?? 0) != 0, onTap: () => ShellScope.tab(context, 1)),
            Tile('${_d['pending_change_requests'] ?? 0}', tr(context, 'Changes', 'تعديلات'), onTap: () => ShellScope.tab(context, 1)),
            Tile('${_d['unresolved_reports'] ?? 0}', tr(context, 'Reports', 'بلاغات'), onTap: () => ShellScope.tab(context, 2)),
          ]),
          Label(tr(context, 'Under review · ${review.length}', 'قيد المراجعة · ${review.length}')),
          if (review.isEmpty) EmptyBox(tr(context, 'No donation is under review', 'لا تبرع قيد المراجعة')),
          for (final d in review)
            RowCard(
              attention: d['highlight'] == true,
              leading: d['highlight'] == true
                  ? const Icon(Icons.priority_high_rounded, color: C.alert)
                  : const Icon(Icons.schedule_rounded, color: C.goldInk),
              title: itemLine(context, d['item_name'], d['offer_quantity'], d['unit']),
              sub: '${(d['counterparty'] as Map?)?['name'] ?? ''} · ${_age(context, d['under_review_age_hours'])}',
              onTap: () => go(context, const AdminUnderReviewScreen()),
            ),
          Label(tr(context, 'Active donations · ${_d['active_donations'] ?? 0}', 'تبرعات نشطة · ${_d['active_donations'] ?? 0}')),
          KvList([
            (tr(context, 'Active (accepted or picked up)', 'نشطة (مقبولة أو تم استلامها)'), '${_d['active_donations'] ?? 0}'),
            (tr(context, 'Under review', 'قيد المراجعة'), '${review.length}'),
            (tr(context, 'Tag recommendations waiting', 'توصيات وسوم بانتظارك'), '${_d['pending_tag_recommendations'] ?? 0}'),
          ]),
          StatBand([
            ('${_m['accounts_active'] ?? 0}', tr(context, 'active accounts', 'حسابات نشطة')),
            ('${_m['donations_completed'] ?? 0}', tr(context, 'completed', 'مكتملة')),
            ('$rate%', tr(context, 'completion', 'نسبة الإنجاز')),
          ], caption: tr(context, 'This month', 'هذا الشهر')),
          Label(tr(context, 'Admin tools', 'أدوات المسؤول')),
          for (final t in [
            (Icons.monitor_heart_outlined, tr(context, 'Monitoring', 'المتابعة'), const AdminMonitoringScreen() as Widget),
            (Icons.folder_open_outlined, tr(context, 'All records', 'كل السجلات'), const AdminRecordsScreen()),
            (Icons.handshake_outlined, tr(context, 'All matches', 'كل المطابقات'), const AdminMatchesScreen()),
            (Icons.sell_outlined, tr(context, 'Tags', 'الوسوم'), const AdminTagsScreen()),
            (Icons.eco_outlined, tr(context, 'Impact factors', 'معاملات الأثر'), const AdminFactorsScreen()),
            (Icons.receipt_long_outlined, tr(context, 'Action log', 'سجل الإجراءات'), const AdminLogScreen()),
          ])
            RowCard(leading: Icon(t.$1, color: C.goldInk), title: t.$2, onTap: () => go(context, t.$3)),
          Label(tr(context, 'Latest actions', 'آخر الإجراءات')),
          if (recent.isEmpty) EmptyBox(tr(context, 'No actions yet', 'لا إجراءات بعد')),
          if (recent.isNotEmpty)
            KvList([
              for (final a in recent.take(4)) (actionName(context, a['action']), '${a['admin_name']} · ${ago(context, a['created_at'])}'),
            ]),
          Btn(tr(context, 'See the last 20', 'عرض آخر 20'), kind: BtnKind.ghost, onTap: () => go(context, const AdminLogScreen())),
        ],
      ],
    );
  }
}

String _age(BuildContext c, Object? hours) {
  final h = (hours as num?)?.toInt() ?? 0;
  return h >= 24 ? tr(c, '${h ~/ 24} days', '${h ~/ 24} أيام') : tr(c, '$h h', '$h س');
}

String itemLine(BuildContext c, Object? name, Object? quantity, Object? unit) =>
    '${iso(name ?? '–')} · ${qty(quantity)} ${units(c)[unitIndex(unit)]}';

// ---------------------------------------------------------------------------
// One organization: details, document, status actions, tags (FR-OVAM-02, 06; FR-OQST-06)
// ---------------------------------------------------------------------------

class AdminAccountScreen extends StatefulWidget {
  final String id;
  const AdminAccountScreen({super.key, required this.id});

  @override
  State<AdminAccountScreen> createState() => _AdminAccountScreenState();
}

class _AdminAccountScreenState extends State<AdminAccountScreen> with LiveLoad {
  Map<String, dynamic> _r = const {};

  @override
  Future<void> fetch() async => _r = await AdminApi.account(widget.id);

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Organization', 'الجهة'), children: wait);
    final a = _r['account'] as Map;
    final id = widget.id;
    final status = '${a['status']}';
    final tags = (_r['active_tags'] as List? ?? const []).cast<Map>();
    return AppPage(
      title: '${a['name']}',
      kicker: categoryName(context, a['category']),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: accountPill(context, status)),
        AccountDetails(account: a, documentAvailable: _r['document_available'] == true),
        if (status == 'PENDING') RegistrationButtons(id: id),
        if (status == 'APPROVED' || status == 'SUSPENDED') AccountButtons(id: id, status: status),
        if (tags.isNotEmpty) ...[
          Label(tr(context, 'Tags', 'الوسوم')),
          for (final t in tags)
            RowCard(
              title: tr(context, '${t['name_en']}', '${t['name_ar']}'),
              pill: t['revoked'] == true ? Pill(tr(context, 'Revoked', 'مسحوب'), tone: Tone.mist) : null,
              note: t['revoked'] == true ? tr(context, 'Tap to re-enable', 'اضغط لإعادة التفعيل') : tr(context, 'Tap to revoke', 'اضغط للسحب'),
              onTap: () async {
                if (t['revoked'] == true) {
                  await attempt(context, () => AdminApi.reEnableTag(id, '${t['code']}'));
                  return;
                }
                final r = await reasonSheet(context, title: tr(context, 'Revoke tag?', 'سحب الوسم؟'), ok: tr(context, 'Revoke', 'سحب'));
                if (r == null || !context.mounted) return;
                if (await attempt(context, () => AdminApi.revokeTag(id, '${t['code']}', r)) && context.mounted) {
                  snack(context, tr(context, 'Tag revoked', 'تم سحب الوسم'));
                }
              },
            ),
        ],
        Label(tr(context, 'History', 'السجل')),
        Timeline([
          for (final h in (_r['status_history'] as List? ?? const []).cast<Map>().toList().reversed)
            ('${_statusWord(context, h['to_status'])}${h['reason'] == null ? '' : ' · ${h['reason']}'}', whenText(context, h['at'])),
        ]),
      ],
    );
  }
}

String _statusWord(BuildContext c, Object? s) => switch ('$s') {
      'PENDING' => tr(c, 'Registered', 'سجّل'),
      'APPROVED' => tr(c, 'Approved', 'مقبول'),
      'REJECTED' => tr(c, 'Rejected', 'مرفوض'),
      'SUSPENDED' => tr(c, 'Suspended', 'موقوف'),
      'DEACTIVATED' => tr(c, 'Deactivated', 'معطّل'),
      _ => '$s',
    };

/// Contact details and the registration document of an account.
class AccountDetails extends StatelessWidget {
  final Map account;
  final bool documentAvailable;
  const AccountDetails({super.key, required this.account, required this.documentAvailable});

  @override
  Widget build(BuildContext context) {
    final a = account;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      KvList([
        (tr(context, 'Email', 'البريد'), '${a['email'] ?? '–'}'),
        (tr(context, 'Phone', 'الهاتف'), '‎${a['phone'] ?? '–'}'),
        (tr(context, 'Contact person', 'جهة التواصل'), '${a['contact_person_name'] ?? '–'}'),
        if (a['registration_number'] != null) (tr(context, 'Registration no.', 'رقم التسجيل'), '${a['registration_number']}'),
        if (a['participant_count'] != null) (tr(context, 'Participants', 'المشاركون'), '${a['participant_count']}'),
        (tr(context, 'Address', 'العنوان'), '${a['address_text'] ?? '–'}'),
      ]),
      if (documentAvailable) ...[
        const SizedBox(height: 10),
        Btn(tr(context, 'Open document', 'فتح الوثيقة'),
            kind: BtnKind.outline,
            icon: Icons.description_outlined,
            onTap: () => saveDocument(context, '/admin/accounts/${a['id']}/document', 'registration-document')),
      ],
    ]);
  }
}

class RegistrationButtons extends StatelessWidget {
  final String id;
  const RegistrationButtons({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return BtnPair(
      Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
        final r = await reasonSheet(context, title: tr(context, 'Reject registration?', 'رفض التسجيل؟'), ok: tr(context, 'Reject', 'رفض'));
        if (r == null || !context.mounted) return;
        await attempt(context, () => AdminApi.rejectAccount(id, r));
      }),
      Btn(tr(context, 'Approve', 'قبول'), onTap: () => attempt(context, () => AdminApi.approveAccount(id))),
    );
  }
}

class AccountButtons extends StatelessWidget {
  final String id;
  final String status;
  const AccountButtons({super.key, required this.id, required this.status});

  @override
  Widget build(BuildContext context) {
    return BtnPair(
      status == 'APPROVED'
          ? Btn(tr(context, 'Suspend', 'إيقاف'), kind: BtnKind.outline, onTap: () async {
              final r = await reasonSheet(context,
                  title: tr(context, 'Suspend?', 'إيقاف؟'),
                  body: tr(context, 'Open proposals are cancelled.', 'تُلغى الاقتراحات المفتوحة.'),
                  ok: tr(context, 'Suspend', 'إيقاف'));
              if (r == null || !context.mounted) return;
              await attempt(context, () => AdminApi.suspendAccount(id, r));
            })
          : Btn(tr(context, 'Reactivate', 'إعادة تفعيل'), onTap: () => attempt(context, () => AdminApi.reactivateAccount(id))),
      Btn(tr(context, 'Deactivate', 'تعطيل'), kind: BtnKind.danger, onTap: () async {
        final r = await reasonSheet(context,
            title: tr(context, 'Deactivate?', 'تعطيل؟'), body: tr(context, 'This is permanent.', 'هذا نهائي.'), ok: tr(context, 'Deactivate', 'تعطيل'));
        if (r == null || !context.mounted) return;
        await attempt(context, () => AdminApi.deactivateAccount(id, r));
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Accounts: registrations, change requests, organizations
// ---------------------------------------------------------------------------

class LiveAdminAccounts extends StatefulWidget {
  const LiveAdminAccounts({super.key});

  @override
  State<LiveAdminAccounts> createState() => _LiveAdminAccountsState();
}

class _LiveAdminAccountsState extends State<LiveAdminAccounts> with LiveLoad {
  int _tab = 0;
  String? _open;
  List<Map<String, dynamic>> _new = const [], _changes = const [], _all = const [];
  final Map<String, Map<String, dynamic>> _details = {};

  @override
  Future<void> fetch() async {
    final r = await Future.wait([AdminApi.accounts(status: 'PENDING'), AdminApi.changeRequests(), AdminApi.accounts()]);
    _new = r[0];
    _changes = r[1];
    _all = r[2];
    if (_open != null && _new.any((a) => a['id'] == _open)) _details[_open!] = await AdminApi.account(_open!);
  }

  Future<void> _toggle(String id) async {
    if (_open == id) {
      setState(() => _open = null);
      return;
    }
    setState(() => _open = id);
    if (_details[id] == null) {
      if (await attempt(context, () async => _details[id] = await AdminApi.account(id)) && mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Accounts', 'الحسابات'),
      trailing: _logout(context),
      children: [
        Seg(
          items: [
            tr(context, 'New · ${_new.length}', 'جديد · ${_new.length}'),
            tr(context, 'Changes · ${_changes.length}', 'تعديلات · ${_changes.length}'),
            tr(context, 'All', 'الكل'),
          ],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (wait != null) ...wait,
        if (wait == null && _tab == 0) ...[
          if (_new.isEmpty) EmptyBox(tr(context, 'No registrations are waiting', 'لا تسجيلات بانتظارك')),
          for (final a in _new)
            Panel(
              onTap: () => _toggle('${a['id']}'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${a['name']}', style: F.body(context, w: FontWeight.w600)),
                      Text('${categoryName(context, a['category'])} · ${ago(context, a['submitted_at'])}',
                          style: F.body(context, size: 12.5, color: C.muted)),
                    ]),
                  ),
                  accountPill(context, a['status']),
                ]),
                if (_open == a['id'] && _details[a['id']] != null) ...[
                  const SizedBox(height: 10),
                  AccountDetails(
                      account: _details[a['id']]!['account'] as Map,
                      documentAvailable: _details[a['id']]!['document_available'] == true),
                  const SizedBox(height: 10),
                  RegistrationButtons(id: '${a['id']}'),
                ],
              ]),
            ),
        ],
        if (wait == null && _tab == 1) ...[
          if (_changes.isEmpty) EmptyBox(tr(context, 'No profile changes are waiting', 'لا تعديلات بانتظارك')),
          for (final c in _changes)
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                        c['requested_name'] != null && c['requested_name'] != c['current_name']
                            ? tr(context, 'Name change', 'تغيير الاسم')
                            : tr(context, 'Registration number change', 'تغيير رقم التسجيل'),
                        style: F.body(context, w: FontWeight.w600)),
                  ),
                  accountPill(context, c['status']),
                ]),
                Text('${c['account_name']} · ${ago(context, c['created_at'])}', style: F.body(context, size: 12.5, color: C.muted)),
                for (final pair in [
                  if (c['requested_name'] != null) (c['current_name'], c['requested_name']),
                  if (c['requested_registration_number'] != null) (c['current_registration_number'], c['requested_registration_number']),
                ]) ...[
                  const SizedBox(height: 10),
                  Tiles([
                    Panel(color: C.mist, border: C.mist, padding: const EdgeInsets.all(12), child: Text('${pair.$1 ?? '–'}', style: F.body(context, size: 13))),
                    Panel(
                        color: C.goldSoft,
                        border: C.goldSoft,
                        padding: const EdgeInsets.all(12),
                        child: Text('${pair.$2}', style: F.body(context, size: 13, w: FontWeight.w600))),
                  ]),
                ],
                if (c['document_available'] == true) ...[
                  const SizedBox(height: 10),
                  Btn(tr(context, 'Open document', 'فتح الوثيقة'),
                      kind: BtnKind.outline,
                      icon: Icons.description_outlined,
                      onTap: () => saveDocument(context, '/admin/change-requests/${c['id']}/document', 'change-request-document')),
                ],
                const SizedBox(height: 10),
                BtnPair(
                  Btn(tr(context, 'Reject', 'رفض'), kind: BtnKind.danger, onTap: () async {
                    final r = await reasonSheet(context, title: tr(context, 'Reject change?', 'رفض التعديل؟'), ok: tr(context, 'Reject', 'رفض'));
                    if (r == null || !context.mounted) return;
                    await attempt(context, () => AdminApi.rejectChangeRequest('${c['id']}', r));
                  }),
                  Btn(tr(context, 'Approve', 'قبول'), onTap: () => attempt(context, () => AdminApi.approveChangeRequest('${c['id']}'))),
                ),
              ]),
            ),
        ],
        if (wait == null && _tab == 2)
          for (final a in _all)
            Panel(
              onTap: () => go(context, AdminAccountScreen(id: '${a['id']}')),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${a['name']}', style: F.body(context, w: FontWeight.w600)),
                      Text(categoryName(context, a['category']), style: F.body(context, size: 12.5, color: C.muted)),
                    ]),
                  ),
                  accountPill(context, a['status']),
                ]),
                if (a['status'] == 'APPROVED' || a['status'] == 'SUSPENDED') ...[
                  const SizedBox(height: 12),
                  AccountButtons(id: '${a['id']}', status: '${a['status']}'),
                ],
              ]),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

String problemName(BuildContext c, Object? t) => switch ('$t') {
      'NO_SHOW' => tr(c, 'No-show', 'عدم حضور'),
      'ITEM_MISMATCH' => tr(c, 'Item mismatch', 'عدم تطابق العنصر'),
      'QUALITY_ISSUE' => tr(c, 'Quality issue', 'مشكلة جودة'),
      'CONDUCT' => tr(c, 'Conduct', 'سلوك'),
      'REVIEW' => tr(c, 'Reported review', 'تقييم مُبلغ عنه'),
      _ => tr(c, 'Other problem', 'مشكلة أخرى'),
    };

Pill reportPill(BuildContext c, Object? s) => switch ('$s') {
      'RESOLVED' => Pill(tr(c, 'Resolved', 'محلول'), tone: Tone.sky),
      'UNDER_INVESTIGATION' => Pill(tr(c, 'Investigating', 'قيد التحقيق'), tone: Tone.gold),
      _ => Pill(tr(c, 'Open', 'مفتوح'), tone: Tone.alert),
    };

String _parties(Map r) => [for (final p in (r['parties'] as List? ?? const [])) '${(p as Map)['name']}'].join(' · ');

class LiveAdminReports extends StatefulWidget {
  const LiveAdminReports({super.key});

  @override
  State<LiveAdminReports> createState() => _LiveAdminReportsState();
}

class _LiveAdminReportsState extends State<LiveAdminReports> with LiveLoad {
  int _tab = 0;
  List<Map<String, dynamic>> _donations = const [], _reviews = const [];

  @override
  Future<void> fetch() async {
    final r = await Future.wait([AdminApi.reports('DONATION'), AdminApi.reports('REVIEW')]);
    _donations = r[0];
    // A review report shows the review itself, which only its own page carries.
    _reviews = await Future.wait([for (final x in r[1]) AdminApi.report('${x['id']}')]);
  }

  int _unresolved(Iterable<Map> l) => l.where((r) => (r['report'] ?? r)['status'] != 'RESOLVED').length;

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Reports', 'البلاغات'),
      trailing: _logout(context),
      children: [
        Seg(
          items: [
            tr(context, 'Donations · ${_unresolved(_donations)}', 'تبرعات · ${_unresolved(_donations)}'),
            tr(context, 'Reviews · ${_unresolved(_reviews)}', 'تقييمات · ${_unresolved(_reviews)}'),
          ],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        if (wait != null) ...wait,
        if (wait == null && _tab == 0) ...[
          if (_donations.isEmpty) EmptyBox(tr(context, 'No donation reports', 'لا بلاغات تبرعات')),
          for (final r in _donations)
            Panel(
              onTap: () => go(context, AdminReportScreen(id: '${r['id']}')),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(problemName(context, r['problem_type']), style: F.body(context, size: 15, w: FontWeight.w600))),
                  reportPill(context, r['status']),
                ]),
                Text(_parties(r), style: F.body(context, size: 12.5, color: C.muted)),
                const SizedBox(height: 8),
                Text('"${r['description'] ?? ''}"', style: F.body(context, size: 13)),
                const SizedBox(height: 4),
                Text('${tr(context, 'Reported by', 'أبلغ عنه')} ${iso((r['reporter'] as Map?)?['name'] ?? '')} · ${ago(context, r['created_at'])}',
                    style: F.body(context, size: 12, color: C.muted)),
              ]),
            ),
        ],
        if (wait == null && _tab == 1) ...[
          if (_reviews.isEmpty) EmptyBox(tr(context, 'No reported reviews', 'لا تقييمات مُبلغ عنها')),
          for (final x in _reviews) _reviewPanel(context, x['report'] as Map, x['review'] as Map?),
        ],
      ],
    );
  }

  Widget _reviewPanel(BuildContext context, Map r, Map? review) {
    final open = r['status'] != 'RESOLVED';
    final reviewId = '${r['review_id']}';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(context, 'Reported review', 'تقييم مُبلغ عنه'), style: F.body(context, w: FontWeight.w600))),
          open
              ? Pill(tr(context, 'Open', 'مفتوح'), tone: Tone.alert)
              : (review?['status'] == 'REMOVED'
                  ? Pill(tr(context, 'Removed', 'حُذف'), tone: Tone.mist)
                  : Pill(tr(context, 'Kept', 'أُبقي'), tone: Tone.sky)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(_parties(r), style: F.body(context, size: 12.5, color: C.muted))),
          if (review?['overall_rating'] != null) Stars(value: (review!['overall_rating'] as num).toInt(), size: 14),
        ]),
        if (review?['comment'] != null) ...[
          const SizedBox(height: 6),
          Text('«${review!['comment']}»', style: F.body(context, size: 13)),
        ],
        const SizedBox(height: 6),
        Text('${tr(context, 'Why it was reported:', 'سبب البلاغ:')} ${r['description'] ?? '–'}', style: F.body(context, size: 12.5, color: C.muted)),
        if (!open && r['resolution_text'] != null)
          Text('${tr(context, 'Decision:', 'القرار:')} ${r['resolution_text']}', style: F.body(context, size: 12.5, color: C.muted)),
        if (open) ...[
          const SizedBox(height: 12),
          BtnPair(
            Btn(tr(context, 'Keep', 'إبقاء'), kind: BtnKind.outline, onTap: () async {
              final reason = await reasonSheet(context, title: tr(context, 'Keep review?', 'إبقاء التقييم؟'), ok: tr(context, 'Keep', 'إبقاء'), danger: false);
              if (reason == null || !context.mounted) return;
              await attempt(context, () => AdminApi.keepReview(reviewId, reason));
            }),
            Btn(tr(context, 'Remove', 'حذف'), kind: BtnKind.danger, onTap: () async {
              final reason = await reasonSheet(context, title: tr(context, 'Remove review?', 'حذف التقييم؟'), ok: tr(context, 'Remove', 'حذف'));
              if (reason == null || !context.mounted) return;
              await attempt(context, () => AdminApi.removeReview(reviewId, reason));
            }),
          ),
        ],
      ]),
    );
  }
}

/// One donation report: the donation, its messages, notes and the decision (FR-AM-02/03).
class AdminReportScreen extends StatefulWidget {
  final String id;
  const AdminReportScreen({super.key, required this.id});

  @override
  State<AdminReportScreen> createState() => _AdminReportScreenState();
}

class _AdminReportScreenState extends State<AdminReportScreen> with LiveLoad {
  Map _r = const {};
  Map<String, dynamic>? _donation;
  List<Map<String, dynamic>> _msgs = const [];
  final _note = TextEditingController();
  final _msg = TextEditingController();
  final _resolution = TextEditingController();
  bool _tried = false;

  @override
  Future<void> fetch() async {
    final r = (await AdminApi.report(widget.id))['report'] as Map;
    Map<String, dynamic>? d;
    var msgs = const <Map<String, dynamic>>[];
    if (r['donation_id'] != null) {
      try {
        d = await DonationsApi.detail('${r['donation_id']}');
        if ((d['conversation'] as Map?)?['can_read'] == true) msgs = await DonationsApi.messages('${r['donation_id']}');
      } on ApiError {
        d = null; // the report still shows without the donation
      }
    }
    _r = r;
    _donation = d;
    _msgs = msgs;
  }

  Widget _inputRow(BuildContext c, TextEditingController ctl, String hint, String btn, VoidCallback onTap) {
    return Row(children: [
      Expanded(child: TextField(controller: ctl, style: F.body(c, size: 13), decoration: fieldDeco(hint: hint))),
      const SizedBox(width: 8),
      SizedBox(width: 84, child: Btn(btn, kind: BtnKind.outline, onTap: onTap)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Report', 'بلاغ'), children: wait);
    final status = '${_r['status']}';
    final d = _donation;
    final underReview = d?['under_review'] != null || (d?['offer'] as Map?)?['status'] == 'UNDER_REVIEW';
    final donationId = '${_r['donation_id']}';
    final canPost = (d?['conversation'] as Map?)?['can_post'] == true;
    final notes = (_r['notes'] as List? ?? const []).cast<Map>();
    return AppPage(
      title: problemName(context, _r['problem_type']),
      kicker: tr(context, 'Report', 'بلاغ'),
      children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(_parties(_r), style: F.body(context, size: 15, w: FontWeight.w600))),
              reportPill(context, status),
            ]),
            Text('${tr(context, 'Reported by', 'أبلغ عنه')} ${iso((_r['reporter'] as Map?)?['name'] ?? '')} · ${whenText(context, _r['created_at'])}',
                style: F.body(context, size: 12.5, color: C.muted)),
            const SizedBox(height: 8),
            Text('"${_r['description'] ?? ''}"', style: F.body(context, size: 13)),
            if (d != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                Text(tr(context, 'Donation: ', 'التبرع: '), style: F.body(context, size: 12.5, color: C.muted)),
                Expanded(
                    child: Text(itemLine(context, (d['offer'] as Map)['item_name'], d['offer_quantity'], (d['offer'] as Map)['unit']),
                        style: F.body(context, size: 12.5))),
                underReview
                    ? Pill(tr(context, 'Under review', 'قيد المراجعة'), tone: Tone.alert)
                    : Pill(_statusName(context, (d['offer'] as Map)['status']), tone: Tone.gold),
              ]),
              if (underReview)
                Btn(tr(context, 'Extend, complete or cancel it', 'مدّده أو أكمله أو ألغه'),
                    kind: BtnKind.ghost, onTap: () => go(context, const AdminUnderReviewScreen())),
            ],
          ]),
        ),
        if (d != null) ...[
          Label(tr(context, 'Messages', 'الرسائل')),
          Panel(
            color: C.paper,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_msgs.isEmpty) Text(tr(context, 'No messages', 'لا رسائل'), style: F.body(context, size: 12.5, color: C.muted)),
              for (final m in _msgs)
                Text('${m['sender_type'] == 'ADMIN' ? tr(context, 'Administrator', 'المسؤول') : iso(m['sender_name'] ?? '')}: ${iso(m['body'] ?? '')}',
                    style: m['sender_type'] == 'ADMIN'
                        ? F.body(context, size: 12.5, color: C.goldInk, w: FontWeight.w600)
                        : F.body(context, size: 12.5)),
              if (canPost) ...[
                const SizedBox(height: 10),
                _inputRow(context, _msg, tr(context, 'Post as Administrator', 'انشر كمسؤول'), tr(context, 'Post', 'نشر'), () async {
                  final text = _msg.text.trim();
                  if (text.isEmpty) return;
                  if (await attempt(context, () => DonationsApi.sendMessage(donationId, text))) _msg.clear();
                }),
              ],
            ]),
          ),
        ],
        Label(tr(context, 'Internal notes', 'ملاحظات داخلية')),
        for (final n in notes) Notice('${n['body']}', tone: Tone.mist),
        _inputRow(context, _note, tr(context, 'Add note', 'أضف ملاحظة'), tr(context, 'Add', 'إضافة'), () async {
          final text = _note.text.trim();
          if (text.isEmpty) return;
          if (await attempt(context, () => AdminApi.addReportNote(widget.id, text))) _note.clear();
        }),
        if (status != 'RESOLVED') ...[
          BtnPair(
            Btn(tr(context, 'Investigate', 'تحقيق'),
                kind: BtnKind.outline,
                onTap: status == 'OPEN' ? () => attempt(context, () => AdminApi.investigateReport(widget.id)) : null),
            Btn(tr(context, 'Under review', 'قيد المراجعة'),
                kind: BtnKind.danger,
                onTap: underReview || d == null
                    ? null
                    : () async {
                        final r = await reasonSheet(context, title: tr(context, 'Move to under review?', 'نقل إلى المراجعة؟'), ok: tr(context, 'Move', 'نقل'));
                        if (r == null || !context.mounted) return;
                        await attempt(context, () => AdminApi.donationUnderReview(donationId, r));
                      }),
          ),
          Field(
            need: Need.required,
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
            await attempt(context, () => AdminApi.resolveReport(widget.id, _resolution.text.trim()));
          }),
        ],
        if (status == 'RESOLVED')
          Notice('${tr(context, 'Resolved. Both notified.', 'تم الحل وإبلاغ الطرفين.')} ${_r['resolution_text'] ?? ''}', tone: Tone.sky),
      ],
    );
  }
}

String _statusName(BuildContext c, Object? s) => switch ('$s') {
      'AVAILABLE' => tr(c, 'Available', 'متاح'),
      'OPEN' => tr(c, 'Open', 'مفتوح'),
      'MATCHED' => tr(c, 'Accepted', 'مقبول'),
      'COLLECTED' => tr(c, 'Collected', 'تم الاستلام'),
      'COMPLETED' => tr(c, 'Completed', 'مكتمل'),
      'FULFILLED' => tr(c, 'Fulfilled', 'مكتمل'),
      'CANCELLED' => tr(c, 'Cancelled', 'ملغى'),
      'CLOSED' => tr(c, 'Closed', 'مغلق'),
      'EXPIRED' => tr(c, 'Expired', 'منتهي'),
      'UNDER_REVIEW' => tr(c, 'Under review', 'قيد المراجعة'),
      _ => '$s',
    };

Tone _statusTone(Object? s) => switch ('$s') {
      'AVAILABLE' || 'OPEN' => Tone.sky,
      'COMPLETED' || 'FULFILLED' => Tone.green,
      'CANCELLED' || 'CLOSED' || 'EXPIRED' => Tone.mist,
      'UNDER_REVIEW' => Tone.alert,
      _ => Tone.gold,
    };

// ---------------------------------------------------------------------------
// Settings: matching weights and rules, featured spots
// ---------------------------------------------------------------------------

class _Rule {
  final String key, en, ar;
  final bool matching;
  const _Rule(this.key, this.en, this.ar, {this.matching = false});
}

const _rules = [
  _Rule('min_score', 'Minimum match score', 'أدنى درجة مطابقة', matching: true),
  _Rule('response_window_hours', 'Reply window (hours)', 'مهلة الرد (ساعات)', matching: true),
  _Rule('min_handoff_minutes', 'Minimum time overlap (minutes)', 'أدنى تداخل للوقت (دقائق)', matching: true),
  _Rule('collection_reminder_first_hours', 'Pickup reminder 1 (hours before)', 'تذكير الاستلام 1 (ساعات قبل)'),
  _Rule('collection_reminder_second_hours', 'Pickup reminder 2 (hours before)', 'تذكير الاستلام 2 (ساعات قبل)'),
  _Rule('confirmation_reminder_hours', 'Remind the missing side after (hours)', 'تذكير الطرف المتأخر بعد (ساعات)'),
  _Rule('under_review_limit_hours', 'Under review after (hours)', 'قيد المراجعة بعد (ساعات)'),
  _Rule('no_confirmation_after_agreed_hours', 'No confirmation after pickup (hours)', 'لا تأكيد بعد الاستلام (ساعات)'),
  _Rule('no_arrangement_limit_hours', 'No pickup agreed after (hours)', 'لا اتفاق على الاستلام بعد (ساعات)'),
  _Rule('under_review_highlight_days', 'Highlight under review after (days)', 'تمييز «قيد المراجعة» بعد (أيام)'),
  _Rule('top_contributors_n', 'Top donors shown (N)', 'عدد أكبر المتبرعين (N)'),
  _Rule('max_active_placements', 'Maximum active spots', 'أقصى عدد للمساحات النشطة'),
  _Rule('lockout_minutes', 'Sign-in lockout (minutes)', 'مدة قفل تسجيل الدخول (دقائق)'),
  _Rule('reset_link_minutes', 'Password reset link lasts (minutes)', 'صلاحية رابط إعادة كلمة المرور (دقائق)'),
];

const _weightKeys = ['suitability', 'quantity', 'location', 'availability', 'urgency'];
const _rankKeys = ['completed', 'estimated_kg', 'consistency', 'rating'];

class LiveAdminSettings extends StatefulWidget {
  const LiveAdminSettings({super.key});

  @override
  State<LiveAdminSettings> createState() => _LiveAdminSettingsState();
}

class _LiveAdminSettingsState extends State<LiveAdminSettings> with LiveLoad {
  Map<String, dynamic> _s = {}, _m = {};
  List<Map<String, dynamic>> _spots = const [], _suggested = const [], _donors = const [];
  bool _saved = false, _tried = false, _filled = false;
  int _gen = 0; // rebuilds the number fields after the server's values arrive

  @override
  Future<void> fetch() async {
    final r = await Future.wait<Object>([
      AdminApi.settings(),
      AdminApi.matchingSettings(),
      AdminApi.placements(),
      AdminApi.suggestions(),
      AdminApi.accounts(orgType: 'DONATOR', status: 'APPROVED'),
    ]);
    final s = r[0] as Map<String, dynamic>, m = r[1] as Map<String, dynamic>;
    // Keep what the administrator is typing; take the server's values the
    // first time and whenever the stored version moved on.
    if (!_filled || s['version'] != _s['version'] || m['version'] != _m['version']) {
      _s = _copy(s);
      _m = _copy(m);
      _filled = true;
      _gen++;
    }
    _spots = r[2] as List<Map<String, dynamic>>;
    _suggested = r[3] as List<Map<String, dynamic>>;
    _donors = r[4] as List<Map<String, dynamic>>;
  }

  Map<String, dynamic> _copy(Map<String, dynamic> m) => {
        for (final e in m.entries) e.key: e.value is Map ? Map<String, dynamic>.from(e.value as Map) : e.value,
      };

  int _v(Object? x) => (x as num?)?.toInt() ?? -1;

  Widget _numRow(BuildContext c, String label, int value, ValueChanged<int> onChanged) {
    return Row(children: [
      Expanded(child: Text(label, style: F.body(c, size: 13))),
      SizedBox(
        width: 72,
        child: TextFormField(
          key: ValueKey('$_gen-$label'),
          initialValue: '$value',
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: F.body(c, w: FontWeight.w600),
          decoration: fieldDeco(),
          onChanged: (v) {
            onChanged(int.tryParse(normalizeDigits(v)) ?? -1);
            setState(() => _saved = false);
          },
        ),
      ),
    ]);
  }

  Future<void> _addSpot([String? preset]) async {
    final maxSpots = _v(_s['max_active_placements']);
    if (_spots.where((p) => p['active_today'] == true).length >= maxSpots) {
      snack(context, tr(context, 'Already $maxSpots active spots (the maximum)', 'يوجد $maxSpots مساحات نشطة (الحد الأقصى)'));
      return;
    }
    if (_donors.isEmpty) {
      snack(context, tr(context, 'No approved business yet', 'لا توجد شركة مقبولة بعد'));
      return;
    }
    var org = _donors.indexWhere((d) => d['id'] == preset);
    if (org < 0) org = 0;
    var sponsored = false;
    DateTime? start, end;
    var tried = false;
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
              Choices(items: [for (final o in _donors) '${o['name']}'], selected: {org}, onTap: (i) => set(() => org = i)),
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
                Text(tr(s, 'Pick a start and an end on or after it', 'اختر بداية ونهاية في يومها أو بعده'), style: F.body(s, size: 12, color: C.alert)),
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
    await attempt(
        context,
        () => AdminApi.createPlacement({
              'organization_id': _donors[org]['id'],
              'label': sponsored ? 'SPONSORED' : 'FEATURED',
              'start_date': isoDate(start!),
              'end_date': isoDate(end!),
            }));
  }

  Future<void> _save() async {
    final w = _m['weights'] as Map, rw = _s['ranking_weights'] as Map;
    final okW = _weightKeys.fold<int>(0, (a, k) => a + _v(w[k])) == 100;
    final okR = _rankKeys.fold<int>(0, (a, k) => a + _v(rw[k])) == 100;
    final okD = _v(_m['near_distance_km']) > 0 && _v(_m['near_distance_km']) < _v(_m['max_distance_km']);
    final okN = _rules.every((r) => _v((r.matching ? _m : _s)[r.key]) >= 0);
    if (!(okW && okR && okD && okN)) {
      setState(() => _tried = true);
      return;
    }
    final sent = await attempt(context, () async {
      await AdminApi.saveMatchingSettings({
        for (final k in const ['weights', 'near_distance_km', 'max_distance_km', 'min_handoff_minutes', 'min_score', 'response_window_hours']) k: _m[k],
        'expected_version': _m['version'],
      });
      await AdminApi.saveSettings({
        for (final e in _s.entries)
          if (e.key != 'version' && e.key != 'updated_at') e.key: e.value,
        'expected_version': _s['version'],
      });
    });
    if (sent && mounted) {
      setState(() {
        _saved = true;
        _tried = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) {
      return AppPage(
          back: false, kicker: tr(context, 'Administrator', 'المسؤول'), title: tr(context, 'Settings', 'الإعدادات'), trailing: _logout(context), children: wait);
    }
    final w = _m['weights'] as Map, rw = _s['ranking_weights'] as Map;
    final total = _weightKeys.fold<int>(0, (a, k) => a + _v(w[k]));
    final rTotal = _rankKeys.fold<int>(0, (a, k) => a + _v(rw[k]));
    final okW = total == 100, okR = rTotal == 100;
    final okD = _v(_m['near_distance_km']) > 0 && _v(_m['near_distance_km']) < _v(_m['max_distance_km']);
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
    final maxSpots = _v(_s['max_active_placements']);
    return AppPage(
      back: false,
      kicker: tr(context, 'Administrator', 'المسؤول'),
      title: tr(context, 'Settings', 'الإعدادات'),
      trailing: _logout(context),
      gap: 12,
      children: [
        Label(tr(context, 'Match weights', 'أوزان المطابقة')),
        for (var i = 0; i < 5; i++) _numRow(context, names[i], _v(w[_weightKeys[i]]), (v) => w[_weightKeys[i]] = v),
        Notice(okW ? tr(context, 'Total 100', 'المجموع 100') : tr(context, 'Total $total · must be 100', 'المجموع $total · يجب أن يكون 100'),
            tone: okW ? Tone.sky : Tone.alert),
        Label(tr(context, 'Distance', 'المسافة')),
        _numRow(context, tr(context, 'Near (km)', 'قريب (كم)'), _v(_m['near_distance_km']), (v) => _m['near_distance_km'] = v),
        _numRow(context, tr(context, 'Max distance (km)', 'أقصى مسافة (كم)'), _v(_m['max_distance_km']), (v) => _m['max_distance_km'] = v),
        if (!okD)
          Text(tr(context, 'Near must be above 0 and less than max.', 'يجب أن يكون «قريب» أكبر من 0 وأقل من الحد الأقصى.'),
              style: F.body(context, size: 12, color: C.alert)),
        Label(tr(context, 'Rules and timers', 'القواعد والمؤقتات')),
        for (final r in _rules)
          _numRow(context, tr(context, r.en, r.ar), _v((r.matching ? _m : _s)[r.key]), (v) => (r.matching ? _m : _s)[r.key] = v),
        Label(tr(context, 'Top donors ranking weights', 'أوزان ترتيب أكبر المتبرعين')),
        for (var i = 0; i < 4; i++) _numRow(context, rNames[i], _v(rw[_rankKeys[i]]), (v) => rw[_rankKeys[i]] = v),
        Notice(okR ? tr(context, 'Total 100', 'المجموع 100') : tr(context, 'Total $rTotal · must be 100', 'المجموع $rTotal · يجب أن يكون 100'),
            tone: okR ? Tone.sky : Tone.alert),
        Text(tr(context, 'kg per meal and other factors are under Overview → Impact factors.', 'كغ لكل وجبة وبقية المعاملات في نظرة عامة ← معاملات الأثر.'),
            style: F.body(context, size: 11.5, color: C.muted)),
        Btn(tr(context, 'Save', 'حفظ'), onTap: _save),
        if (_tried) Text(tr(context, 'Fix the values first: totals of 100 and whole numbers.', 'صحّح القيم أولاً: مجموع 100 وأرقام صحيحة.'), style: F.body(context, size: 12, color: C.alert)),
        if (_saved) Notice(tr(context, 'Saved and logged with old and new values.', 'تم الحفظ والتسجيل بالقيم القديمة والجديدة.'), tone: Tone.sky),
        Label(tr(context, 'Featured spots · ${_spots.length} / $maxSpots', 'المساحات المميزة · ${_spots.length} / $maxSpots')),
        for (final p in _spots)
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
            child: Row(children: [
              LogoRing(size: 32, initials: initialsOf('${(p['organization'] as Map)['name']}')),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${(p['organization'] as Map)['name']}', style: F.body(context, w: FontWeight.w600)),
                  Text('${dayText(context, p['start_date'])} – ${dayText(context, p['end_date'])}', style: F.body(context, size: 12, color: C.muted)),
                ]),
              ),
              Pill(p['label'] == 'SPONSORED' ? tr(context, 'Sponsored', 'برعاية') : tr(context, 'Featured', 'مُميَّز'),
                  tone: p['label'] == 'SPONSORED' ? Tone.mist : Tone.navy),
              IconButton(
                tooltip: tr(context, 'Remove', 'إزالة'),
                onPressed: () => attempt(context, () => AdminApi.deletePlacement('${p['id']}')),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ]),
          ),
        Btn(tr(context, 'Add spot', 'أضف مساحة'), kind: BtnKind.outline, icon: Icons.add_rounded, onTap: _addSpot),
        if (_suggested.isNotEmpty) ...[
          Label(tr(context, 'Suggested: last month’s top donors', 'مقترح: أكبر المتبرعين في الشهر الماضي')),
          for (final t in _suggested)
            Panel(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Row(children: [
                Text('${t['rank']}', style: F.number(context, size: 18, color: C.gold)),
                const SizedBox(width: 10),
                LogoRing(size: 30, initials: initialsOf('${(t['organization'] as Map)['name']}')),
                const SizedBox(width: 10),
                Expanded(child: Text('${(t['organization'] as Map)['name']}', style: F.body(context, w: FontWeight.w600))),
                TextButton(
                  onPressed: () => _addSpot('${(t['organization'] as Map)['id']}'),
                  child: Text(tr(context, 'Feature', 'ميّزه'), style: F.body(context, size: 13, w: FontWeight.w600, color: C.goldInk)),
                ),
              ]),
            ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Under Review donations (FR-THC-06)
// ---------------------------------------------------------------------------

class LiveUnderReview extends StatefulWidget {
  const LiveUnderReview({super.key});

  @override
  State<LiveUnderReview> createState() => _LiveUnderReviewState();
}

class _LiveUnderReviewState extends State<LiveUnderReview> with LiveLoad {
  List<Map<String, dynamic>> _items = const [];
  final Map<String, Map<String, dynamic>> _details = {};

  @override
  Future<void> fetch() async {
    final items = await AdminApi.underReview();
    for (final d in items) {
      try {
        _details['${d['id']}'] = await DonationsApi.detail('${d['id']}');
      } on ApiError {
        _details.remove('${d['id']}');
      }
    }
    _items = items;
  }

  Future<void> _act(String id, String kind) async {
    final (String, String) t = switch (kind) {
      'extend' => (tr(context, 'Give 48 more hours?', 'منح 48 ساعة إضافية؟'), tr(context, 'Extend', 'تمديد')),
      'complete' => (tr(context, 'Mark as completed?', 'تحديد كمكتمل؟'), tr(context, 'Complete', 'إكمال')),
      _ => (tr(context, 'Cancel as failed collection?', 'إلغاء كاستلام فاشل؟'), tr(context, 'Cancel', 'إلغاء')),
    };
    final r = await reasonSheet(context,
        title: t.$1, body: tr(context, 'Both organizations are told, with your reason.', 'يُبلَّغ الطرفان بالسبب.'), ok: t.$2, danger: kind == 'cancel');
    if (r == null || !mounted) return;
    final sent = await attempt(context, () async {
      if (kind == 'extend') await AdminApi.extendReview(id, r);
      if (kind == 'complete') await AdminApi.completeDonation(id, r);
      if (kind == 'cancel') await AdminApi.cancelDonation(id, r);
    });
    if (sent && mounted) {
      snack(
          context,
          switch (kind) {
            'extend' => tr(context, 'Extended 48 h · reminder sent', 'مُدّد 48 ساعة · أُرسل تذكير'),
            'complete' => tr(context, 'Completed', 'مكتمل'),
            _ => tr(context, 'Cancelled · failed collection · quantity released', 'أُلغي · استلام فاشل · أُعيدت الكمية'),
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    return AppPage(
      center: true,
      title: tr(context, 'Under review', 'قيد المراجعة'),
      children: [
        Text(tr(context, 'Oldest first. Older ones are marked red.', 'الأقدم أولاً. الأقدم يُميَّز بالأحمر.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        if (wait != null) ...wait,
        if (wait == null && _items.isEmpty) EmptyBox(tr(context, 'No donation is under review', 'لا تبرع قيد المراجعة')),
        if (wait == null)
          for (final d in _items)
            Panel(
              attention: d['highlight'] == true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(itemLine(context, d['item_name'], d['offer_quantity'], d['unit']), style: F.body(context, size: 15, w: FontWeight.w600))),
                  Pill(_age(context, d['under_review_age_hours']), tone: d['highlight'] == true ? Tone.alert : Tone.gold),
                ]),
                Text(_who(d), style: F.body(context, size: 12.5, color: C.muted)),
                if ((_details['${d['id']}']?['under_review'] as Map?)?['reason'] != null) ...[
                  const SizedBox(height: 4),
                  Text('${(_details['${d['id']}']!['under_review'] as Map)['reason']}', style: F.body(context, size: 13)),
                ],
                const SizedBox(height: 10),
                Btn(tr(context, 'Give 48 more hours', 'امنح 48 ساعة إضافية'), kind: BtnKind.outline, onTap: () => _act('${d['id']}', 'extend')),
                const SizedBox(height: 8),
                BtnPair(
                  Btn(tr(context, 'Cancel it', 'ألغه'), kind: BtnKind.danger, onTap: () => _act('${d['id']}', 'cancel')),
                  Btn(tr(context, 'Complete it', 'أكمله'), onTap: () => _act('${d['id']}', 'complete')),
                ),
              ]),
            ),
      ],
    );
  }

  String _who(Map d) {
    final full = _details['${d['id']}'];
    final donor = (full?['donor'] as Map?)?['name'] ?? (full?['offer'] as Map?)?['owner_name'];
    final other = (d['counterparty'] as Map?)?['name'] ?? '';
    return donor == null ? '$other' : '$donor → $other';
  }
}

// ---------------------------------------------------------------------------
// Monitoring (FR-AM-05, FR-ITR-03/04)
// ---------------------------------------------------------------------------

class LiveMonitoring extends StatefulWidget {
  const LiveMonitoring({super.key});

  @override
  State<LiveMonitoring> createState() => _LiveMonitoringState();
}

class _LiveMonitoringState extends State<LiveMonitoring> with LiveLoad {
  int _period = 1; // week, month, year
  DateTime? _from, _to;
  bool _tried = false, _ready = false, _making = false;
  Map<String, dynamic> _m = const {}, _o = const {};

  bool get _datesBad => _from == null || _to == null || _to!.isBefore(_from!);

  @override
  Future<void> fetch() async {
    final now = DateTime.now();
    final from = switch (_period) {
      0 => now.subtract(const Duration(days: 6)),
      1 => DateTime(now.year, now.month, 1),
      _ => DateTime(now.year, 1, 1),
    };
    final r = await Future.wait([AdminApi.monitoring(from, now), AdminApi.overview(from, now)]);
    _m = r[0];
    _o = r[1];
  }

  Future<void> _report(String format) async {
    if (_datesBad) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _making = true);
    var saved = false;
    await attempt(context, () async {
      final id = await ImpactApi.generateReport(format, from: _from, to: _to, scope: 'PLATFORM');
      saved = await ImpactApi.saveReport(id, format);
    });
    if (!mounted) return;
    setState(() {
      _making = false;
      _ready = saved;
    });
    if (!saved) snack(context, tr(context, 'The report is not ready yet. Try again in a moment.', 'التقرير غير جاهز بعد. حاول بعد قليل.'));
  }

  String _counts(String type, List<String> statuses) {
    final rows = (_o['accounts_by_type_and_status'] as List? ?? const []).cast<Map>();
    int n(String s) => rows.where((r) => r['org_type'] == type && r['status'] == s).fold<int>(0, (a, r) => a + (r['count'] as num).toInt());
    return statuses.map(n).join(' / ');
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    final regs = (_m['new_registrations'] as List? ?? const []).cast<Map>();
    final rate = ((_m['completion_rate'] as num? ?? 0) * 100).round();
    return AppPage(
      center: true,
      title: tr(context, 'Monitoring', 'المتابعة'),
      children: [
        Seg(
          items: [tr(context, 'Week', 'أسبوع'), tr(context, 'Month', 'شهر'), tr(context, 'Year', 'سنة')],
          index: _period,
          onChanged: (i) {
            setState(() {
              _period = i;
              loading = true;
            });
            reload();
          },
        ),
        if (wait != null) ...wait,
        if (wait == null) ...[
          Label(tr(context, 'This period', 'هذه الفترة')),
          KvList([
            (tr(context, 'Accounts active (logged in)', 'حسابات نشطة (سجّلت دخولاً)'), '${_m['accounts_active'] ?? 0}'),
            (tr(context, 'New registrations', 'تسجيلات جديدة'), '${regs.fold<int>(0, (a, r) => a + (r['count'] as num).toInt())}'),
            (tr(context, 'Offers created', 'عروض جديدة'), '${_m['offers_created'] ?? 0}'),
            (tr(context, 'Requests created', 'طلبات جديدة'), '${_m['requests_created'] ?? 0}'),
            (tr(context, 'Donations confirmed', 'تبرعات مؤكدة'), '${_m['donations_confirmed'] ?? 0}'),
            (tr(context, 'Donations completed', 'تبرعات مكتملة'), '${_m['donations_completed'] ?? 0}'),
            (tr(context, 'Completion rate', 'نسبة الإنجاز'), '$rate%'),
          ]),
          Label(tr(context, 'New registrations by category', 'التسجيلات حسب الفئة')),
          if (regs.isEmpty) EmptyBox(tr(context, 'No new registrations', 'لا تسجيلات جديدة')),
          if (regs.isNotEmpty) KvList([for (final r in regs) (categoryName(context, r['category']), '${r['count']}')]),
          Label(tr(context, 'Right now', 'الآن')),
          KvList([
            (tr(context, 'Businesses · approved / pending / suspended', 'الشركات · مقبولة / معلّقة / موقوفة'), _counts('DONATOR', ['APPROVED', 'PENDING', 'SUSPENDED'])),
            (tr(context, 'Charities · approved / pending / suspended', 'الجمعيات · مقبولة / معلّقة / موقوفة'), _counts('RECEIVER', ['APPROVED', 'PENDING', 'SUSPENDED'])),
            (tr(context, 'Volunteer providers · approved / pending', 'مقدمو التطوع · مقبولة / معلّقة'), _counts('VOLUNTEER_PROVIDER', ['APPROVED', 'PENDING'])),
            (tr(context, 'Offers available now', 'عروض متاحة الآن'), '${_o['available_offers'] ?? 0}'),
            (tr(context, 'Active requests (open + matched)', 'طلبات نشطة (مفتوحة + مطابقة)'), '${_o['active_requests'] ?? 0}'),
          ]),
          Text(tr(context, 'Completion rate = completed ÷ donations confirmed in the period.', 'نسبة الإنجاز = المكتملة ÷ التبرعات المؤكدة في الفترة.'),
              style: F.body(context, size: 11.5, color: C.muted)),
        ],
        Label(tr(context, 'Platform report', 'تقرير المنصة')),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'From', 'من'), onPicked: (d) => setState(() => _from = d))),
          const SizedBox(width: 10),
          Expanded(child: DateField(pastOk: true, need: Need.required, label: tr(context, 'To', 'إلى'), onPicked: (d) => setState(() => _to = d))),
        ]),
        if (_tried && _datesBad)
          Text(tr(context, 'Pick a start and an end on or after it', 'اختر بداية ونهاية في يومها أو بعده'), style: F.body(context, size: 12, color: C.alert)),
        BtnPair(
          Btn('PDF', onTap: _making ? null : () => _report('PDF')),
          Btn('CSV', kind: BtnKind.outline, onTap: _making ? null : () => _report('CSV')),
        ),
        if (_making) const Center(child: CircularProgressIndicator(color: C.gold)),
        if (_ready) Notice(tr(context, 'Report ready to share.', 'التقرير جاهز للمشاركة.'), tone: Tone.sky, icon: Icons.ios_share_rounded),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Impact factors (FR-ITR-05)
// ---------------------------------------------------------------------------

const _factorKinds = ['KG_PER_MEAL', 'AVG_KG_PER_BOX', 'AVG_KG_PER_PIECE', 'WASTE_AVOIDED_PER_KG', 'CO2_AVOIDED_PER_KG'];
const _factorUnits = ['kg/meal', 'kg/box', 'kg/piece', 'kg/kg', 'kg CO₂/kg'];

String factorKindName(BuildContext c, Object? k) => switch ('$k') {
      'KG_PER_MEAL' => tr(c, 'kg per meal', 'كغ لكل وجبة'),
      'AVG_KG_PER_BOX' => tr(c, 'Average weight per box', 'متوسط وزن الصندوق'),
      'AVG_KG_PER_PIECE' => tr(c, 'Average weight per piece', 'متوسط وزن القطعة'),
      'WASTE_AVOIDED_PER_KG' => tr(c, 'Waste avoided per kg', 'الهدر المتجنَّب لكل كغ'),
      _ => tr(c, 'CO₂ avoided per kg', 'ثاني أكسيد الكربون المتجنَّب لكل كغ'),
    };

class LiveFactors extends StatefulWidget {
  const LiveFactors({super.key});

  @override
  State<LiveFactors> createState() => _LiveFactorsState();
}

class _LiveFactorsState extends State<LiveFactors> with LiveLoad {
  List<Map<String, dynamic>> _items = const [];
  bool _adding = false, _tried = false;
  int _kind = 0, _cat = 0;
  String _name = '', _value = '', _source = '';
  DateTime? _from;

  @override
  Future<void> fetch() async => _items = await AdminApi.factors();

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    final v = double.tryParse(normalizeDigits(_value.trim()));
    final bad = _name.trim().isEmpty || v == null || v <= 0 || _source.trim().isEmpty || _from == null;
    return AppPage(
      center: true,
      title: tr(context, 'Impact factors', 'معاملات الأثر'),
      children: [
        Text(tr(context, 'The factor in effect on the completion date is used. Old versions are kept.', 'يُستخدم المعامل الساري في تاريخ الاكتمال، وتُحفظ النسخ القديمة.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        if (wait != null) ...wait,
        if (wait == null)
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              for (final f in _items)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${f['name']}', style: F.body(context, w: FontWeight.w600)),
                        Text(
                            '${f['category'] == null ? tr(context, 'All food', 'كل الطعام') : categories(context)[catIndex(f['category'])]} · ${tr(context, 'since', 'منذ')} ${dayText(context, f['effective_date'], year: true)} · ${f['source']}',
                            style: F.body(context, size: 11.5, color: C.muted)),
                      ]),
                    ),
                    Text('${f['value']} ${f['unit']}', style: F.number(context, size: 16)),
                  ]),
                ),
            ]),
          ),
        if (!_adding)
          Btn(tr(context, 'Add a factor or new version', 'أضف معاملاً أو نسخة جديدة'),
              kind: BtnKind.outline, icon: Icons.add_rounded, onTap: () => setState(() => _adding = true))
        else ...[
          FieldTitle(tr(context, 'What it measures', 'ما الذي يقيسه'), need: Need.required),
          Choices(items: [for (final k in _factorKinds) factorKindName(context, k)], selected: {_kind}, onTap: (i) => setState(() => _kind = i)),
          Field(
              need: Need.required,
              label: tr(context, 'Name', 'الاسم'),
              hint: tr(context, 'e.g. CO₂ avoided per kg', 'مثال: ثاني أكسيد الكربون لكل كغ'),
              onChanged: (t) => setState(() => _name = t),
              error: _tried && _name.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null),
          Field(
              need: Need.required,
              label: '${tr(context, 'Value (above 0)', 'القيمة (أكبر من 0)')} · ${_factorUnits[_kind]}',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (t) => setState(() => _value = t),
              error: _tried && (v == null || v <= 0) ? tr(context, 'A number above 0', 'رقم أكبر من 0') : null),
          if (_kind != 0) ...[
            FieldTitle(tr(context, 'Category', 'الفئة'), need: Need.required),
            Choices(items: categories(context), selected: {_cat}, onTap: (i) => setState(() => _cat = i)),
          ],
          Field(
              need: Need.required,
              label: tr(context, 'Source', 'المصدر'),
              onChanged: (t) => setState(() => _source = t),
              error: _tried && _source.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null),
          DateField(
              need: Need.required,
              pastOk: true,
              label: tr(context, 'In effect from', 'ساري من'),
              onPicked: (d) => setState(() => _from = d),
              error: _tried && _from == null ? tr(context, 'Pick a date', 'اختر التاريخ') : null),
          Btn(tr(context, 'Save', 'حفظ'), onTap: () async {
            if (bad) {
              setState(() => _tried = true);
              return;
            }
            final sent = await attempt(
                context,
                () => AdminApi.saveFactor({
                      'kind': _factorKinds[_kind],
                      'name': _name.trim(),
                      'value': normalizeDigits(_value.trim()),
                      'unit': _factorUnits[_kind],
                      'category': _kind == 0 ? null : catCodes[_cat],
                      'source': _source.trim(),
                      'effective_date': isoDate(_from!),
                    }));
            if (sent && mounted) {
              setState(() {
                _adding = false;
                _tried = false;
              });
            }
          }),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tags (FR-OQST-01..07)
// ---------------------------------------------------------------------------

class LiveTags extends StatefulWidget {
  const LiveTags({super.key});

  @override
  State<LiveTags> createState() => _LiveTagsState();
}

class _LiveTagsState extends State<LiveTags> with LiveLoad {
  List<Map<String, dynamic>> _tags = const [], _recs = const [];
  Map<String, dynamic> _s = const {};

  @override
  Future<void> fetch() async {
    final r = await Future.wait<Object>([AdminApi.tags(), AdminApi.tagRecommendations(), AdminApi.settings()]);
    _tags = r[0] as List<Map<String, dynamic>>;
    _recs = r[1] as List<Map<String, dynamic>>;
    _s = r[2] as Map<String, dynamic>;
  }

  String _mode(BuildContext c, Object? m) => switch ('$m') {
        'RECOMMENDED' => tr(c, 'Recommended to you', 'يُقترح عليك'),
        _ => tr(c, 'Automatic', 'تلقائي'),
      };

  String _criteria(BuildContext c, Map t) {
    final k = t['criteria'] as Map? ?? const {};
    final parts = [
      if (k['min_average'] != null) tr(c, 'Average ≥ ${k['min_average']}', 'متوسط ≥ ${k['min_average']}'),
      if (k['min_reviews'] != null) tr(c, '≥ ${k['min_reviews']} reviews', '≥ ${k['min_reviews']} تقييمات'),
      if (k['min_completed'] != null) tr(c, '≥ ${k['min_completed']} completed', '≥ ${k['min_completed']} مكتملة'),
      if (k['top_n'] != null) tr(c, 'In the top ${k['top_n']}', 'ضمن أفضل ${k['top_n']}'),
    ];
    return parts.isEmpty ? tr(c, 'Every approved account', 'كل حساب مقبول') : parts.join(isAr(c) ? '، ' : ', ');
  }

  Future<void> _edit(Map t) async {
    if (t['mode'] == 'DERIVED') {
      snack(context, tr(context, 'Verified follows account approval and has no settings.', '«موثّق» يتبع قبول الحساب ولا إعدادات له.'));
      return;
    }
    final criteria = Map<String, dynamic>.from(t['criteria'] as Map? ?? const {});
    var mode = '${t['mode']}';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => StatefulBuilder(
        builder: (s, set) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 20, 22, 20 + MediaQuery.of(s).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr(s, '${t['name_en']}', '${t['name_ar']}'), style: F.display(s, size: 24)),
              const SizedBox(height: 14),
              Seg(
                items: [tr(s, 'Automatic', 'تلقائي'), tr(s, 'Recommended to you', 'يُقترح عليك')],
                index: mode == 'RECOMMENDED' ? 1 : 0,
                onChanged: (i) => set(() => mode = i == 1 ? 'RECOMMENDED' : 'AUTOMATIC'),
              ),
              for (final k in criteria.keys.toList()) ...[
                const SizedBox(height: 12),
                Field(
                  label: switch (k) {
                    'min_average' => tr(s, 'Minimum average rating', 'أدنى متوسط تقييم'),
                    'min_reviews' => tr(s, 'Minimum reviews', 'أدنى عدد تقييمات'),
                    'min_completed' => tr(s, 'Minimum completed donations', 'أدنى عدد تبرعات مكتملة'),
                    'top_n' => tr(s, 'Top N', 'أفضل N'),
                    _ => k,
                  },
                  initial: '${criteria[k]}',
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (v) => criteria[k] = num.tryParse(normalizeDigits(v.trim())) ?? criteria[k],
                ),
              ],
              const SizedBox(height: 18),
              Btn(tr(s, 'Save', 'حفظ'), onTap: () => Navigator.pop(s, true)),
              Text(tr(s, 'Applies from the next reassessment.', 'يسري من إعادة التقييم القادمة.'), textAlign: TextAlign.center, style: F.body(s, size: 11.5, color: C.muted)),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await attempt(context, () => AdminApi.updateTag('${t['code']}', {'mode': mode, 'criteria': criteria, 'expected_version': t['version']}));
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) return AppPage(center: true, title: tr(context, 'Tags', 'الوسوم'), children: wait);
    Widget group(String title, String code) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Label(title),
          const SizedBox(height: 8),
          for (final t in _tags.where((t) => t['group'] == code))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RowCard(
                title: tr(context, '${t['name_en']}', '${t['name_ar']}'),
                sub: _criteria(context, t),
                pill: Pill(_mode(context, t['mode']), tone: Tone.mist),
                onTap: () => _edit(t),
              ),
            ),
        ]);
    final schedule = const ['DAILY', 'WEEKLY', 'MONTHLY'].indexOf('${_s['tag_reassessment_schedule']}');
    return AppPage(
      center: true,
      title: tr(context, 'Tags', 'الوسوم'),
      children: [
        group(tr(context, 'Quality', 'الجودة'), 'QUALITY'),
        group(tr(context, 'Contribution', 'المساهمة'), 'CONTRIBUTION'),
        Label(tr(context, 'Premium recommendations', 'توصيات «مميّز»')),
        if (_recs.isEmpty) EmptyBox(tr(context, 'No recommendations are waiting', 'لا توصيات بانتظارك')),
        for (final r in _recs)
          Panel(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${(r['organization'] as Map?)?['name'] ?? r['account_name'] ?? ''}', style: F.body(context, w: FontWeight.w600)),
                  Text('${r['tag_code'] ?? ''} · ${ago(context, r['created_at'])}', style: F.body(context, size: 12, color: C.muted)),
                ]),
              ),
              if (r['status'] != null && r['status'] != 'PENDING')
                Pill(r['status'] == 'APPROVED' ? tr(context, 'Approved', 'تمت الموافقة') : tr(context, 'Declined', 'مرفوض'),
                    tone: r['status'] == 'APPROVED' ? Tone.sky : Tone.mist)
              else ...[
                TextButton(
                  onPressed: () => attempt(context, () => AdminApi.decideTagRecommendation('${r['id']}', false)),
                  child: Text(tr(context, 'Decline', 'رفض'), style: F.body(context, size: 13, color: C.alert)),
                ),
                TextButton(
                  onPressed: () => attempt(context, () => AdminApi.decideTagRecommendation('${r['id']}', true)),
                  child: Text(tr(context, 'Approve', 'موافقة'), style: F.body(context, size: 13, w: FontWeight.w600, color: C.goldInk)),
                ),
              ],
            ]),
          ),
        Label(tr(context, 'Reassess tags', 'إعادة تقييم الوسوم')),
        Seg(
          items: [tr(context, 'Daily', 'يومياً'), tr(context, 'Weekly', 'أسبوعياً'), tr(context, 'Monthly', 'شهرياً')],
          index: schedule < 0 ? 2 : schedule,
          onChanged: (i) => attempt(
              context,
              () => AdminApi.saveSettings({
                    for (final e in _s.entries)
                      if (e.key != 'version' && e.key != 'updated_at') e.key: e.value,
                    'tag_reassessment_schedule': const ['DAILY', 'WEEKLY', 'MONTHLY'][i],
                    'expected_version': _s['version'],
                  })),
        ),
        Text(tr(context, 'A revoked tag isn’t given back automatically until you re-enable it.', 'الوسم المسحوب لا يُعاد تلقائياً حتى تعيد تفعيله.'),
            style: F.body(context, size: 11.5, color: C.muted)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// All matches, read-only (PFR-AIDM-05)
// ---------------------------------------------------------------------------

class LiveMatches extends StatefulWidget {
  const LiveMatches({super.key});

  @override
  State<LiveMatches> createState() => _LiveMatchesState();
}

class _LiveMatchesState extends State<LiveMatches> with LiveLoad {
  int _filter = 0;
  String? _open;
  String _q = '';
  List<Map<String, dynamic>> _all = const [];
  final Map<String, Map<String, dynamic>> _details = {};

  @override
  Future<void> fetch() async => _all = await AdminApi.matches();

  int _group(Map m) => switch ('${m['status']}') {
        'PENDING' => 1,
        'DONOR_ACCEPTED' || 'RECEIVER_ACCEPTED' => 2,
        'CONFIRMED' => 3,
        _ => 4,
      };

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    final names = [
      tr(context, 'All', 'الكل'),
      tr(context, 'Waiting', 'بانتظار'),
      tr(context, 'One accepted', 'قبول طرف'),
      tr(context, 'Confirmed', 'مؤكدة'),
      tr(context, 'Closed', 'مغلقة'),
    ];
    String title(Map m) =>
        '${(m['offer'] as Map)['item_name']} → ${(m['request'] as Map)['item_name'] ?? categories(context)[catIndex((m['request'] as Map)['category'])]}';
    final q = _q.trim().toLowerCase();
    final shown = _all
        .where((m) => _filter == 0 || _group(m) == _filter)
        .where((m) => q.isEmpty || title(m).toLowerCase().contains(q) || '${(m['counterparty'] as Map?)?['name']}'.toLowerCase().contains(q))
        .toList();
    return AppPage(
      center: true,
      title: tr(context, 'All matches', 'كل المطابقات'),
      children: [
        Text(tr(context, 'Read only. Administrators can’t accept, reject or cancel matches.', 'للاطلاع فقط. لا يقبل المسؤول المطابقات ولا يرفضها ولا يلغيها.'),
            textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
        Choices(items: names, selected: {_filter}, onTap: (i) => setState(() => _filter = i)),
        TextField(
          style: F.body(context),
          onChanged: (v) => setState(() => _q = v),
          decoration: fieldDeco(hint: tr(context, 'Account, offer or request', 'حساب أو عرض أو طلب'), suffix: const Icon(Icons.search_rounded, color: C.goldInk)),
        ),
        if (wait != null) ...wait,
        if (wait == null && shown.isEmpty) EmptyBox(tr(context, 'No matches', 'لا مطابقات')),
        if (wait == null)
          for (final m in shown)
            Panel(
              onTap: () async {
                final id = '${m['id']}';
                setState(() => _open = _open == id ? null : id);
                if (_open == id && _details[id] == null) {
                  if (await attempt(context, () async => _details[id] = await AdminApi.match(id)) && mounted) setState(() {});
                }
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(title(m), style: F.body(context, w: FontWeight.w600))),
                  Text(qty(m['score']), style: F.number(context, size: 18, color: C.gold)),
                ]),
                Text('${(m['counterparty'] as Map?)?['name'] ?? ''} · ${names[_group(m)]}', style: F.body(context, size: 12, color: C.muted)),
                if (_open == m['id'] && _details[m['id']] != null) ...[
                  const SizedBox(height: 8),
                  KvList([
                    (tr(context, 'Same-item check', 'فحص النوع'), '${_details[m['id']]!['suitability_source'] ?? '–'}'),
                    (
                      tr(context, 'AI reason', 'سبب الذكاء الاصطناعي'),
                      tr(context, '${(_details[m['id']]!['explanation'] as Map?)?['text_en'] ?? '—'}', '${(_details[m['id']]!['explanation'] as Map?)?['text_ar'] ?? '—'}')
                    ),
                    (
                      tr(context, 'Weights used', 'الأوزان المستخدمة'),
                      [for (final k in _weightKeys) '${(_details[m['id']]!['weights'] as Map?)?[k] ?? '–'}'].join(' / ')
                    ),
                    (tr(context, 'Quantity fit', 'ملاءمة الكمية'), '${_details[m['id']]!['quantity_fit'] ?? '–'}'),
                    (tr(context, 'Distance', 'المسافة'), '~${_details[m['id']]!['approx_distance_km'] ?? '–'} ${tr(context, 'km', 'كم')}'),
                  ]),
                ],
              ]),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Action log (FR-AM-04)
// ---------------------------------------------------------------------------

class LiveLog extends StatefulWidget {
  const LiveLog({super.key});

  @override
  State<LiveLog> createState() => _LiveLogState();
}

class _LiveLogState extends State<LiveLog> with LiveLoad {
  int _filter = 0;
  List<Map<String, dynamic>> _all = const [];

  @override
  Future<void> fetch() async => _all = await AdminApi.actionLog();

  int _kind(Map a) => switch ('${a['target_type']}') {
        'account' || 'profile_change_request' => 1,
        'report' || 'review' || 'donation_match' => 2,
        _ => 3,
      };

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    final shown = _all.where((a) => _filter == 0 || _kind(a) == _filter).toList();
    return AppPage(
      center: true,
      title: tr(context, 'Action log', 'سجل الإجراءات'),
      children: [
        Choices(
          items: [tr(context, 'All', 'الكل'), tr(context, 'Accounts', 'الحسابات'), tr(context, 'Reports', 'البلاغات'), tr(context, 'Settings', 'الإعدادات')],
          selected: {_filter},
          onTap: (i) => setState(() => _filter = i),
        ),
        if (wait != null) ...wait,
        if (wait == null && shown.isEmpty) EmptyBox(tr(context, 'No actions yet', 'لا إجراءات بعد')),
        if (wait == null && shown.isNotEmpty)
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
                        Text(actionName(context, a['action']), style: F.body(context, w: FontWeight.w600)),
                        Text('${a['admin_name']}', style: F.body(context, size: 12, color: C.muted)),
                        if (a['reason'] != null) Text(tr(context, 'Reason: ${a['reason']}', 'السبب: ${a['reason']}'), style: F.body(context, size: 12, color: C.muted)),
                      ]),
                    ),
                    Text(ago(context, a['created_at']), style: F.body(context, size: 11.5, color: C.muted)),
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
// All records, read-only (PFR-DCM-01, PFR-CNM-01, FR-DHT-05, FR-USVR-11)
// ---------------------------------------------------------------------------

class LiveRecords extends StatefulWidget {
  const LiveRecords({super.key});

  @override
  State<LiveRecords> createState() => _LiveRecordsState();
}

class _LiveRecordsState extends State<LiveRecords> with LiveLoad {
  int _tab = 0;
  List<Map<String, dynamic>> _matches = const [], _donations = const [], _opps = const [];

  @override
  Future<void> fetch() async {
    final r = await Future.wait([AdminApi.matches(), AdminApi.donations(), AdminApi.opportunities()]);
    _matches = r[0];
    _donations = r[1];
    _opps = r[2];
  }

  /// The server has no list of every offer or request for administrators, so
  /// these two tabs show the ones that have at least one match.
  List<Map> _distinct(String side) {
    final seen = <Object?>{};
    return [
      for (final m in _matches)
        if (seen.add((m[side] as Map)['id'])) m[side] as Map,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    return AppPage(
      center: true,
      title: tr(context, 'All records', 'كل السجلات'),
      children: [
        Seg(
          items: [tr(context, 'Offers', 'العروض'), tr(context, 'Requests', 'الطلبات'), tr(context, 'Donations', 'التبرعات'), tr(context, 'Volunteering', 'التطوع')],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        Text(
            _tab < 2
                ? tr(context, 'Read only. Shows the ones that have at least one match. Drafts are private to their owner.',
                    'للاطلاع فقط. تظهر التي لها مطابقة واحدة على الأقل. المسودات خاصة بأصحابها.')
                : tr(context, 'Read only. Newest first.', 'للاطلاع فقط. الأحدث أولاً.'),
            textAlign: TextAlign.center,
            style: F.body(context, size: 12.5, color: C.muted)),
        if (wait != null) ...wait,
        if (wait == null && _tab == 0)
          for (final o in _distinct('offer'))
            RowCard(
              title: itemLine(context, o['item_name'], o['quantity'], o['unit']),
              sub: categories(context)[catIndex(o['category'])],
              onTap: () => go(context, AdminOfferScreen(id: '${o['id']}')),
            ),
        if (wait == null && _tab == 1)
          for (final r in _distinct('request'))
            RowCard(
              title: '${r['item_name'] ?? categories(context)[catIndex(r['category'])]} · ${units(context)[unitIndex(r['unit'])]}',
              sub: tr(context, 'Still needed: ${qty(r['remaining_quantity'])}', 'المتبقي: ${qty(r['remaining_quantity'])}'),
            ),
        if (wait == null && _tab == 2) ...[
          if (_donations.isEmpty) EmptyBox(tr(context, 'No donations yet', 'لا تبرعات بعد')),
          for (final d in _donations)
            RowCard(
              title: itemLine(context, d['item_name'], d['offer_quantity'], d['unit']),
              sub: '${(d['counterparty'] as Map?)?['name'] ?? ''} · ${dayText(context, d['confirmed_at'])}',
              pill: Pill(
                  d['offer_status'] == 'UNDER_REVIEW'
                      ? tr(context, 'Under review', 'قيد المراجعة')
                      : switch ('${d['view']}') {
                          'COMPLETED' => tr(context, 'Completed', 'مكتمل'),
                          'CANCELLED' => tr(context, 'Cancelled', 'ملغى'),
                          _ => tr(context, 'Active', 'نشط'),
                        },
                  tone: d['offer_status'] == 'UNDER_REVIEW'
                      ? Tone.alert
                      : switch ('${d['view']}') { 'COMPLETED' => Tone.green, 'CANCELLED' => Tone.mist, _ => Tone.gold }),
            ),
        ],
        if (wait == null && _tab == 3) ...[
          if (_opps.isEmpty) EmptyBox(tr(context, 'No volunteer posts yet', 'لا منشورات تطوع بعد')),
          for (final o in _opps)
            RowCard(
              title: '${o['title']}',
              sub: '${(o['charity'] as Map)['name']} · ${o['accepted_participants']} / ${o['volunteers_needed']}',
              note: oppWhen(context, o),
              pill: oppPill(context, o['status']),
            ),
        ],
      ],
    );
  }
}

/// An offer as the administrator sees it (read-only).
class AdminOfferScreen extends StatefulWidget {
  final String id;
  const AdminOfferScreen({super.key, required this.id});

  @override
  State<AdminOfferScreen> createState() => _AdminOfferScreenState();
}

class _AdminOfferScreenState extends State<AdminOfferScreen> with LiveLoad {
  Map _o = const {};
  Map _h = const {};

  @override
  Future<void> fetch() async {
    final r = await Future.wait<Object?>([
      Backend.call('GET', '/offers/${widget.id}'),
      Backend.call('GET', '/offers/${widget.id}/history'),
    ]);
    _o = (r[0] as Map)['offer'] as Map;
    _h = r[1] as Map;
  }

  @override
  Widget build(BuildContext context) {
    final wait = busy(context);
    if (wait != null) return AppPage(title: tr(context, 'Offer', 'عرض'), children: wait);
    return AppPage(
      title: '${_o['item_name']}',
      kicker: tr(context, 'Offer', 'عرض'),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: Pill(_statusName(context, _o['status']), tone: _statusTone(_o['status']))),
        KvList([
          (tr(context, 'Quantity', 'الكمية'), '${qty(_o['quantity'])} ${units(context)[unitIndex(_o['unit'])]}'),
          (tr(context, 'Category', 'الفئة'), categories(context)[catIndex(_o['category'])]),
          if (_o['expiry_date'] != null) (tr(context, 'Expires', 'ينتهي'), dayText(context, _o['expiry_date'], year: true)),
          (tr(context, 'Collection times', 'أوقات الاستلام'), windowsText(context, _o['collection_windows'])),
          (tr(context, 'Pickup location', 'موقع الاستلام'), '${_o['pickup_address_text'] ?? '–'}'),
          if (_o['notes'] != null) (tr(context, 'Notes', 'ملاحظات'), '${_o['notes']}'),
        ]),
        Label(tr(context, 'History', 'السجل')),
        Timeline(historyLines(context, _h)),
      ],
    );
  }
}
