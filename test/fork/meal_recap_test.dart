// Fork Bilancino: riepilogo del pasto (meal_recap_sheet.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/home/presentation/widgets/dashboard_widget.dart';
import 'package:opennutritracker/features/home/presentation/widgets/meal_recap_sheet.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

import '../helpers/test_l10n.dart';

IntakeEntity intake(
  String name, {
  required double grams,
  required double kcal100,
  required double carbs100,
  required double fat100,
  required double protein100,
}) => IntakeEntity(
  id: name,
  unit: 'g',
  amount: grams,
  type: IntakeTypeEntity.lunch,
  dateTime: DateTime(2026, 12, 14),
  meal: MealEntity(
    code: name,
    name: name,
    url: null,
    mealQuantity: '100',
    mealUnit: 'g',
    servingQuantity: null,
    servingUnit: 'g',
    servingSize: '100 g',
    nutriments: MealNutrimentsEntity(
      energyKcal100: kcal100,
      carbohydrates100: carbs100,
      fat100: fat100,
      proteins100: protein100,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    ),
    source: MealSourceEntity.custom,
  ),
);

void main() {
  // Pasta 100 g + parmigiano 20 g.
  final lunch = [
    intake(
      'Pasta',
      grams: 100,
      kcal100: 350,
      carbs100: 70,
      fat100: 2,
      protein100: 12,
    ),
    intake(
      'Parmigiano',
      grams: 20,
      kcal100: 400,
      carbs100: 0,
      fat100: 30,
      protein100: 33,
    ),
  ];

  group('MealRecap', () {
    test('somma kcal e macro di tutti i cibi del pasto', () {
      final r = MealRecap.of(lunch);
      expect(r.kcal, closeTo(350 + 80, 0.001));
      expect(r.carbs, closeTo(70, 0.001));
      expect(r.fat, closeTo(2 + 6, 0.001));
      expect(r.protein, closeTo(12 + 6.6, 0.001));
    });

    test('la ripartizione delle calorie viene dai grammi e fa 100', () {
      // 20 g carb, 5 g prot, 10 g grassi → 80 + 20 + 90 = 190 kcal.
      const r = MealRecap(kcal: 190, carbs: 20, protein: 5, fat: 10);
      final split = r.energySplit!;
      expect(split.carbs, 42);
      expect(split.protein, 11);
      expect(split.fat, 47);
      expect(split.carbs + split.protein + split.fat, 100);
    });

    test('due quote a metà punto non superano 100 (mai grassi a -1%)', () {
      // 50,5% e 49,5%: arrotondate entrambe in su farebbero 101.
      const r = MealRecap(kcal: 800, carbs: 101, protein: 99, fat: 0);
      final split = r.energySplit!;
      expect(split.fat, 0);
      expect(split.carbs + split.protein + split.fat, 100);
    });

    test('senza macro non c\'è ripartizione', () {
      const r = MealRecap(kcal: 0, carbs: 0, protein: 0, fat: 0);
      expect(r.energySplit, isNull);
    });

    test('quota dell\'obiettivo solo se l\'obiettivo c\'è', () {
      expect(MealRecap.shareOfGoal(70, 250), 28);
      expect(MealRecap.shareOfGoal(70, null), isNull);
      expect(MealRecap.shareOfGoal(70, 0), isNull);
    });
  });

  testWidgets('il pannello mostra totali, quota del giorno e cibi', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<EnergyUnitProvider>(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          home: Scaffold(
            body: MealRecapView(
              title: 'Lunch',
              intakes: lunch,
              usesImperialUnits: false,
              carbsGoal: 250,
              proteinGoal: null,
              fatGoal: 70,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10nEn.forkMealRecapTitle('Lunch')), findsOneWidget);
    // 70 g carb = 280 kcal su 426,4 calcolate dai grammi → 66%.
    expect(
      find.text(l10nEn.forkMealRecapGramsWithShare('70', '66')),
      findsOneWidget,
    );
    // Carboidrati 70 su 250 g = 28%; proteine senza obiettivo: nessuna quota.
    expect(
      find.text(l10nEn.forkMealRecapShareOfMealGoal('28', '250')),
      findsOneWidget,
    );
    // Grassi 8 g su 70 = 11%. Le quote sono solo due: le proteine non
    // hanno obiettivo.
    expect(
      find.text(l10nEn.forkMealRecapShareOfMealGoal('11', '70')),
      findsOneWidget,
    );
    expect(find.textContaining("of this meal's goal"), findsNWidgets(2));
    expect(find.text(l10nEn.forkMealRecapEnergySplitTitle), findsOneWidget);
    // La barra della ripartizione si vede davvero (prima era alta 0).
    final carbsSegment = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == AppPalette.light.carbsColor,
    );
    expect(tester.getSize(carbsSegment).height, 12);
    expect(find.text('Pasta'), findsOneWidget);
    expect(find.text('Parmigiano'), findsOneWidget);
    expect(
      find.text(l10nEn.forkMealMacrosLine('0', '6.6', '6')),
      findsOneWidget,
    );
  });

  testWidgets('i riquadri in alto della Home mostrano la quota del giorno', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<EnergyUnitProvider>(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: DashboardWidget(
                totalKcalSupplied: 1200,
                totalKcalBurned: 0,
                totalKcalDaily: 2500,
                totalKcalLeft: 1300,
                totalCarbsIntake: 100,
                totalFatsIntake: 30,
                totalProteinsIntake: 60,
                totalCarbsGoal: 375,
                totalFatsGoal: 69,
                totalProteinsGoal: 93,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 100/375 = 27%, 30/69 = 43%, 60/93 = 65%.
    expect(find.text(l10nEn.forkDashboardShareOfDay('27')), findsOneWidget);
    expect(find.text(l10nEn.forkDashboardShareOfDay('43')), findsOneWidget);
    expect(find.text(l10nEn.forkDashboardShareOfDay('65')), findsOneWidget);
  });
}
