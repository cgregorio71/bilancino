// Fork Bilancino: test della correzione in edit_meal_screen.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:opennutritracker/core/data/data_source/custom_meal_data_source.dart';
import 'package:opennutritracker/core/data/dbo/meal_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/favourite_meal_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/get_config_usecase.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/edit_meal/presentation/edit_meal_screen.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

import '../helpers/test_l10n.dart';

/// Fork Bilancino: con «Quantità totale» i controlli di Modifica pasto si
/// fanno sul peso della confezione, non sui 100 g di base, e i messaggi
/// sono tradotti. Prima un pasto da 300 g con 110 g di macronutrienti
/// veniva rifiutato con «Total macros (110.0g) exceed base quantity (100g)».
void main() {
  final getIt = GetIt.instance;
  late _RecordingCustomMealDataSource dataSource;

  setUp(() {
    dataSource = _RecordingCustomMealDataSource();
    getIt.registerFactory<EditMealBloc>(
      () => EditMealBloc(
        _FakeGetConfigUsecase(),
        dataSource,
        _FakeConfigRepository(),
        _FakeFavouriteMealRepository(),
        _RecordingIntakeRepository(),
      ),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  final meal = MealEntity(
    code: 'uuid-pasta',
    name: 'Pasta al pomodoro',
    url: null,
    mealQuantity: '100',
    mealUnit: 'gml',
    servingQuantity: 100,
    servingUnit: 'gml',
    servingSize: '',
    nutriments: const MealNutrimentsEntity(
      energyKcal100: null,
      carbohydrates100: null,
      fat100: null,
      proteins100: null,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    ),
    source: MealSourceEntity.custom,
  );

  Future<void> pumpEditor(WidgetTester tester) async {
    dataSource.library.add(MealDBO.fromMealEntity(meal));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<EnergyUnitProvider>(
        create: (_) => EnergyUnitProvider(),
        child: MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('custom meals')),
            ),
            MaterialPageRoute<void>(
              settings: RouteSettings(
                arguments: EditMealScreenArguments(
                  DateTime(2026, 12, 14),
                  meal,
                  IntakeTypeEntity.lunch,
                  false,
                  editOnly: true,
                ),
              ),
              builder: (_) => const EditMealScreen(),
            ),
          ],
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String labelStart) => find.byWidgetPredicate(
    (w) =>
        w is TextField &&
        (w.decoration?.labelText?.startsWith(labelStart) ?? false),
  );

  Future<void> type(WidgetTester tester, String labelStart, String v) async {
    await tester.ensureVisible(field(labelStart));
    await tester.enterText(field(labelStart), v);
  }

  Future<void> fillTotals(WidgetTester tester, {required String pack}) async {
    await type(tester, l10nEn.mealSizeLabel, pack);
    await tester.ensureVisible(find.text(l10nEn.mealNutrientsTotalLabel));
    await tester.tap(find.text(l10nEn.mealNutrientsTotalLabel));
    await tester.pumpAndSettle();
    await type(tester, l10nEn.mealCarbsLabel, '86');
    await type(tester, l10nEn.mealFatLabel, '10');
    await type(tester, l10nEn.mealProteinLabel, '14');
    await tester.tap(find.widgetWithText(FilledButton, l10nEn.buttonSaveLabel));
    await tester.pumpAndSettle();
  }

  testWidgets('quantità totale: 110 g di macro in una confezione da 300 g '
      'si salvano, riportati a 100 g', (tester) async {
    await pumpEditor(tester);
    await fillTotals(tester, pack: '300');

    expect(
      find.text(l10nEn.forkEditMealMacrosTooHighLabel('110.0', '300')),
      findsNothing,
    );
    expect(dataSource.saves, hasLength(1));
    final saved = dataSource.saves.single.$1.nutriments;
    expect(saved.carbohydrates100, closeTo(86 / 3, 0.01));
    expect(saved.fat100, closeTo(10 / 3, 0.01));
    expect(saved.proteins100, closeTo(14 / 3, 0.01));
  });

  testWidgets('quantità totale: 110 g di macro in una confezione da 100 g '
      'si fermano, con il messaggio tradotto', (tester) async {
    await pumpEditor(tester);
    await fillTotals(tester, pack: '100');

    expect(dataSource.saves, isEmpty);
    expect(
      find.text(l10nEn.forkEditMealMacrosTooHighLabel('110.0', '100')),
      findsOneWidget,
    );
  });
}

class _RecordingCustomMealDataSource implements CustomMealDataSource {
  final saves = <(MealDBO, MealDBO?)>[];
  final library = <MealDBO>[];

  @override
  List<MealDBO> getAllCustomMeals() => library;

  /// When set, every save waits for it, standing in for a slow disk write.
  Completer<void>? gate;

  @override
  Future<void> saveCustomMeal(MealDBO mealDBO, {MealDBO? previous}) async {
    saves.add((mealDBO, previous));
    await gate?.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _RecordingIntakeRepository implements IntakeRepository {
  final moves = <(String, MealDBO)>[];

  @override
  Future<int> moveCustomMealInEveryProfile({
    required String fromMealKey,
    required MealDBO toMeal,
  }) async {
    moves.add((fromMealKey, toMeal));
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _FakeGetConfigUsecase implements GetConfigUsecase {
  @override
  Future<ConfigEntity> getConfig() async =>
      const ConfigEntity(true, true, false, AppThemeEntity.system);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _FakeConfigRepository implements ConfigRepository {
  @override
  Future<String?> getCustomMealFormMode() async =>
      CustomMealFormMode.advanced.name;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// #1307 moves a favourite along with the edit; nothing is starred here.
class _FakeFavouriteMealRepository implements FavouriteMealRepository {
  @override
  Future<void> moveFavourite(MealEntity previous, MealEntity updated) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}
