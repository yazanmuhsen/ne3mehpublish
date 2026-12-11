import 'package:flutter/material.dart';

import '../../core/backend.dart';
import '../../core/pickers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shells.dart';
import 'accounts_api.dart';

/// Where a logged-in account lands (live mode): its role's tabs, or the
/// status page while it is waiting, rejected or suspended.
Widget homeFor(Map<String, dynamic> a) {
  if (a['role'] == 'ADMIN') return const AdminApp();
  switch (a['status']) {
    case 'PENDING':
      return const AccountStatusScreen(status: AccountState.pending);
    case 'REJECTED':
      return AccountStatusScreen(status: AccountState.rejected, reason: (a['last_decision'] as Map?)?['reason'] as String?);
    case 'SUSPENDED':
    case 'DEACTIVATED':
      return const AccountStatusScreen(status: AccountState.suspended);
  }
  return switch (a['org_type']) {
    'DONATOR' => const DonorApp(),
    'RECEIVER' => const CharityApp(),
    _ => const ProviderApp(),
  };
}

/// The first page after the opening animation.
Widget startPage() => Backend.live && Backend.me != null ? homeFor(Backend.me!) : const WelcomeScreen();

// ---------------------------------------------------------------------------
// Welcome
// ---------------------------------------------------------------------------

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = isAr(context);
    return Scaffold(
      backgroundColor: C.paper,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 16, 26, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SizedBox(
                  width: 170,
                  child: Seg(
                    items: const ['English', 'العربية'],
                    index: ar ? 1 : 0,
                    onChanged: (i) => appLocale.value = Locale(i == 0 ? 'en' : 'ar'),
                  ),
                ),
              ),
              const Spacer(),
              Center(child: Image.asset('assets/ne3meh.png', width: 250)),
              const SizedBox(height: 28),
              Text(
                tr(context, 'Surplus, shared well.', 'فائض الخير، يُشارَك بإحسان.'),
                textAlign: TextAlign.center,
                style: F.display(context, size: 28),
              ),
              const SizedBox(height: 14),
              const Center(child: SizedBox(width: 60, child: GoldRule())),
              const Spacer(),
              Btn(tr(context, 'Log in', 'تسجيل الدخول'),
                  onTap: () => go(context, const LoginScreen())),
              const SizedBox(height: 10),
              Btn(tr(context, 'Register', 'تسجيل جهة جديدة'),
                  kind: BtnKind.outline, onTap: () => go(context, const RegisterScreen())),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Log in / reset password
