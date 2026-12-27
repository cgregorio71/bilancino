// Fork Bilancino: riepilogo di un pasto (colazione, pranzo, cena, spuntini).
//
// Si apre toccando l'intestazione del pasto in Home e nel Diario
// (intake_vertical_list.dart): kcal, carboidrati, proteine e grassi con la
// quota delle kcal del pasto e la quota dell'obiettivo DEL PASTO (quella del
// giorno sta nei riquadri in alto della Home), la ripartizione delle calorie
// e i cibi.
// File solo del fork, per tenere piccole le modifiche ai file di upstream.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/meal_value_unit_text.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// I totali di un pasto, calcolati dai cibi registrati.
class MealRecap {
  final double kcal;
  final double carbs;
  final double protein;
  final double fat;

  const MealRecap({
    required this.kcal,
    required this.carbs,
    required this.protein,
    required this.fat,
  });

  factory MealRecap.of(List<IntakeEntity> intakes) => MealRecap(
    kcal: intakes.fold(0.0, (sum, i) => sum + i.totalKcal),
    carbs: intakes.fold(0.0, (sum, i) => sum + i.totalCarbsGram),
    protein: intakes.fold(0.0, (sum, i) => sum + i.totalProteinsGram),
    fat: intakes.fold(0.0, (sum, i) => sum + i.totalFatsGram),
  );

  /// Quota delle calorie che viene da ciascun macronutriente, in percentuale,
  /// calcolata dai grammi (4 kcal/g carboidrati e proteine, 9 kcal/g grassi).
  /// Null se il pasto non ha macronutrienti registrati.
  ({int carbs, int protein, int fat})? get energySplit {
    final c = carbs * 4;
    final p = protein * 4;
    final f = fat * 9;
    final total = c + p + f;
    if (total <= 0) return null;
    final carbsPct = (c / total * 100).round();
    // Mai oltre il resto: 50,5% e 49,5% arrotondate in su farebbero 101 e i
    // grassi -1.
    final proteinPct = min((p / total * 100).round(), 100 - carbsPct);
    // I grassi prendono il resto, così la somma fa sempre 100.
    return (
      carbs: carbsPct,
      protein: proteinPct,
      fat: 100 - carbsPct - proteinPct,
    );
  }

  /// Percentuale di un obiettivo, o null se l'obiettivo non c'è.
  static int? shareOfGoal(double grams, double? goal) =>
      goal == null || goal <= 0 ? null : (grams / goal * 100).round();
}

/// Grammi leggibili: al massimo un decimale sotto i 10 g, interi sopra
/// (5 → «5», 4,5 → «4,5», 23,4 → «23»).
String formatGrams(BuildContext context, double grams) =>
    (NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    )..maximumFractionDigits = grams.abs() < 10 ? 1 : 0).format(grams);

/// La riga dei macro di un pasto. Accanto ai grammi, se il pasto ha i suoi
/// obiettivi: quanto dell'obiettivo DEL PASTO
/// (quota del pasto × obiettivo del giorno) è stato mangiato, come
/// «702 / 801 kcal» accanto al titolo:
/// «Carb 67 g (60%) · Prot 43 g (119%) · Grassi 28 g (93%)».
/// Senza obiettivi del pasto, solo i grammi.
String mealMacrosText(
  BuildContext context,
  MealRecap recap, {
  double? carbsGoal,
  double? proteinGoal,
  double? fatGoal,
}) {
  final s = S.of(context);
  final c = formatGrams(context, recap.carbs);
  final p = formatGrams(context, recap.protein);
  final f = formatGrams(context, recap.fat);
  final carbsPct = MealRecap.shareOfGoal(recap.carbs, carbsGoal);
  final proteinPct = MealRecap.shareOfGoal(recap.protein, proteinGoal);
  final fatPct = MealRecap.shareOfGoal(recap.fat, fatGoal);
  if (carbsPct == null || proteinPct == null || fatPct == null) {
    return s.forkMealMacrosLine(c, p, f);
  }
  return s.forkMealMacrosLineWithShare(
    c,
    carbsPct.toString(),
    p,
    proteinPct.toString(),
    f,
    fatPct.toString(),
  );
}

/// Apre il riepilogo del pasto [title] con i cibi [intakes]. Gli obiettivi
/// sono quelli DEL PASTO (quota del pasto × obiettivo del giorno).
Future<void> showMealRecapSheet(
  BuildContext context, {
  required String title,
  required List<IntakeEntity> intakes,
  required bool usesImperialUnits,
  double? carbsGoal,
  double? proteinGoal,
  double? fatGoal,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.4,
    maxChildSize: 0.95,
    builder: (context, controller) => MealRecapView(
      title: title,
      intakes: intakes,
      usesImperialUnits: usesImperialUnits,
      carbsGoal: carbsGoal,
      proteinGoal: proteinGoal,
      fatGoal: fatGoal,
      scrollController: controller,
    ),
  ),
);

class MealRecapView extends StatelessWidget {
  final String title;
  final List<IntakeEntity> intakes;
  final bool usesImperialUnits;
  final double? carbsGoal;
  final double? proteinGoal;
  final double? fatGoal;
  final ScrollController? scrollController;

