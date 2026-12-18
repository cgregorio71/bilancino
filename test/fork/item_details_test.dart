// Fork Bilancino: dettagli di alimenti e attività registrati
// (fork_item_details.dart) nelle finestre «Modifica».

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/entity/physical_activity_entity.dart';
import 'package:opennutritracker/core/domain/entity/user_activity_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/edit_activity_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/edit_dialog.dart';
import 'package:opennutritracker/core/presentation/widgets/fork_item_details.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

import '../helpers/test_l10n.dart';

IntakeEntity yogurt({double grams = 150}) => IntakeEntity(
  id: 'y',
  unit: 'g',
  amount: grams,
  type: IntakeTypeEntity.breakfast,
  dateTime: DateTime(2026, 12, 18),
  meal: MealEntity(
    code: 'y',
    name: 'Yogurt greco',
    brands: 'Fattoria',
    url: null,
    mealQuantity: '100',
    mealUnit: 'g',
    servingQuantity: null,
    servingUnit: 'g',
    servingSize: '100 g',
    nutriments: const MealNutrimentsEntity(
      energyKcal100: 100,
      carbohydrates100: 4,
      fat100: 5,
      proteins100: 9,
      sugars100: 3,
      saturatedFat100: null,
      fiber100: null,
      calcium100: 110,
      vitaminB12100: 0.4,
    ),
    source: MealSourceEntity.custom,
  ),
);

const cycling = PhysicalActivityEntity(
  '01015',
  'bicycling',
  'general',
  7.5,
  <String>[],
  PhysicalActivityTypeEntity.bicycling,
);

UserActivityEntity ride({
  double minutes = 30,
  double kcal = 300,
  String? externalId,
  double? reported,
}) => UserActivityEntity(
  'a',
  minutes,
  kcal,
  DateTime(2026, 12, 18),
  cycling,
  externalId: externalId,
  userKcal: externalId == null ? null : kcal,
  sourceReportedKcal: reported,
);

Future<void> pumpDialog(WidgetTester tester, Widget dialog) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<EnergyUnitProvider>(
      create: (_) => EnergyUnitProvider(),
      child: MaterialApp(
        localizationsDelegates: const [S.delegate],
        supportedLocales: S.supportedLocales,
        home: Scaffold(body: dialog),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  test('i nutrienti seguono la quantità; un dato assente resta assente', () {
    expect(nutrientForAmount(4, 150), closeTo(6, 1e-9));
    expect(nutrientForAmount(null, 150), isNull);
  });

  test('le kcal di un\'attività seguono la durata scritta', () {
    expect(activityKcalFor(ride(), 45), closeTo(450, 1e-9));
    // Campo vuoto o non valido: i valori registrati.
    expect(activityKcalFor(ride(), null), 300);
    expect(activityKcalFor(ride(), 0), 300);
    // Attività personalizzata: il campo è già in kcal.
    final custom = UserActivityEntity(
      'c',
      0,
      200,
      DateTime(2026, 12, 18),
      PhysicalActivityEntity.custom,
      userKcal: 200,
    );
    expect(activityKcalFor(custom, 250), 250);
  });

  testWidgets('Modifica alimento mostra i dettagli e li aggiorna', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      EditDialog(intakeEntity: yogurt(), usesImperialUnits: false),
    );

    expect(find.text('Yogurt greco'), findsOneWidget);
    expect(find.text('Fattoria'), findsOneWidget);
    // 150 g: 150 kcal, 6 g carboidrati (di cui 4,5 di zuccheri), 13,5 g
    // proteine, 7,5 g grassi.
    expect(find.text('150 kcal'), findsOneWidget);
    expect(find.text('6 g'), findsOneWidget);
    expect(
      find.text('   ${l10nEn.forkItemDetailsOfWhich(l10nEn.sugarLabel)}'),
      findsOneWidget,
    );
    expect(find.text('4.5 g'), findsOneWidget);
    expect(find.text('14 g'), findsOneWidget);
    expect(find.text('7.5 g'), findsOneWidget);
    // Senza dato sui grassi saturi e sulle fibre: nessuna riga inventata.
    expect(find.textContaining(l10nEn.saturatedFatLabel), findsNothing);
    // Micronutrienti: solo i due che l'alimento ha.
    expect(find.text(l10nEn.forkItemDetailsMicronutrients(2)), findsOneWidget);
    expect(
      find.text(l10nEn.forkItemDetailsSource(l10nEn.forkItemDetailsCustomFood)),
      findsOneWidget,
    );

    await tester.tap(find.text(l10nEn.forkItemDetailsMicronutrients(2)));
    await tester.pumpAndSettle();
    expect(find.text('165 mg'), findsOneWidget); // calcio
    expect(find.text('0.6 µg'), findsOneWidget); // B12

    // Nuova quantità: i valori cambiano subito, prima di OK.
    await tester.enterText(find.byType(TextFormField), '200');
    await tester.pump();
    expect(find.text('200 kcal'), findsOneWidget);
    expect(find.text('8 g'), findsOneWidget); // carboidrati
    expect(find.text('6 g'), findsOneWidget); // zuccheri
  });

  testWidgets('Modifica attività mostra durata, kcal e MET', (tester) async {
    await pumpDialog(tester, EditActivityDialog(activityEntity: ride()));

    expect(tester.takeException(), isNull);
    expect(find.text(l10nEn.paBicyclingGeneral), findsOneWidget);
    expect(find.text(l10nEn.forkItemDetailsDuration), findsOneWidget);
    expect(find.text('300 kcal'), findsOneWidget);
    expect(find.text(l10nEn.forkItemDetailsMet), findsOneWidget);
    expect(find.text('7.5'), findsOneWidget);
    expect(find.text(l10nEn.forkItemDetailsImported), findsNothing);

    await tester.enterText(find.byType(TextFormField), '45');
    await tester.pump();
    expect(find.text('450 kcal'), findsOneWidget);
  });

  testWidgets('un allenamento importato mostra il dato del dispositivo', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      EditActivityDialog(
        activityEntity: ride(externalId: 'hc-1', kcal: 216, reported: 300),
      ),
    );

    expect(find.text('216 kcal'), findsOneWidget);
    expect(find.text(l10nEn.forkItemDetailsDeviceReported), findsOneWidget);
    expect(find.text('300 kcal'), findsOneWidget);
    expect(find.text(l10nEn.forkItemDetailsImported), findsOneWidget);
    // Il MET non c'entra con le kcal di un allenamento importato.
    expect(find.text(l10nEn.forkItemDetailsMet), findsNothing);
  });
}
