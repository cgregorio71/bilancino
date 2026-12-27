// Fork Bilancino: i dettagli di un alimento o di un'attività già registrati,
// mostrati nelle finestre «Modifica» che si aprono toccandoli nel Diario e
// nella Home. I valori seguono la quantità (o la durata) scritta nel campo,
// così si vede subito cosa cambia prima di premere OK.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/user_activity_entity.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/off_const.dart';
import 'package:opennutritracker/features/add_meal/data/dto/sp/sp_const.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';
import 'package:opennutritracker/features/home/presentation/widgets/meal_recap_sheet.dart';
import 'package:opennutritracker/features/meal_detail/presentation/widgets/meal_detail_nutriments_table.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// Quanto di un nutriente c'è in [amount] g/ml, dato il valore per 100:
/// null se l'alimento non ha il dato (mai uno 0 inventato).
double? nutrientForAmount(double? per100, double amount) =>
    per100 == null ? null : per100 * amount / 100;

/// Da quale macronutriente vengono le calorie dell'alimento, in percentuale:
/// lo stesso calcolo del riepilogo del pasto. Dipende dall'alimento e non
/// dalla quantità, quindi si calcola sui valori per 100. Null se manca anche
/// un solo dato: contarlo 0 gonfierebbe le altre quote.
({int carbs, int protein, int fat})? foodEnergySplit(MealNutrimentsEntity n) {
  final carbs = n.carbohydrates100;
  final protein = n.proteins100;
  final fat = n.fat100;
  if (carbs == null || protein == null || fat == null) return null;
  return MealRecap(
    kcal: n.energyKcal100 ?? 0,
    carbs: carbs,
    protein: protein,
    fat: fat,
  ).energySplit;
}

/// Le kcal di un'attività con la durata [minutes] al posto di quella
/// registrata. Le kcal crescono con il tempo (MET × peso × ore, e gli
/// allenamenti importati si ricalcolano in proporzione), quindi basta la
/// proporzione. Per un'attività personalizzata il campo è già in kcal.
double activityKcalFor(UserActivityEntity activity, double? value) {
  final stored = activity.effectiveBurnedKcal;
  if (value == null || value <= 0) return stored;
  if (activity.physicalActivityEntity.isCustom) return value;
  final duration = activity.duration;
  return duration > 0 ? stored * value / duration : stored;
}

/// Da dove viene l'alimento: la banca dati (BLS, FDC…), Open Food Facts,
/// oppure un alimento o una ricetta dell'utente. Null se non si sa.
String? mealSourceLabel(BuildContext context, MealEntity meal) {
  final backend = SPConst.foodSourceShortNames[meal.backendSource];
  if (backend != null) return backend;
  switch (meal.source) {
    case MealSourceEntity.off:
      return OFFConst.offSourceName;
    case MealSourceEntity.custom:
      return S.of(context).forkItemDetailsCustomFood;
    case MealSourceEntity.recipe:
      return S.of(context).forkItemDetailsRecipe;
    case MealSourceEntity.fdc:
    case MealSourceEntity.unknown:
      return null;
  }
}

