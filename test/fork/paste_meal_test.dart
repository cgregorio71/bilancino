// Fork Bilancino: «Incolla dati» nella schermata dell'alimento
// (lib/features/edit_meal/presentation/fork_paste_meal.dart).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:opennutritracker/features/edit_meal/presentation/fork_paste_meal.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:provider/provider.dart';

import '../helpers/test_l10n.dart';

const yogurtLines = '''
nome = Yogurt greco
kcal = 97
carboidrati = 3,6
grassi = 5
proteine = 9
''';

// Tabella nutrizionale di un'etichetta copiata da un sito.
const labelTable = '''
Valori nutrizionali medi per 100 g
Energia\t406 kJ / 97 kcal
Grassi\t5 g
di cui acidi grassi saturi\t3,2 g
Carboidrati\t3,6 g
di cui zuccheri\t3,6 g
Fibre\t0 g
Proteine\t9 g
Sale\t0,1 g
Calcio\t120 mg\t15%
Vitamina D\t2,5 µg\t50%
''';

void main() {
  group('parsePastedMeal', () {
    test('«chiave = valore», una voce per riga', () {
      final p = parsePastedMeal(yogurtLines);
      expect(p.name, 'Yogurt greco');
      expect(p.kcal, 97);
      expect(p.carbs, 3.6);
      expect(p.fat, 5);
      expect(p.protein, 9);
      expect(p.needsAdvancedForm, isFalse);
    });

    test('tutto su una riga, virgole e decimali con la virgola', () {
      final p = parsePastedMeal(
        'nome: Pasta, integrale; calorie: 350, carboidrati: 64,5, '
        'grassi: 2,5, proteine: 13',
      );
      expect(p.name, 'Pasta, integrale');
      expect(p.kcal, 350);
      expect(p.carbs, 64.5);
      expect(p.fat, 2.5);
      expect(p.protein, 13);
    });

    test('tabella da foglio di calcolo: intestazioni e una riga di valori', () {
      final p = parsePastedMeal(
        'Nome\tEnergia (kcal)\tCarboidrati (g)\tGrassi\tProteine\n'
        'Bresaola\t151\t0\t2,6\t32\n'
        'Prosciutto\t268\t0\t18\t26\n',
      );
      expect(p.name, 'Bresaola');
      expect(p.kcal, 151);
      expect(p.carbs, 0);
      expect(p.fat, 2.6);
      expect(p.protein, 32);
    });

    test('CSV con il punto e virgola', () {
      final p = parsePastedMeal(
        'alimento;kcal;carboidrati;grassi;proteine\n'
        'Mela;52;14;0,2;0,3',
      );
      expect(p.name, 'Mela');
      expect(p.kcal, 52);
      expect(p.fat, 0.2);
      expect(p.protein, 0.3);
    });

    test('tabella nutrizionale di un\'etichetta', () {
      final p = parsePastedMeal(labelTable);
      expect(p.kcal, 97);
      expect(p.kj, 406);
      expect(p.fat, 5);
      expect(p.saturatedFat, 3.2);
      expect(p.carbs, 3.6);
      expect(p.sugars, 3.6);
      expect(p.fiber, 0);
      expect(p.protein, 9);
      // 0,1 g di sale = 40 mg di sodio.
      expect(p.sodiumMg, closeTo(40, 0.001));
      expect(p.calciumMg, 120);
      expect(p.vitaminDUg, 2.5);
      expect(p.baseQuantity, 100);
      expect(p.quantityUnit, 'g');
      expect(p.needsAdvancedForm, isTrue);
    });

    test('minerali e vitamine, con le unità convertite', () {
      final p = parsePastedMeal(
        'Ferro\t1,4 mg\n'
        'Potassio 0,35 g\n'
        'Magnesio: 30 mg\n'
        'Vitamina B12\t0,5 mcg\n',
      );
      expect(p.ironMg, 1.4);
      expect(p.potassiumMg, closeTo(350, 0.001));
      expect(p.magnesiumMg, 30);
      expect(p.vitaminB12Ug, 0.5);
      expect(p.needsAdvancedForm, isTrue);
      // 200 UI di vitamina D = 5 µg; senza unità vale quella del campo.
      expect(parsePastedMeal('vitamina D3 = 200 UI').vitaminDUg, 5);
      expect(parsePastedMeal('calcio = 250').calciumMg, 250);
      expect(parsePastedMeal('vitamina b12 (mg) = 0,001').vitaminB12Ug, 1);
      // Solo la percentuale dei valori di riferimento: niente quantità.
      expect(parsePastedMeal('calcio = 15%').calciumMg, isNull);
    });

    test('etichetta a più colonne: vale la colonna «per 100 g»', () {
      final p = parsePastedMeal(
        'Dichiarazione nutrizionale | Per 100 g | Per porzione (30 g)\n'
        'Energia | 1.552 kJ | 466 kJ\n'
        'Grassi | 1,5 g | 0,5 g\n'
        'Proteine | 13 g | 3,9 g\n',
      );
      expect(p.kj, 1552);
      expect(p.energyFor(usesKj: false), closeTo(1552 / 4.184, 0.5));
      expect(p.fat, 1.5);
      expect(p.protein, 13);
      expect(p.baseQuantity, 100);
    });

    test('solo kJ: nel campo va convertito', () {
      final p = parsePastedMeal('energia = 400 kJ');
      expect(p.kcal, isNull);
      expect(p.energyFor(usesKj: true), 400);
      expect(p.energyFor(usesKj: false), closeTo(95.6, 0.1));
    });

    test('sodio e sale finiscono nel campo del sodio in mg', () {
      expect(parsePastedMeal('sodio = 0,4 g').sodiumMg, 400);
      expect(parsePastedMeal('sodio (mg) = 120').sodiumMg, 120);
      expect(parsePastedMeal('sale = 1,2').sodiumMg, closeTo(480, 0.001));
    });

    test('marca, codice a barre e quantità', () {
      final p = parsePastedMeal(
        'marca = Fage\ncodice a barre = 5 201054 017593\n'
        'confezione = 0,5 kg\nporzione: 125 g',
      );
      expect(p.brands, 'Fage');
      expect(p.barcode, '5201054017593');
      expect(p.packageQuantity, 500);
      expect(p.servingQuantity, 125);
      expect(p.quantityUnit, 'g');
    });

    test(
      'il modello in docs/esempio-incolla-dati.txt compila tutti i campi',
      () {
        final p = parsePastedMeal(
          File('docs/esempio-incolla-dati.txt').readAsStringSync(),
        );
        expect(p.fields, PastedField.values.toSet());
        expect(p.name, 'Yogurt greco ai mirtilli');
        expect(p.barcode, '2000000000008');
        expect(p.packageQuantity, 500);
        expect(p.servingQuantity, 150);
        expect(p.baseQuantity, 100);
        expect(p.kcal, 97);
        expect(p.sodiumMg, closeTo(40, 0.001));
        expect(p.calciumMg, 120);
        expect(p.vitaminB12Ug, 0.5);
      },
    );

    test('niente di riconoscibile', () {
      expect(parsePastedMeal('').isEmpty, isTrue);
      expect(parsePastedMeal('ciao, come stai?').isEmpty, isTrue);
      expect(parsePastedMeal('https://example.org/pagina').isEmpty, isTrue);
    });

    test('numeri per i campi', () {
      expect(formatPastedNumber(97), '97');
      expect(formatPastedNumber(3.6), '3.6');
      expect(formatPastedNumber(0.255), '0.26');
      expect(formatPastedNumber(40.0), '40');
    });
  });

  group('schermata dell\'alimento', () {
    final getIt = GetIt.instance;
    late _RecordingCustomMealDataSource dataSource;
    String? clipboard;

    final meal = MealEntity(
      code: 'uuid-nuovo',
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

    Future<void> pumpEditor(
      WidgetTester tester, {
      CustomMealFormMode mode = CustomMealFormMode.simple,
    }) async {
      dataSource = _RecordingCustomMealDataSource();
      getIt.registerFactory<EditMealBloc>(
        () => EditMealBloc(
          _FakeGetConfigUsecase(),
          dataSource,
          _FakeConfigRepository(mode),
          _FakeFavouriteMealRepository(),
          _RecordingIntakeRepository(),
        ),
      );
      addTearDown(getIt.reset);
      dataSource.library.add(MealDBO.fromMealEntity(meal));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData' && clipboard != null
            ? <String, dynamic>{'text': clipboard}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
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

    String text(WidgetTester tester, String labelStart) =>
        tester.widget<TextField>(field(labelStart)).controller!.text;

    Future<void> tapPaste(WidgetTester tester) async {
      await tester.ensureVisible(find.text(l10nEn.forkPasteMealButton));
      await tester.tap(find.text(l10nEn.forkPasteMealButton));
      await tester.pumpAndSettle();
    }

    testWidgets('dagli appunti compila i campi e si salva', (tester) async {
      clipboard = yogurtLines;
      await pumpEditor(tester);
      await tapPaste(tester);

      expect(text(tester, l10nEn.mealNameLabel), 'Yogurt greco');
      expect(text(tester, l10nEn.mealEnergyLabel), '97');
      expect(text(tester, l10nEn.mealCarbsLabel), '3.6');
      expect(text(tester, l10nEn.mealFatLabel), '5');
      expect(text(tester, l10nEn.mealProteinLabel), '9');
      final filled = [
        l10nEn.mealNameLabel,
        l10nEn.mealEnergyLabel,
        l10nEn.mealCarbsLabel,
        l10nEn.mealFatLabel,
        l10nEn.mealProteinLabel,
      ].map((l) => l.toLowerCase()).join(', ');
      expect(find.text(l10nEn.forkPasteMealFilled(filled)), findsOneWidget);
      // Niente quantità né micronutrienti: resta il modulo semplice.
      expect(field(l10nEn.baseQuantityLabel), findsNothing);

      await tester.tap(
        find.widgetWithText(FilledButton, l10nEn.buttonSaveLabel),
      );
      await tester.pumpAndSettle();
      final saved = dataSource.saves.single.$1;
      expect(saved.name, 'Yogurt greco');
      expect(saved.nutriments.energyKcal100, 97);
      expect(saved.nutriments.carbohydrates100, 3.6);
      expect(saved.nutriments.fat100, 5);
      expect(saved.nutriments.proteins100, 9);
    });

    testWidgets('un\'etichetta passa al modulo avanzato; «Annulla» rimette '
        'tutto com\'era', (tester) async {
      clipboard = labelTable;
      await pumpEditor(tester);
      await tapPaste(tester);

      expect(text(tester, l10nEn.baseQuantityLabel), '100');
      expect(text(tester, l10nEn.mealEnergyLabel), '97');
      expect(text(tester, l10nEn.sodiumLabel), '40');
      expect(text(tester, l10nEn.calciumLabel), '120');
      expect(text(tester, l10nEn.vitaminDLabel), '2.5');
      expect(
        find.textContaining(l10nEn.forkPasteMealSwitchedToAdvanced),
        findsOneWidget,
      );

      await tester.tap(find.text(l10nEn.forkPasteMealUndo));
      await tester.pumpAndSettle();
      expect(text(tester, l10nEn.mealNameLabel), 'Pasta al pomodoro');
      expect(text(tester, l10nEn.mealEnergyLabel), '');
      expect(field(l10nEn.baseQuantityLabel), findsNothing);
    });

    testWidgets('appunti vuoti: si incolla nella finestra', (tester) async {
      clipboard = null;
      await pumpEditor(tester);
      await tapPaste(tester);
      expect(find.text(l10nEn.forkPasteMealDialogTitle), findsOneWidget);

      final dialogField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.labelText == l10nEn.forkPasteMealDialogField,
      );
      await tester.enterText(dialogField, 'boh');
      await tester.tap(find.text(l10nEn.forkPasteMealFill));
      await tester.pumpAndSettle();
      expect(find.text(l10nEn.forkPasteMealNothingFound), findsOneWidget);

      await tester.enterText(dialogField, 'kcal = 50\nproteine = 4');
      await tester.tap(find.text(l10nEn.forkPasteMealFill));
      await tester.pumpAndSettle();
      expect(find.text(l10nEn.forkPasteMealDialogTitle), findsNothing);
      expect(text(tester, l10nEn.mealEnergyLabel), '50');
      expect(text(tester, l10nEn.mealProteinLabel), '4');
    });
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
  final CustomMealFormMode mode;

  _FakeConfigRepository(this.mode);

  @override
  Future<String?> getCustomMealFormMode() async => mode.name;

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
