// Fork Bilancino: la pagina «Supporta» con il link esterno per le donazioni
// (PayPal) al posto delle donazioni in-app di upstream.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/features/settings/presentation/bloc/tip_jar_cubit.dart';
import 'package:opennutritracker/features/settings/presentation/support/support_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';

import '../helpers/fake_tip_store.dart';

void main() {
  late FakeTipStore store;
  late TipJarCubit jar;
  late List<String> opened;

  setUp(() {
    store = FakeTipStore();
    jar = TipJarCubit(store, FakeTipConfig());
    opened = [];
  });

  tearDown(() async {
    await jar.close();
    await store.dispose();
  });

  Future<void> pumpPage(WidgetTester tester, {String? donationUrl}) async {
    await jar.start();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: S.supportedLocales,
        home: SupportScreen(
          tipJar: jar,
          donationUrl: donationUrl,
          openUrl: (url) async {
            opened.add(url);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder byId(String id) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.identifier == id,
  );

  testWidgets('con il link vuoto la sezione donazioni non compare', (
    tester,
  ) async {
    await pumpPage(tester, donationUrl: '');
    final l10n = S.of(tester.element(find.byType(SupportScreen)));

    expect(byId('support-way-donate'), findsNothing);
    expect(find.text(l10n.supportGroupMoney), findsNothing);
    expect(find.text(l10n.supportTipTitle), findsNothing);
  });

  testWidgets('con il link la riga «Fai una donazione» apre il link', (
    tester,
  ) async {
    const url = 'https://paypal.me/esempio';
    await pumpPage(tester, donationUrl: url);
    final l10n = S.of(tester.element(find.byType(SupportScreen)));

    expect(find.text(l10n.supportTipTitle), findsNothing);
    await tester.scrollUntilVisible(byId('support-way-donate'), 200);
    // È l'ultima riga della pagina: va portata tutta nello schermo.
    await tester.ensureVisible(byId('support-way-donate'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.forkDonateTitle), findsOneWidget);

    await tester.tap(byId('support-way-donate'));
    await tester.pumpAndSettle();
    expect(opened, [url]);
  });
}
