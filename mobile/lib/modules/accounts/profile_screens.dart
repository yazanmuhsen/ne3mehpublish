import 'package:flutter/material.dart';

import '../../core/demo.dart';

import '../../core/backend.dart';
import '../../core/live_widgets.dart';
import '../../core/pickers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../impact/impact_api.dart';
import '../notifications/notifications_api.dart';
import '../notifications/notifications_screen.dart';
import '../reviews/reviews_api.dart';
import 'accounts_api.dart';
import 'start_screens.dart';

String _name(Role r) => switch (r) {
      Role.charity => Demo.charity,
      Role.donor => 'Al-Reef Bakery',
      Role.provider => 'Amman Valley University',
    };

String _type(BuildContext c, Role r) => switch (r) {
      Role.charity => tr(c, 'Charity', 'جمعية خيرية'),
      Role.donor => tr(c, 'Business', 'شركة'),
      Role.provider => tr(c, 'University', 'جامعة'),
    };

List<String> _tags(Role r) => switch (r) {
      Role.charity => ['Verified', 'Highly Rated'],
      Role.donor => ['Verified', 'Highly Rated', 'Premium', 'Top Contributor'],
      Role.provider => ['Verified'],
    };

Widget _logo(Role r, double size) => r == Role.charity
    ? LogoRing(size: size, charityLogo: true)
    : LogoRing(size: size, initials: r == Role.donor ? 'AR' : 'AV');

/// "Business", "Charity", "School"… from the account's category or type.
String orgTypeText(BuildContext c, Map o) => switch ('${o['category'] ?? ''}') {
      'BUSINESS' => tr(c, 'Business', 'شركة'),
      'CHARITY' => tr(c, 'Charity', 'جمعية خيرية'),
      'SCHOOL' => tr(c, 'School', 'مدرسة'),
      'UNIVERSITY' => tr(c, 'University', 'جامعة'),
      'INDEPENDENT_VOLUNTEER' => tr(c, 'Independent volunteer', 'متطوع مستقل'),
      _ => switch ('${o['org_type']}') {
          'DONATOR' => tr(c, 'Business', 'شركة'),
          'RECEIVER' => tr(c, 'Charity', 'جمعية خيرية'),
          _ => o['kind'] == 'INDEPENDENT' ? tr(c, 'Independent volunteer', 'متطوع مستقل') : tr(c, 'School / University', 'مدرسة / جامعة'),
        },
    };

Role roleOf(Map o) => switch ('${o['org_type']}') { 'DONATOR' => Role.donor, 'RECEIVER' => Role.charity, _ => Role.provider };

/// Name, type, tags, rating and description: shared by own and public view.
class _Header extends StatelessWidget {
  final Role role;
  /// Live: the organization from the server (GET /me or GET /organizations/{id}).
  final Map<String, dynamic>? org;
  const _Header(this.role, {this.org});