  const MealRecapView({
    super.key,
    required this.title,
    required this.intakes,
    required this.usesImperialUnits,
    this.carbsGoal,
    this.proteinGoal,
    this.fatGoal,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final recap = MealRecap.of(intakes);
    final split = recap.energySplit;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(
        Dimens.spacing20,
        0,
        Dimens.spacing20,
        Dimens.spacing32,
      ),
      children: [
        Text(
          s.forkMealRecapTitle(title),
          style: textTheme.titleLarge?.copyWith(
            color: palette.textStrong,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: Dimens.spacing4),
        Text(
          EnergyDisplay.formatWithUnit(context, recap.kcal),
          style: textTheme.headlineMedium?.copyWith(
            color: palette.textStrong,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: Dimens.spacing20),
        _MacroRow(
          label: s.mealCarbsLabel,
          grams: recap.carbs,
          energyPct: split?.carbs,
          goal: carbsGoal,
          color: palette.carbsColor,
        ),
        _MacroRow(
          label: s.mealProteinLabel,
          grams: recap.protein,
          energyPct: split?.protein,
          goal: proteinGoal,
          color: palette.proteinColor,
        ),
        _MacroRow(
          label: s.mealFatLabel,
          grams: recap.fat,
          energyPct: split?.fat,
          goal: fatGoal,
          color: palette.fatColor,
        ),
        if (split != null) ...[
          const SizedBox(height: Dimens.spacing12),
          Text(
            s.forkMealRecapEnergySplitTitle,
            style: textTheme.titleSmall?.copyWith(color: palette.textStrong),
          ),
          const SizedBox(height: Dimens.spacing8),
          ClipRRect(
            borderRadius: BorderRadius.circular(Dimens.radiusM),
            child: SizedBox(
              height: 12,
              // stretch: senza, le ColoredBox vuote sono alte 0 e la barra
              // non si vede.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (split.carbs > 0)
                    Expanded(
                      flex: split.carbs,
                      child: ColoredBox(color: palette.carbsColor),
                    ),
                  if (split.protein > 0)
                    Expanded(
                      flex: split.protein,
                      child: ColoredBox(color: palette.proteinColor),
                    ),
                  if (split.fat > 0)
                    Expanded(
                      flex: split.fat,
                      child: ColoredBox(color: palette.fatColor),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Dimens.spacing8),
          Wrap(
            spacing: Dimens.spacing16,
            runSpacing: Dimens.spacing4,
            children: [
              _Legend(
                palette.carbsColor,
                '${s.mealCarbsLabel} ${split.carbs}%',
              ),
              _Legend(
                palette.proteinColor,
                '${s.mealProteinLabel} ${split.protein}%',
              ),
              _Legend(palette.fatColor, '${s.mealFatLabel} ${split.fat}%'),
            ],
          ),
          const SizedBox(height: Dimens.spacing4),
          Text(
            s.forkMealRecapEnergySplitNote,
            style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
          ),
        ],
        const SizedBox(height: Dimens.spacing20),
        Text(
          s.forkMealRecapFoodsTitle,
          style: textTheme.titleSmall?.copyWith(color: palette.textStrong),
        ),
        const SizedBox(height: Dimens.spacing4),
        for (final intake in intakes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Dimens.spacing8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        intake.meal.name ?? '',
                        style: textTheme.bodyLarge?.copyWith(
                          color: palette.textStrong,
                        ),
                      ),
                      MealValueUnitText(
                        value: intake.amount,
                        meal: intake.meal,
                        usesImperialUnits: usesImperialUnits,
                        textStyle: textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                      Text(
                        s.forkMealMacrosLine(
                          formatGrams(context, intake.totalCarbsGram),
                          formatGrams(context, intake.totalProteinsGram),
                          formatGrams(context, intake.totalFatsGram),
                        ),
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Dimens.spacing8),
                Text(
                  EnergyDisplay.formatWithUnit(context, intake.totalKcal),
                  style: textTheme.bodyMedium?.copyWith(
                    color: palette.textStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MacroRow extends StatelessWidget {
  final String label;
  final double grams;

  /// Quota delle calorie del pasto che viene da questo macro.
  final int? energyPct;
  final double? goal;
  final Color color;

  const _MacroRow({
    required this.label,
    required this.grams,
    required this.energyPct,
    required this.goal,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final share = MealRecap.shareOfGoal(grams, goal);
    return Padding(
      padding: const EdgeInsets.only(bottom: Dimens.spacing12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyLarge?.copyWith(
                    color: palette.textStrong,
                  ),
                ),
              ),
              Text(
                energyPct == null
                    ? '${formatGrams(context, grams)} g'
                    : s.forkMealRecapGramsWithShare(
                        formatGrams(context, grams),
                        energyPct.toString(),
                      ),
                style: textTheme.bodyLarge?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (share != null) ...[
            const SizedBox(height: Dimens.spacing4),
            ClipRRect(
              borderRadius: BorderRadius.circular(Dimens.radiusM),
              child: LinearProgressIndicator(
                value: (share / 100).clamp(0.0, 1.0),
                minHeight: 8,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
              ),
            ),
            const SizedBox(height: Dimens.spacing4),
            Text(
              s.forkMealRecapShareOfMealGoal(
                share.toString(),
                formatGrams(context, goal!),
              ),
              style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;

  const _Legend(this.color, this.text);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: Dimens.spacing4),
      Text(text, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
