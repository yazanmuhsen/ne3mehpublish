import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shells.dart';
import 'accounts_api.dart';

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

  bool get _locked => _fails >= 5;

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
    final r = await AccountsApi.login(_email, _pw);
    if (!mounted) return;
    switch (r) {
      case LoginResult.success:
        goFresh(context, const CharityApp());
      case LoginResult.notApproved:
        goFresh(context, const AccountStatusScreen(status: AccountState.pending));
      case LoginResult.suspended:
        goFresh(context, const AccountStatusScreen(status: AccountState.suspended));
      case LoginResult.invalidCredentials:
      case LoginResult.locked:
        setState(() => _fails++);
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
            await AccountsApi.requestPasswordReset(_email); // TODO(backend)
            if (mounted) setState(() => _sent = true);
          }),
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
        if (_fails > 0)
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
          onTap: _locked ? null : _login,
        ),
        Btn(tr(context, 'Demo account', 'حساب تجريبي'), kind: BtnKind.outline, onTap: _demoLogin),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Register
// ---------------------------------------------------------------------------

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  int _cat = 0; // 0 business, 1 charity, 2 school / university, 3 independent
  String _name = '', _phone = '', _email = '', _pw = '', _contact = '', _regNo = '', _address = '';
  String _participants = '5';
  bool _pinSet = false, _docSet = false;
  bool _tried = false;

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
      title: tr(context, 'Register', 'تسجيل جهة'),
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
          onChanged: (v) => setState(() => _name = v),
          error: _err(nameBad, '2 to 100 characters', 'من 2 إلى 100 حرف'),
        ),
        Field(
          label: tr(context, 'Address', 'العنوان'),
          maxLength: 200,
          need: Need.required,
          onChanged: (v) => setState(() => _address = v),
          error: _err(addressBad, 'Enter your address', 'أدخل العنوان'),
        ),
        FieldTitle(tr(context, 'Map pin', 'الموقع على الخريطة'), need: pinRequired ? Need.required : Need.optional),
        Btn(
          tr(context, 'Drop map pin', 'حدد الموقع على الخريطة'),
          kind: BtnKind.outline,
          icon: Icons.place_outlined,
          onTap: () {
            setState(() => _pinSet = true);
            snack(context, tr(context, 'Pin saved', 'تم حفظ الموقع'));
          }, // TODO(backend): map pin picker
        ),
        if (_pinSet)
          Text(tr(context, '✓ Pin saved', '✓ تم حفظ الموقع'), style: F.body(context, size: 12, color: C.green))
        else if (_tried && pinBad)
          Text(tr(context, 'Drop your pin on the map', 'حدد موقعك على الخريطة'), style: F.body(context, size: 12, color: C.alert)),
        Field(
          label: tr(context, 'Contact person', 'الشخص المسؤول'),
          need: Need.required,
          maxLength: 100,
          onChanged: (v) => setState(() => _contact = v),
          error: _err(contactBad, '2 to 100 characters', 'من 2 إلى 100 حرف'),
        ),
        Field(
          label: tr(context, 'Phone', 'الهاتف'),
          keyboard: TextInputType.phone,
          need: Need.required,
          onChanged: (v) => setState(() => _phone = v),
          error: _err(phoneBad, '8 to 15 digits', 'من 8 إلى 15 رقماً'),
        ),
        Field(
          label: tr(context, 'Email', 'البريد الإلكتروني'),
          keyboard: TextInputType.emailAddress,
          need: Need.required,
          onChanged: (v) => setState(() => _email = v),
          error: _err(emailBad, 'Enter a valid email', 'أدخل بريداً صحيحاً'),
        ),
        Field(
          label: tr(context, 'Password', 'كلمة المرور'),
          obscure: true,
          need: Need.required,
          onChanged: (v) => setState(() => _pw = v),
          help: tr(context, '8+ characters, a letter and a digit', '8 أحرف على الأقل، حرف ورقم'),
          error: _err(pwBad, 'Too weak', 'ضعيفة'),
        ),
        if (needsDoc) ...[
          Field(
            label: tr(context, 'Registration number', 'رقم التسجيل'),
            need: Need.required,
            maxLength: 50,
            onChanged: (v) => setState(() => _regNo = v),
            error: _err(regBad, '3 to 50 characters', 'من 3 إلى 50 حرفاً'),
          ),
          Btn(tr(context, 'Upload document', 'ارفع الوثيقة'),
              kind: BtnKind.outline,
              icon: Icons.upload_file_outlined,
              onTap: () async {
                await AccountsApi.uploadDocument(); // TODO(backend): file picker + upload
                if (!context.mounted) return;
                setState(() => _docSet = true);
                snack(context, 'PDF · JPG · PNG ≤ 5 MB');
              }),
          if (_docSet)
            Text(tr(context, '✓ Document added', '✓ أُضيفت الوثيقة'), style: F.body(context, size: 12, color: C.green))
          else if (_tried && docBad)
            Text(tr(context, 'Upload the registration document', 'ارفع وثيقة التسجيل'), style: F.body(context, size: 12, color: C.alert)),
        ],
        if (_cat == 3)
          Field(
            need: Need.required,
            label: tr(context, 'Participants', 'عدد المشاركين'),
            initial: _participants,
            keyboard: TextInputType.number,
            onChanged: (v) => setState(() => _participants = v),
            help: tr(context, 'To apply, a group needs at least 5.', 'للتقدم تحتاج المجموعة 5 على الأقل.'),
            error: _err(partBad, 'At least 1', '1 على الأقل'),
          ),
        Btn(
          tr(context, 'Create account', 'إنشاء الحساب'),
          onTap: () {
            if (nameBad || phoneBad || emailBad || pwBad || contactBad || addressBad || regBad || docBad || pinBad || partBad) {
              setState(() => _tried = true);
              return;
            }
            AccountsApi.register({ // TODO(backend)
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
// Account status (pending / rejected / suspended)
// ---------------------------------------------------------------------------

enum AccountState { pending, rejected, suspended }

class AccountStatusScreen extends StatelessWidget {
  final AccountState status;
  const AccountStatusScreen({super.key, required this.status});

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
        body = tr(context, 'Reason: the registration document is unreadable. Fix it and send again.',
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
                    onTap: () => goFresh(context, const RegisterScreen())), // then AccountsApi.resubmit()
                const SizedBox(height: 10),
              ],
              Btn(tr(context, 'Log out', 'تسجيل الخروج'),
                  kind: BtnKind.outline, onTap: () {
                    AccountsApi.logout(); // TODO(backend)
                    goFresh(context, const WelcomeScreen());
                  }),
            ],
          ),
        ),
      ),
    );
  }
}