  @override
  Widget build(BuildContext context) {
    final rated = role != Role.provider;
    final o = org;
    final tags = o == null ? _tags(role) : tagNames(o['tags']);
    final rating = o?['rating'] as Map?;
    return Column(
      children: [
        o == null ? _logo(role, 108) : OrgLogo(size: 108, name: '${o['name']}', url: o['logo_url'] as String?),
        const SizedBox(height: 16),
        Text(o == null ? _name(role) : '${o['name']}', textAlign: TextAlign.center, style: F.display(context, size: 32)),
        const SizedBox(height: 2),
        Text(o == null ? _type(context, role) : orgTypeText(context, o), style: F.body(context, size: 13, color: C.muted)),
        const SizedBox(height: 10),
        // Quality and contribution tags are separate groups (FR-OQST-07).
        for (final g in [
          (tr(context, 'Quality', 'الجودة'), tags.where((t) => t != 'Top Contributor').toList()),
          (tr(context, 'Contribution', 'المساهمة'), tags.where((t) => t == 'Top Contributor').toList()),
        ])
          if (g.$2.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  Text(g.$1, style: F.body(context, size: 11.5, color: C.muted)),
                  ...tagPills(context, g.$2),
                ],
              ),
            ),
        if (rated) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.star_rounded, color: C.gold, size: 20),
              const SizedBox(width: 4),
              Text(o == null ? (role == Role.donor ? '4.9' : '4.8') : (rating == null ? '–' : '${rating['average']}'),
                  style: F.number(context, size: 18)),
              const SizedBox(width: 6),
              Text(
                  o == null
                      ? tr(context, '· 12 reviews', '· 12 تقييماً')
                      : (rating == null
                          ? tr(context, '· No ratings yet', '· لا تقييمات بعد')
                          : tr(context, '· ${rating['count']} reviews', '· ${rating['count']} تقييماً')),
                  style: F.body(context, size: 13, color: C.muted)),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(
            o != null
                ? '${o['description'] ?? ''}'
                : switch (role) {
              Role.charity when Demo.thareed => Demo.about(context),
              Role.charity => tr(context, 'Serving hot meals to families in East Amman since 1999.', 'نقدّم وجبات ساخنة للعائلات في شرق عمّان منذ 1999.'),
              Role.donor => tr(context, 'Neighbourhood bakery. Fresh bread and pastries every morning.', 'مخبز الحي. خبز ومعجنات طازجة كل صباح.'),
              Role.provider => tr(context, 'Student volunteering office.', 'مكتب العمل التطوعي للطلبة.'),
            },
            textAlign: TextAlign.center,
            textDirection: o != null ? dirOf('${o['description'] ?? ''}') : null,
            style: F.body(context, color: C.muted)),
      ],
    );
  }
}

/// Reviews list. Charities are rated on communication, coordination and
/// punctuality; businesses on quality, condition and freshness.
class _Reviews extends StatelessWidget {
  final Role role;
  /// Live: GET /organizations/{id}/reviews (items + rating).
  final Map<String, dynamic>? data;
  const _Reviews(this.role, {this.data});

