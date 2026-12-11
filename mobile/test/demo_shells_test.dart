// Demo mode (the default build): every role's tabs open in English and Arabic
// on the sample data, without layout or runtime errors.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/backend.dart';
import 'package:ne3meh/shells.dart';

import 'support.dart';

void main() {
  setUpAll(loadAppFonts);

  final shells = <String, (Widget, List<(String, String)>)>{
    'charity': (const CharityApp(), [('Home', 'الرئيسية'), ('Requests', 'الطلبات'), ('Volunteers', 'التطوع'), ('Profile', 'الملف')]),
    'business': (const DonorApp(), [('Home', 'الرئيسية'), ('Offers', 'العروض'), ('Profile', 'الملف')]),
    'volunteer provider': (const ProviderApp(), [('Volunteer', 'التطوع'), ('Alerts', 'الإشعارات'), ('Profile', 'الملف')]),
    'administrator': (const AdminApp(), [('Overview', 'نظرة عامة'), ('Accounts', 'الحسابات'), ('Reports', 'البلاغات'), ('Settings', 'الإعدادات')]),
  };

  test('the default build is the demo (no server)', () {
    expect(Backend.live, isFalse);
  });

  for (final lang in ['en', 'ar']) {
    for (final e in shells.entries) {
      testWidgets('${e.key} tabs open on sample data ($lang)', (t) async {
        usePhone(t);
        await pumpPage(t, e.value.$1, lang: lang);
        expect(Directionality.of(t.element(find.byType(NavigationBar))),
            lang == 'ar' ? TextDirection.rtl : TextDirection.ltr);
        for (final tab in e.value.$2) {
          final label = lang == 'ar' ? tab.$2 : tab.$1;
          final dest = find.widgetWithText(NavigationDestination, label);
          expect(dest, findsOneWidget, reason: 'tab "$label"');
          await t.tap(dest);
          await settle(t);
          expect(t.takeException(), isNull, reason: 'tab "$label"');
        }
      });
    }
  }

  // NFR-USAB-04: the narrowest supported phone (360 dp).
  for (final e in shells.entries) {
    testWidgets('${e.key} tabs fit a 360 dp wide phone', (t) async {
      usePhone(t, width: 360, height: 760);
      await pumpPage(t, e.value.$1);
      for (final tab in e.value.$2) {
        await t.tap(find.widgetWithText(NavigationDestination, tab.$1));
        await settle(t);
        expect(t.takeException(), isNull, reason: 'tab "${tab.$1}"');
      }
    });
  }
}
