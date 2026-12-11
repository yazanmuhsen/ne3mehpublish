// BR-OVAM-04: password ≥ 8 with a letter and a digit. The app must apply the same rule as the
// server, in every alphabet (audit BUG-010: the registration form only knew A–Z and 0–9).
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/modules/accounts/accounts_api.dart';

void main() {
  test('BR-OVAM-04: a password needs 8 characters, a letter and a digit', () {
    expect(passwordMeetsRule('abcdefg1'), isTrue);
    expect(passwordMeetsRule('abcdef1'), isFalse, reason: '7 characters');
    expect(passwordMeetsRule('abcdefgh'), isFalse, reason: 'no digit');
    expect(passwordMeetsRule('12345678'), isFalse, reason: 'no letter');
    expect(passwordMeetsRule('________1'), isFalse, reason: 'an underscore is not a letter');
  });

  test('BR-OVAM-04: Arabic letters and Arabic digits count, as on the server', () {
    expect(passwordMeetsRule('كلمةسرية1'), isTrue);
    expect(passwordMeetsRule('password٣'), isTrue);
    expect(passwordMeetsRule('كلمةسرية٣'), isTrue);
    expect(passwordMeetsRule('كلمةسريةجدا'), isFalse);
  });
}