// ---------------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  int _fails = 0;
  bool _forgot = false;
  bool _sent = false;
  String _email = '', _pw = '';

  bool _lockedLive = false, _busy = false;
  String? _liveError;

  bool get _locked => Backend.live ? _lockedLive : _fails >= 5;

  /// Live mode with a development server: the seeded accounts, one tap each.
  void _seedLogin() {
    const accounts = [
      ('Business (Donator)', 'شركة (متبرع)', Icons.storefront_outlined, 'donator@ne3meh.test'),
      ('Charity', 'جمعية', Icons.volunteer_activism_outlined, 'receiver@ne3meh.test'),
      ('Second business', 'شركة ثانية', Icons.bakery_dining_outlined, 'bakery@ne3meh.test'),
      ('Second charity', 'جمعية ثانية', Icons.child_care_outlined, 'orphans@ne3meh.test'),
      ('School', 'مدرسة', Icons.school_outlined, 'school@ne3meh.test'),
      ('Volunteer group', 'مجموعة تطوعية', Icons.groups_outlined, 'volunteer@ne3meh.test'),
      ('Administrator', 'مسؤول', Icons.admin_panel_settings_outlined, 'admin@ne3meh.test'),
      ('New account (under review)', 'حساب جديد (قيد المراجعة)', Icons.hourglass_empty_rounded, 'pending@ne3meh.test'),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Label(tr(s, 'Demo account', 'حساب تجريبي')),
              ),
            ),
            for (final a in accounts)
              ListTile(
                leading: Icon(a.$3, color: C.goldInk),
                title: Text(tr(s, a.$1, a.$2), style: F.body(s, w: FontWeight.w600)),
                subtitle: Text(a.$4, style: F.body(s, size: 12, color: C.muted)),
                onTap: () {
                  Navigator.pop(s);
                  _email = a.$4;
                  _pw = Backend.seedPassword;
                  _login();
                },
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _server() async {
    final ctl = TextEditingController(text: Backend.base);
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) => Padding(
        padding: EdgeInsets.fromLTRB(22, 24, 22, 16 + MediaQuery.of(s).viewInsets.bottom),
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr(s, 'Server', 'الخادم'), style: F.display(s, size: 26)),
            const SizedBox(height: 6),
            Text(tr(s, 'The address of the Ne3meh backend, ending in /api/v1.', 'عنوان خادم نعمة، وينتهي بـ ‎/api/v1.'),
                style: F.body(s, size: 12.5, color: C.muted)),
            const SizedBox(height: 14),
            Field(label: tr(s, 'Address', 'العنوان'), controller: ctl, keyboard: TextInputType.url),
            const SizedBox(height: 12),
            Btn(tr(s, 'Save', 'حفظ'), onTap: () => Navigator.pop(s, ctl.text)),
            Btn(tr(s, 'Back', 'رجوع'), kind: BtnKind.ghost, onTap: () => Navigator.pop(s)),
          ]),
        ),
      ),
    );
    if (v != null && v.trim().isNotEmpty) {
      await Backend.setBase(v);
      if (mounted) setState(() => _liveError = null);
    }
  }

  void _demoLogin() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (s) {
        Widget item(String en, String ar, IconData icon, Widget page) => ListTile(
              leading: Icon(icon, color: C.goldInk),
              title: Text(tr(s, en, ar), style: F.body(s, w: FontWeight.w600)),
              onTap: () {
                Navigator.pop(s);
                goFresh(context, page);
              },
            );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Label(tr(s, 'Demo account', 'حساب تجريبي')),
                  ),
                ),
                item('Charity', 'جمعية', Icons.volunteer_activism_outlined, const CharityApp()),
                item('Business', 'شركة', Icons.storefront_outlined, const DonorApp()),
                item('University', 'جامعة', Icons.school_outlined, const ProviderApp()),
                item('Administrator', 'مسؤول', Icons.admin_panel_settings_outlined, const AdminApp()),
                item('New account (under review)', 'حساب جديد (قيد المراجعة)', Icons.hourglass_empty_rounded,
                    const AccountStatusScreen(status: AccountState.pending)),
                item('Rejected account', 'حساب مرفوض', Icons.error_outline_rounded,
                    const AccountStatusScreen(status: AccountState.rejected)),
                item('Suspended account', 'حساب موقوف', Icons.block_rounded,
                    const AccountStatusScreen(status: AccountState.suspended)),
              ],
            ),
          ),
        );
      },
    );
  }

  // TODO(backend): AccountsApi.login is a placeholder. It always answers
  // "wrong password" for now; use "Demo account" to enter the app.
  Future<void> _login() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await AccountsApi.login(_email, _pw);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case LoginResult.success:
        goFresh(context, Backend.live ? homeFor(Backend.me!) : const CharityApp());
      case LoginResult.notApproved:
        goFresh(context, const AccountStatusScreen(status: AccountState.pending));
      case LoginResult.suspended:
        goFresh(context, const AccountStatusScreen(status: AccountState.suspended));
      case LoginResult.invalidCredentials:
        setState(() {
          _fails++;
          _liveError = null;
        });
      case LoginResult.locked:
        setState(() {
          _fails++;
          _lockedLive = true;
          _liveError = null;
        });
      case LoginResult.failed:
        setState(() => _liveError = errorText(context, AccountsApi.lastError!));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_forgot) {
      return AppPage(
        title: tr(context, 'Reset password', 'استعادة كلمة المرور'),
        children: [
          Field(need: Need.required, 
            label: tr(context, 'Email', 'البريد الإلكتروني'),
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => _email = v,
          ),
          if (_sent)
            Notice(
              tr(context, 'If this email is registered, a link is on its way. It works once, for 1 hour.',
                  'إذا كان البريد مسجلاً فسيصلك رابط. يعمل مرة واحدة ولمدة ساعة.'),
              tone: Tone.sky,
              icon: Icons.mark_email_read_outlined,
            ),
          Btn(tr(context, 'Send link', 'أرسل الرابط'), onTap: () async {
            if (!await attempt(context, () => AccountsApi.requestPasswordReset(_email))) return;
            if (mounted) setState(() => _sent = true);
          }),
          Btn(tr(context, 'I have the link', 'وصلني الرابط'),
              kind: BtnKind.outline, onTap: () => go(context, const ResetPasswordScreen())),
          Btn(tr(context, 'Back to log in', 'العودة لتسجيل الدخول'),
              kind: BtnKind.ghost, onTap: () => setState(() => _forgot = false)),
        ],
      );
    }
    return AppPage(
      title: tr(context, 'Log in', 'تسجيل الدخول'),
      children: [
        const SizedBox(height: 6),
        const Center(child: Wordmark(height: 40)),
        const SizedBox(height: 6),
        Field(need: Need.required, 
            label: tr(context, 'Email', 'البريد الإلكتروني'),
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => _email = v),
        Field(need: Need.required, label: tr(context, 'Password', 'كلمة المرور'), obscure: true, onChanged: (v) => _pw = v),
        if (_liveError != null) Notice(_liveError!, tone: Tone.alert),
        if (_fails > 0 && _liveError == null)
          Notice(
            _locked
                ? tr(context, 'Too many attempts. Try again in 15 minutes.',
                    'محاولات كثيرة. حاول بعد 15 دقيقة.')
                : tr(context, 'Wrong email or password.', 'البريد أو كلمة المرور غير صحيحة.'),
            tone: Tone.alert,
          ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => setState(() {
              _forgot = true;
              _sent = false;
            }),
            child: Text(tr(context, 'Forgot password?', 'نسيت كلمة المرور؟'),
                style: F.body(context, color: C.goldInk, w: FontWeight.w500)),
          ),
        ),
        Btn(
          tr(context, 'Log in', 'دخول'),
          onTap: _locked && !Backend.live ? null : _login,
        ),
        if (!Backend.live)
          Btn(tr(context, 'Demo account', 'حساب تجريبي'), kind: BtnKind.outline, onTap: _demoLogin)
        else ...[
          if (Backend.seedPassword.isNotEmpty)
            Btn(tr(context, 'Demo account', 'حساب تجريبي'), kind: BtnKind.outline, onTap: _seedLogin),
          Center(
            child: TextButton(
              onPressed: _server,
              child: Text('${tr(context, 'Server', 'الخادم')}: ${Backend.base}',
                  textAlign: TextAlign.center, style: F.body(context, size: 11.5, color: C.muted)),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Register
// ---------------------------------------------------------------------------

class RegisterScreen extends StatefulWidget {
  /// A rejected account corrects its details and sends them again (FR-OVAM-02).
  final bool resubmit;
  const RegisterScreen({super.key, this.resubmit = false});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  int _cat = 0; // 0 business, 1 charity, 2 school / university, 3 independent
  String _name = '', _phone = '', _email = '', _pw = '', _contact = '', _regNo = '', _address = '';
  String _participants = '5';
  bool _pinSet = false, _docSet = false;
  bool _tried = false;
  (double, double)? _pin;
  Picked? _doc;
  bool _busy = false;
  ApiError? _apiError;

  bool get _re => widget.resubmit && Backend.live;

  @override
  void initState() {
    super.initState();
    final a = Backend.me;
    if (!_re || a == null) return;
    _cat = switch (a['category']) { 'CHARITY' => 1, 'SCHOOL' || 'UNIVERSITY' => 2, 'INDEPENDENT_VOLUNTEER' => 3, _ => 0 };
    _name = '${a['name'] ?? ''}';
    _phone = '${a['phone'] ?? ''}';
    _email = '${a['email'] ?? ''}';
    _pw = 'unchanged1';
    _contact = '${a['contact_person_name'] ?? ''}';
    _regNo = '${a['registration_number'] ?? ''}';
    _address = '${a['address_text'] ?? ''}';
    _participants = '${a['participant_count'] ?? 5}';
    if (a['latitude'] != null && a['longitude'] != null) {
      _pin = ((a['latitude'] as num).toDouble(), (a['longitude'] as num).toDouble());
      _pinSet = true;
    }
    _docSet = a['has_document'] == true;
  }

  /// A field error the server sent back, shown under the field.
  String? _srv(String field) {
    final code = _apiError?.fieldCode(field);
    return code == null ? null : fieldText(context, code);
  }

  Future<void> _submit(int? pCount) async {
    setState(() {
      _busy = true;
      _apiError = null;
    });
    final common = <String, Object?>{
      'category': categoryCodes[_cat],
      'name': _name.trim(),
      'address_text': _address.trim(),
      'contact_person_name': _contact.trim(),
      'phone': normalizeDigits(_phone).replaceAll(RegExp(r'[\s-]'), ''),
      if (_cat < 3) 'registration_number': _regNo.trim(),
      if (_pin != null) 'latitude': _pin!.$1,
      if (_pin != null) 'longitude': _pin!.$2,
      if (_cat == 3) 'participant_count': pCount,
    };
    try {
      if (_re) {
        await AccountsApi.updateProfile(common);
        if (_doc != null && _cat < 3) await AccountsApi.uploadDocument(_doc);
        await AccountsApi.resubmit();
      } else {
        await AccountsApi.register({
          ...common,
          'email': _email.trim(),
          'password': _pw,
          'preferred_language': isAr(context) ? 'AR' : 'EN',
        }, document: _cat < 3 ? _doc : null);
      }
      if (mounted) goFresh(context, const AccountStatusScreen(status: AccountState.pending));
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _apiError = e;
      });
      snack(context, errorText(context, e));
    }
  }

  String? _err(bool bad, String en, String ar) => _tried && bad ? tr(context, en, ar) : null;

  @override
  Widget build(BuildContext context) {
    final digits = normalizeDigits(_phone).replaceAll(RegExp(r'[^0-9]'), '');
    final nameBad = _name.trim().length < 2 || _name.trim().length > 100;
    final phoneBad = digits.length < 8 || digits.length > 15;
    final emailBad = !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.trim());
    final pwBad = _pw.length < 8 || !RegExp(r'[A-Za-z]').hasMatch(_pw) || !RegExp(r'[0-9]').hasMatch(_pw);
    final needsDoc = _cat < 3;
    final pinRequired = _cat < 2;
    // BR-OVAM-04: contact person 2–100; registration number 3–50; participant count ≥ 1.
    final contactBad = _contact.trim().length < 2 || _contact.trim().length > 100;
    final addressBad = _address.trim().isEmpty;
    final regBad = needsDoc && (_regNo.trim().length < 3 || _regNo.trim().length > 50);
    final docBad = needsDoc && !_docSet;
    final pinBad = pinRequired && !_pinSet;
    final pCount = int.tryParse(normalizeDigits(_participants.trim()));
    final partBad = _cat == 3 && (pCount == null || pCount < 1);

    return AppPage(
      title: _re ? tr(context, 'Edit and resubmit', 'عدّل وأعد الإرسال') : tr(context, 'Register', 'تسجيل جهة'),
      children: [
        Choices(
          items: [
            tr(context, 'Business', 'شركة'),
            tr(context, 'Charity', 'جمعية'),
            tr(context, 'School / University', 'مدرسة / جامعة'),
            tr(context, 'Independent volunteer', 'متطوع مستقل'),
          ],
          selected: {_cat},
          onTap: (i) => setState(() => _cat = i),
        ),
        Field(
          label: _cat == 3 ? tr(context, 'Your name or group', 'اسمك أو اسم المجموعة') : tr(context, 'Organization name', 'اسم الجهة'),
          maxLength: 100,
          need: Need.required,
          initial: _name,
          onChanged: (v) => setState(() => _name = v),
          error: _err(nameBad, '2 to 100 characters', 'من 2 إلى 100 حرف') ?? _srv('name'),
        ),
        Field(
          label: tr(context, 'Address', 'العنوان'),
          maxLength: 200,
          need: Need.required,
          initial: _address,
          onChanged: (v) => setState(() => _address = v),
          error: _err(addressBad, 'Enter your address', 'أدخل العنوان') ?? _srv('address_text'),
        ),
        FieldTitle(tr(context, 'Map pin', 'الموقع على الخريطة'), need: pinRequired ? Need.required : Need.optional),
        Btn(
          tr(context, 'Drop map pin', 'حدد الموقع على الخريطة'),
          kind: BtnKind.outline,
          icon: Icons.place_outlined,
          onTap: () async {
            if (Backend.live) {
              final p = await pickPin(context, initial: _pin);
              if (p == null || !context.mounted) return;
              _pin = p;
            }
            setState(() => _pinSet = true);
            snack(context, tr(context, 'Pin saved', 'تم حفظ الموقع'));
          },
        ),
        if (_pinSet)
          Text(tr(context, '✓ Pin saved', '✓ تم حفظ الموقع'), style: F.body(context, size: 12, color: C.green))
        else if (_tried && pinBad)
          Text(tr(context, 'Drop your pin on the map', 'حدد موقعك على الخريطة'), style: F.body(context, size: 12, color: C.alert))
        else
          // Always one widget here, so the fields below keep their typed text.
          const SizedBox.shrink(),
        Field(
          label: tr(context, 'Contact person', 'الشخص المسؤول'),
          need: Need.required,
          maxLength: 100,
          initial: _contact,
          onChanged: (v) => setState(() => _contact = v),
          error: _err(contactBad, '2 to 100 characters', 'من 2 إلى 100 حرف') ?? _srv('contact_person_name'),
        ),
        Field(
          label: tr(context, 'Phone', 'الهاتف'),
          keyboard: TextInputType.phone,
          need: Need.required,
          initial: _phone,
          onChanged: (v) => setState(() => _phone = v),
          error: _err(phoneBad, '8 to 15 digits', 'من 8 إلى 15 رقماً') ?? _srv('phone'),
        ),
        if (!_re) ...[
          Field(
            label: tr(context, 'Email', 'البريد الإلكتروني'),
            keyboard: TextInputType.emailAddress,
            need: Need.required,
            onChanged: (v) => setState(() => _email = v),
            error: _err(emailBad, 'Enter a valid email', 'أدخل بريداً صحيحاً') ??
                (_apiError?.code == 'EMAIL_TAKEN' ? errorText(context, _apiError!) : _srv('email')),
          ),
          Field(
            label: tr(context, 'Password', 'كلمة المرور'),
            obscure: true,
            need: Need.required,
            onChanged: (v) => setState(() => _pw = v),
            help: tr(context, '8+ characters, a letter and a digit', '8 أحرف على الأقل، حرف ورقم'),
            error: _err(pwBad, 'Too weak', 'ضعيفة') ?? _srv('password'),
          ),
        ],
        if (needsDoc) ...[
          Field(
            label: tr(context, 'Registration number', 'رقم التسجيل'),
            need: Need.required,
            maxLength: 50,
            initial: _regNo,
            onChanged: (v) => setState(() => _regNo = v),
            error: _err(regBad, '3 to 50 characters', 'من 3 إلى 50 حرفاً') ?? _srv('registration_number'),
          ),
          Btn(tr(context, 'Upload document', 'ارفع الوثيقة'),
              kind: BtnKind.outline,
              icon: Icons.upload_file_outlined,
              onTap: () async {
                if (Backend.live) {
                  // The file is sent with the form (registration) or on "resubmit".
                  final f = await pickFile(pdf: true);
                  if (f == null || !context.mounted) return;
                  if (f.bytes.length > 5 * 1024 * 1024) {
                    snack(context, errorText(context, ApiError(413, 'FILE_TOO_LARGE')));
                    return;
                  }
                  _doc = f;
                } else {
                  await AccountsApi.uploadDocument();
                  if (!context.mounted) return;
                }
                setState(() => _docSet = true);
                snack(context, 'PDF · JPG · PNG ≤ 5 MB');
              }),
          if (_docSet)
            Text(tr(context, '✓ Document added', '✓ أُضيفت الوثيقة'), style: F.body(context, size: 12, color: C.green))
          else if (_tried && docBad)
            Text(tr(context, 'Upload the registration document', 'ارفع وثيقة التسجيل'), style: F.body(context, size: 12, color: C.alert))
          else
            const SizedBox.shrink(),
        ],
        if (_cat == 3)
          Field(
            need: Need.required,
            label: tr(context, 'Participants', 'عدد المشاركين'),
            initial: _participants,
            keyboard: TextInputType.number,
            onChanged: (v) => setState(() => _participants = v),
            help: tr(context, 'To apply, a group needs at least 5.', 'للتقدم تحتاج المجموعة 5 على الأقل.'),
            error: _err(partBad, 'At least 1', '1 على الأقل') ?? _srv('participant_count'),
          ),
        Btn(
          _re ? tr(context, 'Send again', 'أعد الإرسال') : tr(context, 'Create account', 'إنشاء الحساب'),
          onTap: () {
            if (_busy) return;
            if (nameBad || phoneBad || emailBad || pwBad || contactBad || addressBad || regBad || docBad || pinBad || partBad) {
              setState(() => _tried = true);
              return;
            }
            if (Backend.live) {
              _submit(pCount);
              return;
            }
            AccountsApi.register({
              'category': _cat, 'name': _name, 'phone': _phone, 'email': _email, 'password': _pw,
            });
            goFresh(context, const AccountStatusScreen(status: AccountState.pending));
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// New password with the emailed link (FR-OVAM-04)
// ---------------------------------------------------------------------------

/// The reset email carries a link with a single-use code. The user pastes the
/// link (or the code) here and chooses a new password.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _link = TextEditingController(), _pw = TextEditingController(), _again = TextEditingController();
  bool _tried = false, _busy = false, _done = false;

  @override
  void dispose() {
    _link.dispose();
    _pw.dispose();
    _again.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pw = _pw.text;
    final linkBad = AccountsApi.resetToken(_link.text).isEmpty;
    final pwBad = pw.length < 8 || !RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(pw) || !RegExp(r'[0-9\u0660-\u0669]').hasMatch(pw);
    final againBad = _again.text != pw;
    if (_done) {
      return AppPage(
        title: tr(context, 'Password changed', 'تم تغيير كلمة المرور'),
        back: false,
        children: [
          Notice(tr(context, 'You can log in with your new password now.', 'يمكنك الآن تسجيل الدخول بكلمة المرور الجديدة.'),
              tone: Tone.sky, icon: Icons.check_circle_outline_rounded),
          Btn(tr(context, 'Back to log in', 'العودة لتسجيل الدخول'), onTap: () => Navigator.of(context).maybePop()),
        ],
      );
    }
    return AppPage(
      title: tr(context, 'New password', 'كلمة مرور جديدة'),
      children: [
        Field(
          need: Need.required,
          label: tr(context, 'Link from the email', 'الرابط من البريد'),
          help: tr(context, 'Copy the whole link from the email and paste it here.', 'انسخ الرابط كاملاً من البريد والصقه هنا.'),
          controller: _link,
          onChanged: (_) => setState(() {}),
          error: _tried && linkBad ? tr(context, 'Paste the link', 'الصق الرابط') : null,
        ),
        Field(
          need: Need.required,
          label: tr(context, 'New password', 'كلمة المرور الجديدة'),
          help: tr(context, '8+ characters, a letter and a digit', '8 أحرف على الأقل، حرف ورقم'),
          controller: _pw,
          obscure: true,
          onChanged: (_) => setState(() {}),
          error: _tried && pwBad ? tr(context, 'Too weak', 'ضعيفة جداً') : null,
        ),
        Field(
          need: Need.required,
          label: tr(context, 'New password again', 'كلمة المرور الجديدة مرة أخرى'),
          controller: _again,
          obscure: true,
          onChanged: (_) => setState(() {}),
          error: _tried && againBad ? tr(context, 'The passwords do not match', 'كلمتا المرور غير متطابقتين') : null,
        ),
        Btn(tr(context, 'Save new password', 'احفظ كلمة المرور'), onTap: () async {
          if (_busy) return;
          if (linkBad || pwBad || againBad) {
            setState(() => _tried = true);
            return;
          }
          setState(() => _busy = true);
          final ok = await attempt(context, () => AccountsApi.confirmPasswordReset(_link.text, pw));
          if (mounted) {
            setState(() {
              _busy = false;
              _done = ok;
            });
          }
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Account status (pending / rejected / suspended)
// ---------------------------------------------------------------------------

enum AccountState { pending, rejected, suspended }

class AccountStatusScreen extends StatelessWidget {
  final AccountState status;
  /// The administrator's reason (rejected), from the server.
  final String? reason;
  const AccountStatusScreen({super.key, required this.status, this.reason});

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final String title;
    late final String body;
    switch (status) {
      case AccountState.pending:
        icon = Icons.hourglass_empty_rounded;
        title = tr(context, 'Under review', 'قيد المراجعة');
        body = tr(context, 'We’ll let you know once an administrator approves your account.',
            'سنخبرك عند موافقة المسؤول على حسابك.');
        break;
      case AccountState.rejected:
        icon = Icons.error_outline_rounded;
        title = tr(context, 'Not approved', 'لم تتم الموافقة');
        body = Backend.live
            ? tr(context, 'Reason: ${reason ?? '–'}\nFix it and send again.', 'السبب: ${reason ?? '–'}\nصحّحها وأعد الإرسال.')
            : tr(context, 'Reason: the registration document is unreadable. Fix it and send again.',
                'السبب: وثيقة التسجيل غير واضحة. صحّحها وأعد الإرسال.');
        break;
      case AccountState.suspended:
        icon = Icons.block_rounded;
        title = tr(context, 'Account suspended', 'الحساب موقوف');
        body = tr(context, 'You’ve been logged out.', 'تم تسجيل خروجك.');
        break;
    }
    return Scaffold(
      backgroundColor: C.paper,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: Wordmark()),
              const Spacer(),
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
                  child: Icon(icon, size: 34, color: C.goldInk),
                ),
              ),
              const SizedBox(height: 22),
              Text(title, textAlign: TextAlign.center, style: F.display(context, size: 32)),
              const SizedBox(height: 10),
              Text(body, textAlign: TextAlign.center, style: F.body(context, color: C.muted)),
              const Spacer(),
              if (status == AccountState.rejected) ...[
                Btn(tr(context, 'Edit and resubmit', 'عدّل وأعد الإرسال'),
                    onTap: () => Backend.live
                        ? go(context, const RegisterScreen(resubmit: true))
                        : goFresh(context, const RegisterScreen())),
                const SizedBox(height: 10),
              ],
              if (Backend.live && status == AccountState.pending) ...[
                Btn(tr(context, 'Check again', 'تحقق مرة أخرى'), onTap: () async {
                  if (!await attempt(context, Backend.refreshMe)) return;
                  if (context.mounted && Backend.me != null && Backend.me!['status'] != 'PENDING') {
                    goFresh(context, homeFor(Backend.me!));
                  }
                }),
                const SizedBox(height: 10),
              ],
              Btn(tr(context, 'Log out', 'تسجيل الخروج'),
                  kind: BtnKind.outline, onTap: () async {
                    await AccountsApi.logout();
                    if (context.mounted) goFresh(context, const WelcomeScreen());
                  }),
            ],
          ),
        ),
      ),
    );
  }
}
