import 'l10n/digits.dart';

/// Field rules of BR-OVAM-04 (module 2.1 §5). Each returns a field code or null.
/// The backend repeats every check; these give instant feedback (G10).
class Validators {
  const Validators._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phone = RegExp(r'^\+?[0-9]{8,15}$');
  static final _letter = RegExp(r'[^\W\d_]', unicode: true);
  static final _digit = RegExp(r'\d');

  static String? _length(String? v, int min, int max, {bool required = true}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return required ? 'FIELD_REQUIRED' : null;
    return (t.length < min || t.length > max) ? 'LENGTH_INVALID' : null;
  }

  static String? name(String? v) => _length(v, 2, 100);
  static String? registrationNumber(String? v) => _length(v, 3, 50);
  static String? address(String? v) => _length(v, 1, 200);
  static String? contactPerson(String? v) => _length(v, 2, 100);
  static String? description(String? v) => _length(v, 0, 500, required: false);
  static String? optionalName(String? v) => _length(v, 2, 100, required: false);
  static String? optionalRegistrationNumber(String? v) => _length(v, 3, 50, required: false);

  static String? email(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'FIELD_REQUIRED';
    return _email.hasMatch(t) ? null : 'EMAIL_INVALID';
  }

  /// Phone: optional "+" then 8–15 digits; Eastern Arabic digits accepted (BR-BIA-01).
  static String? phone(String? v) {
    final t = normalizeDigits((v ?? '').trim()).replaceAll(' ', '');
    if (t.isEmpty) return 'FIELD_REQUIRED';
    return _phone.hasMatch(t) ? null : 'PHONE_INVALID';
  }

  static String? password(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'FIELD_REQUIRED';
    return (t.length >= 8 && _letter.hasMatch(t) && _digit.hasMatch(t)) ? null : 'PASSWORD_WEAK';
  }

  static String? confirmPassword(String? v, String password) {
    if ((v ?? '').isEmpty) return 'FIELD_REQUIRED';
    return v == password ? null : 'PASSWORD_MISMATCH';
  }

  static String? participants(String? v) {
    final t = normalizeDigits((v ?? '').trim());
    if (t.isEmpty) return 'FIELD_REQUIRED';
    final n = int.tryParse(t);
    return (n == null || n < 1) ? 'PARTICIPANTS_INVALID' : null;
  }

  static String? location(double? lat, double? lng, {required bool required}) {
    if (lat == null || lng == null) return required ? 'LOCATION_REQUIRED' : null;
    return (lat < -90 || lat > 90 || lng < -180 || lng > 180) ? 'LOCATION_INVALID' : null;
  }

  static String? reason(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'REASON_REQUIRED';
    return t.length > 500 ? 'LENGTH_INVALID' : null;
  }

  static String? optionalReason(String? v) => (v ?? '').trim().length > 500 ? 'LENGTH_INVALID' : null;

  static String normalizePhone(String v) => normalizeDigits(v.trim()).replaceAll(' ', '');
}

/// File checks before upload (BR-OVAM-09): type from the first bytes, ≤ 5 MB.
class FileRules {
  const FileRules._();

  static const maxBytes = 5 * 1024 * 1024;

  static String? sniff(List<int> head) {
    bool starts(List<int> sig) => head.length >= sig.length && List.generate(sig.length, (i) => head[i] == sig[i]).every((x) => x);
    if (starts([0x25, 0x50, 0x44, 0x46, 0x2D])) return 'application/pdf';
    if (starts([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'image/png';
    if (starts([0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    return null;
  }

  /// Returns FILE_TOO_LARGE / FILE_TYPE_NOT_ALLOWED or null.
  static String? check(List<int> bytes, {required bool allowPdf}) {
    if (bytes.length > maxBytes) return 'FILE_TOO_LARGE';
    final type = sniff(bytes.length > 8 ? bytes.sublist(0, 8) : bytes);
    if (type == null || (type == 'application/pdf' && !allowPdf)) return 'FILE_TYPE_NOT_ALLOWED';
    return null;
  }
}