String _formatAmount(BuildContext context, double value) {
  final abs = value.abs();
  return (NumberFormat.decimalPattern(
    Localizations.localeOf(context).toString(),
  )..maximumFractionDigits = abs < 1 ? 2 : (abs < 10 ? 1 : 0)).format(value);
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// Dettagli di un alimento registrato, per [amount] g/ml (quella del campo).
class IntakeDetails extends StatelessWidget {
  final IntakeEntity intake;
  final double amount;

  const IntakeDetails({super.key, required this.intake, required this.amount});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final n = intake.meal.nutriments;
    final palette = _palette(context);

    String grams(double? per100, [String unit = 'g']) {
      final value = nutrientForAmount(per100, amount);
      return value == null
          ? missingNutrientPlaceholder
          : '${_formatAmount(context, value)} $unit';
    }

    final split = foodEnergySplit(n);
    String macro(double? per100, int? percent) => percent == null
        ? grams(per100)
        : s.forkItemDetailsGramsWithShare(grams(per100), percent);

    final energy = nutrientForAmount(n.energyKcal100, amount);
    final rows = <_DetailsRow>[
      _DetailsRow(
        _capitalized(s.energyLabel),
        energy == null
            ? missingNutrientPlaceholder
            : EnergyDisplay.formatWithUnit(context, energy),
      ),
      _DetailsRow(
        _capitalized(s.carbohydrateLabel),
        macro(n.carbohydrates100, split?.carbs),
      ),
      if (n.sugars100 != null)
        _DetailsRow(
          s.forkItemDetailsOfWhich(s.sugarLabel),
          grams(n.sugars100),
          indented: true,
        ),
      _DetailsRow(_capitalized(s.fatLabel), macro(n.fat100, split?.fat)),
      if (n.saturatedFat100 != null)
        _DetailsRow(
          s.forkItemDetailsOfWhich(s.saturatedFatLabel),
          grams(n.saturatedFat100),
          indented: true,
        ),
      _DetailsRow(
        _capitalized(s.proteinLabel),
        macro(n.proteins100, split?.protein),
      ),
      if (n.fiber100 != null)
        _DetailsRow(_capitalized(s.fiberLabel), grams(n.fiber100)),
    ];

    // Solo i micronutrienti che l'alimento ha davvero.
    final micros =
        <(String, double?, String)>[
              (s.monounsaturatedFatLabel, n.monounsaturatedFat100, 'g'),
              (s.polyunsaturatedFatLabel, n.polyunsaturatedFat100, 'g'),
              (s.transFatLabel, n.transFat100, 'g'),
              (s.cholesterolLabel, n.cholesterol100, 'mg'),
              (s.sodiumLabel, n.sodium100, 'mg'),
              (s.potassiumLabel, n.potassium100, 'mg'),
              (s.magnesiumLabel, n.magnesium100, 'mg'),
              (s.calciumLabel, n.calcium100, 'mg'),
              (s.ironLabel, n.iron100, 'mg'),
              (s.zincLabel, n.zinc100, 'mg'),
              (s.phosphorusLabel, n.phosphorus100, 'mg'),
              (s.vitaminALabel, n.vitaminA100, 'µg'),
              (s.vitaminCLabel, n.vitaminC100, 'mg'),
              (s.vitaminDLabel, n.vitaminD100, 'µg'),
              (s.vitaminB6Label, n.vitaminB6100, 'mg'),
              (s.vitaminB12Label, n.vitaminB12100, 'µg'),
              (s.niacinLabel, n.niacin100, 'mg'),
            ]
            .where((m) => m.$2 != null)
            .map((m) => _DetailsRow(_capitalized(m.$1), grams(m.$2, m.$3)))
            .toList();

    final brand = intake.meal.brands?.trim();
    final source = mealSourceLabel(context, intake.meal);

    return Semantics(
      identifier: 'fork-intake-details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Heading(
            title: intake.meal.name ?? '?',
            subtitle: (brand == null || brand.isEmpty) ? null : brand,
            palette: palette,
          ),
          const SizedBox(height: Dimens.spacing4),
          _DetailsTable(rows: rows, palette: palette),
          if (split != null) ...[
            const SizedBox(height: Dimens.spacing8),
            Text(
              s.forkItemDetailsShareNote,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
          if (micros.isNotEmpty)
            Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(
                  s.forkItemDetailsMicronutrients(micros.length),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                children: [_DetailsTable(rows: micros, palette: palette)],
              ),
            ),
          if (source != null) ...[
            const SizedBox(height: Dimens.spacing8),
            Text(
              s.forkItemDetailsSource(source),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dettagli di un'attività registrata; [value] è quanto scritto nel campo
/// (minuti, o kcal per un'attività personalizzata), null se non è un numero.
class ActivityDetails extends StatelessWidget {
  final UserActivityEntity activity;
  final double? value;

  const ActivityDetails({super.key, required this.activity, this.value});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final pa = activity.physicalActivityEntity;
    // Per l'attività personalizzata la «descrizione» è un'istruzione
    // («Inserisci direttamente le calorie…»), non un dettaglio: non si mostra.
    final description = pa.isCustom ? '' : pa.getDescription(context).trim();
    final minutes = pa.isCustom
        ? null
        : ((value != null && value! > 0) ? value! : activity.duration);
    final reported = activity.sourceReportedKcal;

    final rows = <_DetailsRow>[
      if (minutes != null)
        _DetailsRow(
          s.forkItemDetailsDuration,
          '${_formatAmount(context, minutes)} ${s.minuteShortLabel}',
        ),
      _DetailsRow(
        s.forkItemDetailsBurned,
        EnergyDisplay.formatWithUnit(context, activityKcalFor(activity, value)),
      ),
      if (!pa.isCustom && activity.externalId == null && pa.mets > 0)
        _DetailsRow(s.forkItemDetailsMet, _formatAmount(context, pa.mets)),
      if (activity.externalId != null && reported != null)
        _DetailsRow(
          s.forkItemDetailsDeviceReported,
          EnergyDisplay.formatWithUnit(context, reported),
        ),
    ];

    return Semantics(
      identifier: 'fork-activity-details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Heading(
            title: pa.getName(context),
            subtitle: description.isEmpty ? null : description,
            palette: palette,
          ),
          const SizedBox(height: Dimens.spacing4),
          _DetailsTable(rows: rows, palette: palette),
          if (activity.externalId != null) ...[
            const SizedBox(height: Dimens.spacing8),
            Text(
              s.forkItemDetailsImported,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

AppPalette _palette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppPalette.dark
    : AppPalette.light;

class _Heading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final AppPalette palette;

  const _Heading({required this.title, this.subtitle, required this.palette});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleMedium?.copyWith(
            color: palette.textStrong,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
          ),
      ],
    );
  }
}

class _DetailsRow {
  final String label;
  final String value;

  /// Voce «di cui»: rientrata rispetto al nutriente che dettaglia.
  final bool indented;

  const _DetailsRow(this.label, this.value, {this.indented = false});
}

class _DetailsTable extends StatelessWidget {
  final List<_DetailsRow> rows;
  final AppPalette palette;

  const _DetailsTable({required this.rows, required this.palette});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: palette.textStrong);
    return Table(
      // Il valore prende solo lo spazio che gli serve: il resto va al nome,
      // che così va a capo di rado.
      columnWidths: const {1: IntrinsicColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(
          color: palette.border,
          width: Dimens.hairline,
        ),
      ),
      children: [
        for (final row in rows)
          TableRow(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  row.indented ? Dimens.spacing12 : 0,
                  Dimens.spacing8,
                  Dimens.spacing8,
                  Dimens.spacing8,
                ),
                child: Text(row.label, style: style),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Dimens.spacing8),
                child: Text(
                  row.value,
                  style: style,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
