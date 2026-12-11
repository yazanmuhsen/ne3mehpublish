import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../notifications/notifications_screen.dart';
import '../reviews/reviews_api.dart';
import 'accounts_api.dart';
import 'start_screens.dart';

String _name(Role r) => switch (r) {
      Role.charity => 'Tkiyet Um Ali',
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

/// Name, type, tags, rating and description: shared by own and public view.
class _Header extends StatelessWidget {
  final Role role;
  const _Header(this.role);

  @override
  Widget build(BuildContext context) {
    final rated = role != Role.provider;
    return Column(
      children: [
        _logo(role, 108),
        const SizedBox(height: 16),
        Text(_name(role), textAlign: TextAlign.center, style: F.display(context, size: 32)),
        const SizedBox(height: 2),
        Text(_type(context, role), style: F.body(context, size: 13, color: C.muted)),
        const SizedBox(height: 10),
        // Quality and contribution tags are separate groups (FR-OQST-07).
        for (final g in [
          (tr(context, 'Quality', 'الجودة'), _tags(role).where((t) => t != 'Top Contributor').toList()),
          (tr(context, 'Contribution', 'المساهمة'), _tags(role).where((t) => t == 'Top Contributor').toList()),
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
              Text(role == Role.donor ? '4.9' : '4.8', style: F.number(context, size: 18)),
              const SizedBox(width: 6),
              Text(tr(context, '· 12 reviews', '· 12 تقييماً'),
                  style: F.body(context, size: 13, color: C.muted)),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(
            switch (role) {
              Role.charity => tr(context, 'Serving hot meals to families in East Amman since 1999.', 'نقدّم وجبات ساخنة للعائلات في شرق عمّان منذ 1999.'),
              Role.donor => tr(context, 'Neighbourhood bakery. Fresh bread and pastries every morning.', 'مخبز الحي. خبز ومعجنات طازجة كل صباح.'),
              Role.provider => tr(context, 'Student volunteering office.', 'مكتب العمل التطوعي للطلبة.'),
            },
            textAlign: TextAlign.center,
            style: F.body(context, color: C.muted)),
      ],
    );
  }
}

/// Reviews list. Charities are rated on communication, coordination and
/// punctuality; businesses on quality, condition and freshness.
class _Reviews extends StatelessWidget {
  final Role role;
  const _Reviews(this.role);

  @override
  Widget build(BuildContext context) {
    final donor = role == Role.donor;
    final parts = donor
        ? [(tr(context, 'Quality', 'الجودة'), 4.9), (tr(context, 'Condition', 'الحالة'), 4.8), (tr(context, 'Freshness', 'الطزاجة'), 4.7)]
        : [(tr(context, 'Communication', 'التواصل'), 4.9), (tr(context, 'Coordination', 'التنسيق'), 4.8), (tr(context, 'Punctuality', 'الالتزام بالوقت'), 4.6)];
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
                  Text(donor ? '4.9' : '4.8', style: F.number(context, size: 38)),
                  const SizedBox(height: 4),
                  const Stars(value: 5, size: 14),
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
        for (var i = 0; i < 2; i++) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(donor ? (i == 0 ? 'Dar Al-Hanan' : 'Tkiyet Um Ali') : (i == 0 ? 'Green Basket Market' : 'Al-Reef Bakery'),
                            style: F.body(context, w: FontWeight.w600)),
                        Text(i == 0 ? tr(context, '27 Nov 2026', '27 نوفمبر 2026') : tr(context, '12 Nov 2026', '12 نوفمبر 2026'),
                            style: F.body(context, size: 11.5, color: C.muted)),
                      ]),
                    ),
                    Stars(value: 5 - i, size: 15),
                  ],
                ),
                if (donor) ...[
                  const SizedBox(height: 4),
                  Text(
                    i == 0
                        ? tr(context, 'Quantity as agreed: Yes', 'الكمية كما اتُّفق: نعم')
                        : tr(context, 'Quantity as agreed: No', 'الكمية كما اتُّفق: لا'),
                    style: F.body(context, size: 12, color: C.muted),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                    i == 0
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
                      await ReviewsApi.reportReview('review-1', r); // TODO(backend)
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

class _ProfileScreenState extends State<ProfileScreen> {
  bool _pendingChange = true;
  bool _mapOpen = false;
  int _period = 0;

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    return AppPage(
      back: false,
      title: tr(context, 'Profile', 'الملف'),
      trailing: RoundIcon(
        icon: Icons.edit_outlined,
        label: tr(context, 'Edit', 'تعديل'),
        onTap: () => go(context, EditProfileScreen(role: role)),
      ),
      children: [
        if (_pendingChange && !(role == Role.provider && demoProviderIndependent()))
          Notice(
            tr(context, 'Name change waiting for approval', 'تغيير الاسم بانتظار الموافقة'),
            icon: Icons.schedule_rounded,
            action: SizedBox(
              width: 150,
              child: Btn(tr(context, 'Cancel', 'إلغاء'),
                  kind: BtnKind.danger, onTap: () async {
                    await AccountsApi.cancelChangeRequest(); // TODO(backend)
                    if (mounted) setState(() => _pendingChange = false);
                  }),
            ),
          ),
        _Header(role),
        Btn(tr(context, 'Public view', 'كما يراه الآخرون'),
            kind: BtnKind.ghost, onTap: () => go(context, PublicProfileScreen(role: role))),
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
                  subtitle: Text(tr(context, '12 Al-Madina St, Jabal Amman', '12 شارع المدينة، جبل عمّان'), style: F.body(context, w: FontWeight.w600)),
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
                    child: const Center(child: Icon(Icons.location_on_rounded, color: C.gold, size: 40)),
                  ),
              ],
            ),
          ),
        ),
        KvList([
          (tr(context, 'Contact person', 'الشخص المسؤول'), 'Rana Haddad'),
          (tr(context, 'Phone', 'الهاتف'), '+962 79 555 0101'),
          (tr(context, 'Email 🔒', 'البريد 🔒'), 'hello@example.org'),
          if (!(role == Role.provider && demoProviderIndependent()))
            (tr(context, 'Registration no.', 'رقم التسجيل'), role == Role.donor ? 'CR-204918' : (role == Role.charity ? 'NGO-7731' : 'EDU-1186')),
          if (role == Role.provider && demoProviderIndependent())
            (tr(context, 'Participants', 'المشاركون'), '${demoProviderParticipants()}'),
        ]),
        Btn(tr(context, 'Reset password', 'إعادة تعيين كلمة المرور'),
            kind: BtnKind.outline,
            icon: Icons.mail_outline_rounded,
            onTap: () async {
              await AccountsApi.requestPasswordReset('[account email]'); // TODO(backend)
              if (context.mounted) snack(context, tr(context, 'Link sent · valid 1 hour', 'أُرسل الرابط · صالح لساعة'));
            }),
        if (role == Role.donor) ...[
          Label(tr(context, 'My contribution', 'مساهمتي')),
          Seg(
            items: [tr(context, 'Month', 'شهر'), tr(context, 'Quarter', 'ربع'), tr(context, 'Year', 'سنة')],
            index: _period,
            onChanged: (i) => setState(() => _period = i),
          ),
          // FR-ORA-01: completed donations, distinct charities, estimated kg and totals per unit.
          StatBand([
            (['7', '19', '64'][_period], tr(context, 'completed', 'مكتملة')),
            (['3', '5', '9'][_period], tr(context, 'charities', 'جمعيات')),
            (['74', '210', '690'][_period], tr(context, 'kg (est.)', 'كغ (تقديري)')),
          ]),
          KvList([
            (tr(context, 'kg', 'كغ'), ['18', '52', '170'][_period]),
            (tr(context, 'pieces', 'قطع'), ['160', '420', '1,380'][_period]),
            (tr(context, 'boxes', 'صناديق'), ['23', '61', '205'][_period]),
            (tr(context, 'litres', 'لتر'), ['12', '30', '96'][_period]),
          ]),
          Text(tr(context, 'Units are never added together. Litres are not turned into kg.', 'لا تُجمع الوحدات المختلفة، ولا تُحوَّل اللترات إلى كغ.'),
              style: F.body(context, size: 11.5, color: C.muted)),
        ],
        if (role != Role.provider) _Reviews(role),
        Label(tr(context, 'Settings', 'الإعدادات')),
        Seg(
          items: const ['English', 'العربية'],
          index: isAr(context) ? 1 : 0,
          onChanged: (i) {
            appLocale.value = Locale(i == 0 ? 'en' : 'ar');
            AccountsApi.setLanguage(i == 0 ? 'en' : 'ar'); // TODO(backend)
          },
        ),
        RowCard(
          leading: const Icon(Icons.notifications_none_rounded, color: C.goldInk),
          title: tr(context, 'Notifications', 'الإشعارات'),
          pill: const Pill('3', tone: Tone.gold),
          onTap: () => go(context, NotificationsScreen(role: role)),
        ),
        Btn(tr(context, 'Log out', 'تسجيل الخروج'),
            kind: BtnKind.danger,
            icon: Icons.logout_rounded,
            onTap: () {
              AccountsApi.logout(); // TODO(backend)
              goFresh(context, const WelcomeScreen());
            }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Public view (what other organizations see)
// ---------------------------------------------------------------------------

class PublicProfileScreen extends StatelessWidget {
  final Role role;
  const PublicProfileScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: tr(context, 'Public view', 'العرض العام'),
      children: [
        // Public profile: name, type, kind, description, logo, tags, rating only (FR-OVAM-05).
        _Header(role),
        if (role != Role.provider) _Reviews(role),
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
  int _req = 0; // 0 closed, 1 form, 2 sent

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    return AppPage(
      title: tr(context, 'Edit profile', 'تعديل الملف'),
      children: [
        Row(
          children: [
            _logo(role, 76),
            const SizedBox(width: 16),
            Expanded(
              child: Btn(tr(context, 'Change logo', 'تغيير الشعار'),
                  kind: BtnKind.outline,
                  icon: Icons.image_outlined,
                  onTap: () async {
                    await AccountsApi.uploadLogo(); // TODO(backend): image picker + upload
                    if (context.mounted) snack(context, 'JPG · PNG ≤ 5 MB');
                  }),
            ),
          ],
        ),
        Field(need: Need.optional, label: tr(context, 'Description', 'الوصف'), maxLines: 4, maxLength: 500),
        Field(need: Need.required, label: tr(context, 'Address', 'العنوان'), maxLength: 200),
        Btn(tr(context, 'Move map pin', 'تحريك الموقع'),
            kind: BtnKind.outline, icon: Icons.place_outlined, onTap: () => snack(context, tr(context, 'Pin saved', 'تم حفظ الموقع'))),
        Field(need: Need.required, label: tr(context, 'Contact person', 'الشخص المسؤول')),
        Field(need: Need.required, label: tr(context, 'Phone', 'الهاتف'), keyboard: TextInputType.phone),
        Field(need: Need.required, label: tr(context, 'Email', 'البريد الإلكتروني'), initial: 'hello@example.org', enabled: false,
            suffix: const Icon(Icons.lock_outline_rounded, size: 18)),
        // Only an Independent account edits its own name and participant count;
        // everyone else asks the administrator (FR-OVAM-05).
        if (role == Role.provider && demoProviderIndependent()) ...[
          Field(need: Need.required, label: tr(context, 'Name', 'الاسم'), initial: _name(role)),
          Field(need: Need.required, label: tr(context, 'Participants', 'المشاركون'),
              initial: '${demoProviderParticipants()}', keyboard: TextInputType.number),
        ] else ...[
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
                  Field(need: Need.required, label: tr(context, 'New name', 'الاسم الجديد')),
                  const SizedBox(height: 10),
                  Field(need: Need.required, label: tr(context, 'New registration no.', 'رقم التسجيل الجديد')),
                  const SizedBox(height: 10),
                  Btn(tr(context, 'Upload document', 'ارفع الوثيقة'),
                      kind: BtnKind.outline, icon: Icons.upload_file_outlined,
                      onTap: () => snack(context, 'PDF · JPG · PNG ≤ 5 MB')), // TODO(backend): file picker
                  const SizedBox(height: 10),
                  Btn(tr(context, 'Send request', 'أرسل الطلب'), onTap: () async {
                    await AccountsApi.createChangeRequest({}); // TODO(backend): name / registration no. + document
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
                            await AccountsApi.cancelChangeRequest(); // TODO(backend)
                            if (mounted) setState(() => _req = 0);
                          }),
                    ),
                  ),
              ],
            ),
          ),
        ],
        Btn(tr(context, 'Save', 'حفظ'), onTap: () async {
          await AccountsApi.updateProfile({}); // TODO(backend): PATCH /me with the edited fields
          if (!context.mounted) return;
          snack(context, tr(context, 'Saved', 'تم الحفظ'));
          Navigator.of(context).maybePop();
        }),
      ],
    );
  }
}
