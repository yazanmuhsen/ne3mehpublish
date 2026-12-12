import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Which sample charity the demo shows (sample-data build only).
/// "Charity" opens Tkiyet Um Ali; "Waqf Thareed" opens the same charity
/// screens with Waqf Thareed's name, description and sample data.
class Demo {
  static bool thareed = false;

  static String get charity => thareed ? 'Waqf Thareed' : 'Tkiyet Um Ali';
  static String get charityAr => thareed ? 'وقف ثريد' : 'Tkiyet Um Ali';
  static String charityIn(BuildContext c) => tr(c, charity, charityAr);

  /// Public facts only (press coverage: Jordan News, Al Jazeera, 2024–2025).
  static String about(BuildContext c) => tr(
      c,
      'A Jordanian charitable waqf fighting hunger. Hot, balanced meals every day from our kitchen beside the Grand Husseini Mosque in downtown Amman.',
      'وقف خيري أردني لمكافحة الجوع. وجبات ساخنة ومتوازنة يومياً من مطبخنا بجانب المسجد الحسيني الكبير في وسط البلد، عمّان.');

  static String address(BuildContext c) => thareed
      ? tr(c, 'Waqf Thareed kitchen, by the Grand Husseini Mosque, Downtown Amman',
          'مطبخ وقف ثريد، بجانب المسجد الحسيني الكبير، وسط البلد، عمّان')
      : tr(c, 'Tkiyet Um Ali, Al-Hashmi St', 'Tkiyet Um Ali، شارع الهاشمي');
}