  @override
  Widget build(BuildContext context) {
    final donor = role == Role.donor;
    final live = data != null;
    final items = [for (final r in (data?['items'] as List? ?? const [])) (r as Map).cast<String, dynamic>()];
    double avg(String key) {
      final v = [for (final r in items) if (r[key] != null) (r[key] as num).toDouble()];
      return v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
    }

    final rating = data?['rating'] as Map?;
    final parts = live
        ? (donor
            ? [(tr(context, 'Quality', 'الجودة'), avg('quality_rating')), (tr(context, 'Condition', 'الحالة'), avg('condition_rating')), (tr(context, 'Freshness', 'الطزاجة'), avg('freshness_rating'))]
            : [(tr(context, 'Communication', 'التواصل'), avg('communication_rating')), (tr(context, 'Coordination', 'التنسيق'), avg('coordination_rating')), (tr(context, 'Punctuality', 'الالتزام بالوقت'), avg('punctuality_rating'))])
        : donor
        ? [(tr(context, 'Quality', 'الجودة'), 4.9), (tr(context, 'Condition', 'الحالة'), 4.8), (tr(context, 'Freshness', 'الطزاجة'), 4.7)]
        : [(tr(context, 'Communication', 'التواصل'), 4.9), (tr(context, 'Coordination', 'التنسيق'), 4.8), (tr(context, 'Punctuality', 'الالتزام بالوقت'), 4.6)];
    final count = live ? items.length : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Label(donor ? tr(context, 'Reviews from charities', 'تقييمات الجمعيات') : tr(context, 'Reviews from businesses', 'تقييمات الشركات')),
        const SizedBox(height: 10),
        Panel(
          child: Row(
            children: [
              Column(
                children: [
                  Text(live ? (rating == null ? '–' : '${rating['average']}') : (donor ? '4.9' : '4.8'), style: F.number(context, size: 38)),
                  const SizedBox(height: 4),
                  Stars(value: live ? ((rating?['average'] as num?)?.round() ?? 0) : 5, size: 14),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    for (final p in parts)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(width: 92, child: Text(p.$1, style: F.body(context, size: 12, color: C.muted))),
                            Expanded(child: Bar(p.$2 / 5)),
                            const SizedBox(width: 8),
                            Text(p.$2.toStringAsFixed(1), style: F.body(context, size: 12, w: FontWeight.w600)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Newest first, with date, ratings, comment and the reviewer's current name (FR-ORR-06).
        if (live && items.isEmpty) EmptyBox(tr(context, 'No ratings yet', 'لا تقييمات بعد')),
        for (var i = 0; i < count; i++) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                            live
                                ? '${(items[i]['reviewer'] as Map)['name']}'
                                : donor ? (i == 0 ? 'Dar Al-Hanan' : Demo.charity) : (i == 0 ? 'Green Basket Market' : 'Al-Reef Bakery'),
                            style: F.body(context, w: FontWeight.w600)),
                        Text(
                            live
                                ? dayText(context, items[i]['created_at'], year: true)
                                : i == 0 ? tr(context, '27 Nov 2026', '27 نوفمبر 2026') : tr(context, '12 Nov 2026', '12 نوفمبر 2026'),
                            style: F.body(context, size: 11.5, color: C.muted)),
                      ]),
                    ),
                    Stars(value: live ? (items[i]['overall_rating'] as num).toInt() : 5 - i, size: 15),
                  ],
                ),
                if (donor) ...[
                  const SizedBox(height: 4),
                  Text(
                    (live ? items[i]['quantity_matched'] == true : i == 0)
                        ? tr(context, 'Quantity as agreed: Yes', 'الكمية كما اتُّفق: نعم')
                        : tr(context, 'Quantity as agreed: No', 'الكمية كما اتُّفق: لا'),
                    style: F.body(context, size: 12, color: C.muted),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                    live
                        ? '${items[i]['comment'] ?? ''}'
                        : i == 0
                        ? tr(context, 'Everything was fresh and on time.', 'كل شيء كان طازجاً وفي الوقت المحدد.')
                        : tr(context, 'Good, but one box was missing.', 'جيد، لكن نقص صندوق واحد.'),
                    style: F.body(context, size: 13)),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () async {
                      final r = await reasonSheet(context,
                          title: tr(context, 'Report review', 'الإبلاغ عن التقييم'),
                          ok: tr(context, 'Report', 'إبلاغ'));
                      if (r == null) return;
                      if (!context.mounted) return;
                      if (!await attempt(context, () => ReviewsApi.reportReview(live ? '${items[i]['id']}' : 'review-1', r))) return;
                      if (context.mounted) snack(context, tr(context, 'Reported', 'تم الإبلاغ'));
                    },
                    child: Text(tr(context, 'Report', 'إبلاغ'), style: F.body(context, size: 12, color: C.goldInk)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Own profile
// ---------------------------------------------------------------------------

class ProfileScreen extends StatefulWidget {
  final Role role;
  const ProfileScreen({super.key, required this.role});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with LiveLoad {
  bool _pendingChange = true;
  bool _mapOpen = false;
  int _period = 0;
  Map<String, dynamic>? _org, _reviews, _impact;
  int _unread = 0;
  int? _charities;

  bool get _approved => Backend.me?['status'] == 'APPROVED';

  @override
  Future<void> fetch() async {
    await Backend.refreshMe();
    final me = Backend.me!;
    _pendingChange = me['pending_change_request'] != null;
    _unread = await NotificationsApi.unreadCount();
    if (!_approved) return;
    _org = {...me, ...await AccountsApi.organization('${me['id']}')};
    if (widget.role != Role.provider) {
      _reviews = (await Backend.call('GET', '/organizations/${me['id']}/reviews') as Map).cast<String, dynamic>();
    }
    if (widget.role == Role.donor) {
      final now = DateTime.now();
      final from = switch (_period) {
        0 => DateTime(now.year, now.month, 1),
        1 => DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1, 1),
        _ => DateTime(now.year, 1, 1),
      };
      _impact = await ImpactApi.mine(from, now);
      _charities = await ImpactApi.myDistinctCharities(['MONTH', 'QUARTER', 'YEAR'][_period], '${me['id']}');
    }
  }

  String _unitTotal(String unit) {
    var t = 0.0;
    for (final v in (_impact?['verified_totals'] as List? ?? const [])) {
      if ((v as Map)['unit'] == unit) t += num0(v['quantity']);
    }
    return qty(t);
  }

  String get _estKg {
    var t = 0.0;
    for (final v in (_impact?['verified_totals'] as List? ?? const [])) {
      if ((v as Map)['unit'] == 'KG') t += num0(v['quantity']);
    }
    for (final e in (_impact?['estimates'] as List? ?? const [])) {
      if ((e as Map)['metric'] == 'ESTIMATED_KG') t += num0(e['value']);
    }
    return qty(t.roundToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    final live = Backend.live;
    final me = Backend.me ?? const <String, dynamic>{};
    final wait = busy(context);
    if (wait != null) return AppPage(back: false, title: tr(context, 'Profile', 'الملف'), children: wait);
    final indep = live ? Backend.independent : (role == Role.provider && demoProviderIndependent());
    return AppPage(
      back: false,
      title: tr(context, 'Profile', 'الملف'),
      trailing: RoundIcon(
        icon: Icons.edit_outlined,
        label: tr(context, 'Edit', 'تعديل'),
        onTap: () => go(context, EditProfileScreen(role: role)),
      ),
      children: [
        if (_pendingChange && !indep && !(Demo.thareed && role == Role.charity))
          Notice(
            tr(context, 'Name change waiting for approval', 'تغيير الاسم بانتظار الموافقة'),
            icon: Icons.schedule_rounded,
            action: SizedBox(
              width: 150,
              child: Btn(tr(context, 'Cancel', 'إلغاء'),
                  kind: BtnKind.danger, onTap: () async {
                    if (!await attempt(context, AccountsApi.cancelChangeRequest)) return;
                    if (mounted) setState(() => _pendingChange = false);
                  }),
            ),
          ),
        _Header(role, org: live ? (_org ?? me) : null),
        if (!live || _approved)
          Btn(tr(context, 'Public view', 'كما يراه الآخرون'),
              kind: BtnKind.ghost, onTap: () => go(context, PublicProfileScreen(role: role, id: live ? '${me['id']}' : null))),
        Row(
          children: [
            const Icon(Icons.lock_outline_rounded, size: 14, color: C.goldInk),
            const SizedBox(width: 6),
            Label(tr(context, 'Only you see this', 'خاص بك')),
          ],
        ),
        // Address box with gold and navy border; arrow opens the map pin.
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [C.blue, C.blueDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(18)),
          child: Container(
            decoration: BoxDecoration(
              color: C.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: C.gold, width: 2),
            ),
            child: Column(
              children: [
                Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                  leading: const Icon(Icons.place_outlined, color: C.goldInk),
                  title: Text(tr(context, 'Address', 'العنوان'), style: F.body(context, size: 12, color: C.muted)),
                  subtitle: Text(live ? '${me['address_text'] ?? '–'}' : (Demo.thareed && role == Role.charity ? Demo.address(context) : tr(context, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان')), style: F.body(context, w: FontWeight.w600)),
                  trailing: AnimatedRotation(
                    turns: _mapOpen ? 0.25 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.chevron_right_rounded, color: C.goldInk),
                  ),
                  onTap: () => setState(() => _mapOpen = !_mapOpen),
                  ),
                ),
                if (_mapOpen)
                  Container(
                    height: 150,
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    decoration: BoxDecoration(color: C.mist, borderRadius: BorderRadius.circular(12)),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.location_on_rounded, color: C.gold, size: 40),
                        if (live)
                          Text(
                              me['latitude'] == null
                                  ? tr(context, 'No pin yet', 'لا يوجد موقع بعد')
                                  : '${(me['latitude'] as num).toStringAsFixed(4)}, ${(me['longitude'] as num).toStringAsFixed(4)}',
                              style: F.body(context, size: 12, color: C.muted)),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
        KvList([
          (tr(context, 'Contact person', 'الشخص المسؤول'), live ? '${me['contact_person_name'] ?? '–'}' : 'Rana Haddad'),
          (tr(context, 'Phone', 'الهاتف'), live ? '${me['phone'] ?? '–'}' : '+962 79 555 0101'),
          (tr(context, 'Email 🔒', 'البريد 🔒'), live ? '${me['email']}' : 'hello@example.org'),
          if (!indep)
            (tr(context, 'Registration no.', 'رقم التسجيل'),
                live ? '${me['registration_number'] ?? '–'}' : role == Role.donor ? 'CR-204918' : (role == Role.charity ? 'NGO-7731' : 'EDU-1186')),
          if (indep)
            (tr(context, 'Participants', 'المشاركون'), live ? '${me['participant_count'] ?? '–'}' : '${demoProviderParticipants()}'),
        ]),
        Btn(tr(context, 'Reset password', 'إعادة تعيين كلمة المرور'),
            kind: BtnKind.outline,
            icon: Icons.mail_outline_rounded,
            onTap: () async {
              if (!await attempt(context, () => AccountsApi.requestPasswordReset(live ? '${me['email']}' : '[account email]'))) return;
              if (context.mounted) snack(context, tr(context, 'Link sent · valid 1 hour', 'أُرسل الرابط · صالح لساعة'));
            }),
        if (role == Role.donor && (!live || _approved)) ...[
          Label(tr(context, 'My contribution', 'مساهمتي')),
          Seg(
            items: [tr(context, 'Month', 'شهر'), tr(context, 'Quarter', 'ربع'), tr(context, 'Year', 'سنة')],
            index: _period,
            onChanged: (i) {
              setState(() => _period = i);
              if (live) reload();
            },
          ),
          // FR-ORA-01: completed donations, distinct charities, estimated kg and totals per unit.
          StatBand([
            (live ? '${_impact?['donations_completed'] ?? 0}' : ['7', '19', '64'][_period], tr(context, 'completed', 'مكتملة')),
            (live ? (_charities == null ? '–' : '$_charities') : ['3', '5', '9'][_period], tr(context, 'charities', 'جمعيات')),
            (live ? _estKg : ['74', '210', '690'][_period], tr(context, 'kg (est.)', 'كغ (تقديري)')),
          ]),
          KvList([
            (tr(context, 'kg', 'كغ'), live ? _unitTotal('KG') : ['18', '52', '170'][_period]),
            (tr(context, 'pieces', 'قطع'), live ? _unitTotal('PIECES') : ['160', '420', '1,380'][_period]),
            (tr(context, 'boxes', 'صناديق'), live ? _unitTotal('BOXES') : ['23', '61', '205'][_period]),
            (tr(context, 'litres', 'لتر'), live ? _unitTotal('LITRES') : ['12', '30', '96'][_period]),
          ]),
          Text(tr(context, 'Units are never added together. Litres are not turned into kg.', 'لا تُجمع الوحدات المختلفة، ولا تُحوَّل اللترات إلى كغ.'),
              style: F.body(context, size: 11.5, color: C.muted)),
        ],
        if (role != Role.provider && (!live || _reviews != null)) _Reviews(role, data: _reviews),
        Label(tr(context, 'Settings', 'الإعدادات')),
        Seg(
          items: const ['English', 'العربية'],
          index: isAr(context) ? 1 : 0,
          onChanged: (i) {
            appLocale.value = Locale(i == 0 ? 'en' : 'ar');
            AccountsApi.setLanguage(i == 0 ? 'en' : 'ar');
          },
        ),
        RowCard(
          leading: const Icon(Icons.notifications_none_rounded, color: C.goldInk),
          title: tr(context, 'Notifications', 'الإشعارات'),
          pill: live ? (_unread == 0 ? null : Pill('$_unread', tone: Tone.gold)) : const Pill('3', tone: Tone.gold),
          onTap: () => go(context, NotificationsScreen(role: role)),
        ),
        Btn(tr(context, 'Log out', 'تسجيل الخروج'),
            kind: BtnKind.danger,
            icon: Icons.logout_rounded,
            onTap: () async {
              await AccountsApi.logout();
              if (context.mounted) goFresh(context, const WelcomeScreen());
            }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Public view (what other organizations see)
// ---------------------------------------------------------------------------

class PublicProfileScreen extends StatefulWidget {
  final Role role;
  /// Live: the organization's id.
  final String? id;
  const PublicProfileScreen({super.key, required this.role, this.id});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> with LiveLoad {
  Map<String, dynamic>? _org, _reviews;

  @override
  Future<void> fetch() async {
    _org = await AccountsApi.organization(widget.id!);
    if (_org!['org_type'] != 'VOLUNTEER_PROVIDER') {
      _reviews = (await Backend.call('GET', '/organizations/${widget.id}/reviews') as Map).cast<String, dynamic>();
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = _org == null ? widget.role : roleOf(_org!);
    return AppPage(
      title: tr(context, 'Public view', 'العرض العام'),
      children: busy(context) ??
          [
            // Public profile: name, type, kind, description, logo, tags, rating only (FR-OVAM-05).
            _Header(role, org: _org),
            if (role != Role.provider) _Reviews(role, data: _reviews),
          ],
    );
  }
}

// ---------------------------------------------------------------------------
// Edit profile
// ---------------------------------------------------------------------------

class EditProfileScreen extends StatefulWidget {
  final Role role;
  const EditProfileScreen({super.key, required this.role});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late int _req = Backend.live && Backend.me?['pending_change_request'] != null ? 2 : 0; // 0 closed, 1 form, 2 sent
  final Map<String, dynamic> _me = Backend.me ?? const {};
  late final _desc = TextEditingController(text: '${_me['description'] ?? ''}');
  late final _addr = TextEditingController(text: '${_me['address_text'] ?? ''}');
  late final _contact = TextEditingController(text: '${_me['contact_person_name'] ?? ''}');
  late final _phone = TextEditingController(text: '${_me['phone'] ?? ''}');
  late final _nameCtl = TextEditingController(text: Backend.live ? '${_me['name'] ?? ''}' : _name(widget.role));
  late final _partCtl =
      TextEditingController(text: Backend.live ? '${_me['participant_count'] ?? ''}' : '${demoProviderParticipants()}');
  final _newName = TextEditingController(), _newReg = TextEditingController();
  (double, double)? _pin;
  Picked? _doc;
  int _logoGen = 0;

  @override
  void dispose() {
    for (final c in [_desc, _addr, _contact, _phone, _nameCtl, _partCtl, _newName, _newReg]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    final live = Backend.live;
    final indep = live ? Backend.independent : (role == Role.provider && demoProviderIndependent());
    return AppPage(
      title: tr(context, 'Edit profile', 'تعديل الملف'),
      children: [
        Row(
          children: [
            live
                ? OrgLogo(key: ValueKey(_logoGen), size: 76, name: Backend.myName, url: Backend.me?['logo_url'] as String?)
                : _logo(role, 76),
            const SizedBox(width: 16),
            Expanded(
              child: Btn(tr(context, 'Change logo', 'تغيير الشعار'),
                  kind: BtnKind.outline,
                  icon: Icons.image_outlined,
                  onTap: () async {
                    if (live) {
                      final f = await pickFile(pdf: false);
                      if (f == null || !context.mounted) return;
                      forgetServerImage(Backend.me?['logo_url'] as String?);
                      if (!await attempt(context, () => AccountsApi.uploadLogo(f))) return;
                      forgetServerImage(Backend.me?['logo_url'] as String?);
                      if (mounted) setState(() => _logoGen++);
                    } else {
                      await AccountsApi.uploadLogo();
                    }
                    if (context.mounted) snack(context, 'JPG · PNG ≤ 5 MB');
                  }),
            ),
          ],
        ),
        Field(need: Need.optional, label: tr(context, 'Description', 'الوصف'), maxLines: 4, maxLength: 500, controller: _desc),
        Field(need: Need.required, label: tr(context, 'Address', 'العنوان'), maxLength: 200, controller: _addr),
        Btn(tr(context, 'Move map pin', 'تحريك الموقع'),
            kind: BtnKind.outline, icon: Icons.place_outlined, onTap: () async {
              if (live) {
                final cur = _pin ??
                    (_me['latitude'] == null ? null : ((_me['latitude'] as num).toDouble(), (_me['longitude'] as num).toDouble()));
                final p = await pickPin(context, initial: cur);
                if (p == null || !context.mounted) return;
                _pin = p;
              }
              snack(context, tr(context, 'Pin saved', 'تم حفظ الموقع'));
            }),
        Field(need: Need.required, label: tr(context, 'Contact person', 'الشخص المسؤول'), controller: _contact),
        Field(need: Need.required, label: tr(context, 'Phone', 'الهاتف'), keyboard: TextInputType.phone, controller: _phone),
        Field(need: Need.required, label: tr(context, 'Email', 'البريد الإلكتروني'), initial: live ? '${_me['email'] ?? ''}' : 'hello@example.org', enabled: false,
            suffix: const Icon(Icons.lock_outline_rounded, size: 18)),
        // Only an Independent account edits its own name and participant count;
        // everyone else asks the administrator (FR-OVAM-05).
        if (indep) ...[
          Field(need: Need.required, label: tr(context, 'Name', 'الاسم'), controller: _nameCtl),
          Field(need: Need.required, label: tr(context, 'Participants', 'المشاركون'),
              controller: _partCtl, keyboard: TextInputType.number),
        ] else if (!live || _me['status'] == 'APPROVED') ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(context, 'Name & registration no.', 'الاسم ورقم التسجيل'),
                    style: F.body(context, w: FontWeight.w600)),
                Text(tr(context, 'Needs administrator approval', 'يتطلب موافقة المسؤول'),
                    style: F.body(context, size: 12, color: C.muted)),
                const SizedBox(height: 12),
                if (_req == 0)
                  Btn(tr(context, 'Request change', 'طلب تغيير'),
                      kind: BtnKind.outline, onTap: () => setState(() => _req = 1)),
                if (_req == 1) ...[
                  Field(need: live ? Need.optional : Need.required, label: tr(context, 'New name', 'الاسم الجديد'), controller: _newName),
                  const SizedBox(height: 10),
                  Field(need: live ? Need.optional : Need.required, label: tr(context, 'New registration no.', 'رقم التسجيل الجديد'), controller: _newReg,
                      help: live ? tr(context, 'A new number needs its document.', 'الرقم الجديد يحتاج وثيقته.') : null),
                  const SizedBox(height: 10),
                  Btn(_doc == null ? tr(context, 'Upload document', 'ارفع الوثيقة') : '✓ ${_doc!.name}',
                      kind: BtnKind.outline, icon: Icons.upload_file_outlined,
                      onTap: () async {
                        if (live) {
                          final f = await pickFile(pdf: true);
                          if (f == null || !context.mounted) return;
                          setState(() => _doc = f);
                        }
                        snack(context, 'PDF · JPG · PNG ≤ 5 MB');
                      }),
                  const SizedBox(height: 10),
                  Btn(tr(context, 'Send request', 'أرسل الطلب'), onTap: () async {
                    if (!await attempt(
                        context,
                        () => AccountsApi.createChangeRequest(
                            {'requested_name': _newName.text, 'requested_registration_number': _newReg.text},
                            document: _doc))) {
                      return;
                    }
                    if (mounted) setState(() => _req = 2);
                  }),
                ],
                if (_req == 2)
                  Notice(
                    tr(context, 'Waiting for approval', 'بانتظار الموافقة'),
                    icon: Icons.schedule_rounded,
                    action: SizedBox(
                      width: 150,
                      child: Btn(tr(context, 'Cancel', 'إلغاء'),
                          kind: BtnKind.danger, onTap: () async {
                            if (!await attempt(context, AccountsApi.cancelChangeRequest)) return;
                            if (mounted) setState(() => _req = 0);
                          }),
                    ),
                  ),
              ],
            ),
          ),
        ],
        Btn(tr(context, 'Save', 'حفظ'), onTap: () async {
          final changes = <String, Object?>{
            'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
            'address_text': _addr.text.trim(),
            'contact_person_name': _contact.text.trim(),
            'phone': normalizeDigits(_phone.text).replaceAll(RegExp(r'[\s-]'), ''),
            if (_pin != null) 'latitude': _pin!.$1,
            if (_pin != null) 'longitude': _pin!.$2,
            if (indep) 'name': _nameCtl.text.trim(),
            if (indep) 'participant_count': int.tryParse(normalizeDigits(_partCtl.text.trim())),
          };
          if (!await attempt(context, () => AccountsApi.updateProfile(changes))) return;
          if (!context.mounted) return;
          snack(context, tr(context, 'Saved', 'تم الحفظ'));
          Navigator.of(context).maybePop();
        }),
      ],
    );
  }
}
