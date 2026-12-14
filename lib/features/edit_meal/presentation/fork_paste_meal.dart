// Fork Bilancino: «Incolla dati» nella schermata dell'alimento.
//
// Riconosce i dati di un alimento in un testo copiato:
// - «chiave = valore» o «chiave: valore», una voce per riga oppure più voci
//   sulla stessa riga separate da virgola, punto e virgola o tab
//   (nome = Yogurt greco, kcal = 97, carboidrati = 3,6, grassi = 5);
// - una tabella con le intestazioni nella prima riga e i valori nella
//   seconda, copiata da un foglio di calcolo (celle separate da tab, «;», «|»
//   o virgola);
// - la tabella nutrizionale di un'etichetta: una voce per riga con nome e
//   valore (Energia 406 kJ / 97 kcal, di cui zuccheri 3,6 g, Sale 0,1 g).
//
// Il riconoscimento è una funzione pura (parsePastedMeal), provata in
// test/fork/paste_meal_test.dart; la schermata applica il risultato ai campi.

import 'package:flutter/material.dart';
import 'package:opennutritracker/core/utils/calc/unit_calc.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// I campi del modulo che un testo incollato può compilare, nell'ordine in
/// cui li elenca il messaggio di conferma.
enum PastedField {
  name,
  brands,
  barcode,
  energy,
  carbs,
  fat,
  protein,
  fiber,
  saturatedFat,
  sugars,
  sodium,
  calcium,
  iron,
  potassium,
  magnesium,
  vitaminD,
  vitaminB12,
  baseQuantity,
  servingQuantity,
  packageQuantity,
}

/// I dati riconosciuti in un testo incollato. Null = non presente nel testo.
class PastedMeal {
  String? name;
  String? brands;
  String? barcode;
  double? kcal;
  double? kj;
  double? carbs;
  double? fat;
  double? protein;
  double? fiber;
  double? saturatedFat;
  double? sugars;
  double? sodiumMg;
  double? calciumMg;
  double? ironMg;
  double? potassiumMg;
  double? magnesiumMg;
  double? vitaminDUg;
  double? vitaminB12Ug;

  /// «Valori nutrizionali per»: la quantità a cui si riferiscono i valori.
  double? baseQuantity;
  double? servingQuantity;
  double? packageQuantity;

  /// 'g' o 'ml', se il testo dà l'unità delle quantità.
  String? quantityUnit;

  Set<PastedField> get fields => {
    if (name != null) PastedField.name,
    if (brands != null) PastedField.brands,
    if (barcode != null) PastedField.barcode,
    if (kcal != null || kj != null) PastedField.energy,
    if (carbs != null) PastedField.carbs,
    if (fat != null) PastedField.fat,
    if (protein != null) PastedField.protein,
    if (fiber != null) PastedField.fiber,
    if (saturatedFat != null) PastedField.saturatedFat,
    if (sugars != null) PastedField.sugars,
    if (sodiumMg != null) PastedField.sodium,
    if (calciumMg != null) PastedField.calcium,
    if (ironMg != null) PastedField.iron,
    if (potassiumMg != null) PastedField.potassium,
    if (magnesiumMg != null) PastedField.magnesium,
    if (vitaminDUg != null) PastedField.vitaminD,
    if (vitaminB12Ug != null) PastedField.vitaminB12,
    if (baseQuantity != null) PastedField.baseQuantity,
    if (servingQuantity != null) PastedField.servingQuantity,
    if (packageQuantity != null) PastedField.packageQuantity,
  };

  bool get isEmpty => fields.isEmpty;

  /// Quantità e micronutrienti hanno campi solo nella modalità avanzata.
  bool get needsAdvancedForm =>
      baseQuantity != null ||
      servingQuantity != null ||
      packageQuantity != null ||
      fiber != null ||
      saturatedFat != null ||
      sugars != null ||
      sodiumMg != null ||
      calciumMg != null ||
      ironMg != null ||
      potassiumMg != null ||
      magnesiumMg != null ||
      vitaminDUg != null ||
      vitaminB12Ug != null;

  /// L'energia nell'unità del campo: kcal, o kJ se l'utente usa i kJ.
  double? energyFor({required bool usesKj}) {
    if (usesKj) {
      return kj ?? (kcal == null ? null : UnitCalc.kcalToKj(kcal!));
    }
    return kcal ?? (kj == null ? null : UnitCalc.kjToKcal(kj!));
  }
}

enum _Key {
  name,
  brands,
  barcode,
  energy,
  kcal,
  kj,
  carbs,
  fat,
  protein,
  fiber,
  saturatedFat,
  sugars,
  salt,
  sodium,
  calcium,
  iron,
  potassium,
  magnesium,
  vitaminD,
  vitaminB12,
  base,
  serving,
  package,
}

// In ordine: le regole più specifiche prima («grassi saturi» prima di
// «grassi», «di cui zuccheri» prima di «carboidrati»).
final _keyRules = <(RegExp, _Key)>[
  (RegExp(r'satur'), _Key.saturatedFat),
  (RegExp(r'zuccher|^sugars?\b'), _Key.sugars),
  (RegExp(r'^(fibr|fiber)'), _Key.fiber),
  (RegExp(r'^(sale|salt)\b'), _Key.salt),
  (RegExp(r'^(sodio|sodium)\b'), _Key.sodium),
  (RegExp(r'^(calcio|calcium)\b'), _Key.calcium),
  (RegExp(r'^(ferro|iron)\b'), _Key.iron),
  (RegExp(r'^(potassio|potassium)\b'), _Key.potassium),
  (RegExp(r'^(magnesio|magnesium)\b'), _Key.magnesium),
  (
    RegExp(
      r'^(vitamina|vitamin|vit) ?d\d?\b|^(colecalciferolo|cholecalciferol)',
    ),
    _Key.vitaminD,
  ),
  (
    RegExp(r'^(vitamina|vitamin|vit) ?b ?12\b|^(cobalamina|cobalamin)'),
    _Key.vitaminB12,
  ),
  (
    RegExp(r'^(nome|alimento|prodotto|cibo|descrizione|name|food|product)\b'),
    _Key.name,
  ),
  (RegExp(r'^(marca|marche|marchio|brands?|produttore)\b'), _Key.brands),
  (RegExp(r'^(codice a barre|codice ean|barcode|ean|gtin)\b'), _Key.barcode),
  (RegExp(r'^(kj|kilojoule)\b'), _Key.kj),
  (RegExp(r'^(kcal|calorie|cal|calories|kilocalorie)\b'), _Key.kcal),
  (RegExp(r'^(energia|valore energetico|energy)\b'), _Key.energy),
  (
    RegExp(r'^(carboidrati|carbo|carb|carbs|glucidi|carbohydrates?)\b'),
    _Key.carbs,
  ),
  (RegExp(r'^(grassi|lipidi|fat|fats|total fat|materie grasse)\b'), _Key.fat),
  (RegExp(r'^(proteine|prot|proteins?)\b'), _Key.protein),
  (
    RegExp(r'^(confezione|dimensione confezione|peso netto|package|pack)\b'),
    _Key.package,
  ),
  (RegExp(r'^(per )?(porzione|una porzione|serving|portion)\b'), _Key.serving),
  (
    RegExp(r'^(per|valori|base|quantita|peso|grammi|quantity|weight)\b'),
    _Key.base,
  ),
];

const _accents = {
  'à': 'a',
  'á': 'a',
  'è': 'e',
  'é': 'e',
  'ì': 'i',
  'í': 'i',
  'ò': 'o',
  'ó': 'o',
  'ù': 'u',
  'ú': 'u',
};

String _normalizeKey(String raw) {
  var k = raw.toLowerCase();
  _accents.forEach((a, b) => k = k.replaceAll(a, b));
  k = k.replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), ' ');
  k = k.replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
  k = k.replaceAll(RegExp(r'\s+'), ' ').trim();
  return k.replaceFirst(RegExp(r'^(di cui|of which)\s*'), '');
}

_Key? _keyOf(String raw) {
  final k = _normalizeKey(raw);
  if (k.isEmpty) return null;
  for (final (re, key) in _keyRules) {
    if (re.hasMatch(k)) return key;
  }
  return null;
}

const _number = r'(\d+(?:[.,]\d+)*)';

/// «3,6» e «3.6» → 3.6. Con [thousands] «1.552» (o «1,552») è 1552, come si
/// scrivono i kJ su alcune etichette.
double? _parseNumber(String s, {bool thousands = false}) {
  if (thousands && RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(s)) {
    return double.tryParse(s.replaceAll(RegExp(r'[.,]'), ''));
  }
  // Più separatori («1.234,5»): l'ultimo è quello dei decimali.
  final lastSep = s.lastIndexOf(RegExp(r'[.,]'));
  if (lastSep < 0) return double.tryParse(s);
  final intPart = s.substring(0, lastSep).replaceAll(RegExp(r'[.,]'), '');
  return double.tryParse('$intPart.${s.substring(lastSep + 1)}');
}

double? _firstNumber(String value) {
  final m = RegExp(_number).firstMatch(value);
  return m == null ? null : _parseNumber(m.group(1)!);
}

/// Il numero seguito (o preceduto) da [unit], per esempio «97 kcal» o
/// «kcal 97».
double? _numberWithUnit(String value, String unit) {
  final after = RegExp(
    '$_number\\s*$unit\\b',
    caseSensitive: false,
  ).firstMatch(value);
  if (after != null) return _parseNumber(after.group(1)!, thousands: true);
  final before = RegExp(
    '\\b$unit\\s*$_number',
    caseSensitive: false,
  ).firstMatch(value);
  if (before != null) return _parseNumber(before.group(1)!, thousands: true);
  return null;
}

/// La quantità in g o ml, con l'unità se c'è: «100 g», «0,5 kg», «250 ml».
(double, String?)? _quantity(String value) {
  final m = RegExp(
    '$_number\\s*(kg|g|ml|cl|l)?\\b',
    caseSensitive: false,
  ).firstMatch(value);
  if (m == null) return null;
  final n = _parseNumber(m.group(1)!);
  if (n == null) return null;
  switch (m.group(2)?.toLowerCase()) {
    case 'kg':
      return (n * 1000, 'g');
    case 'g':
      return (n, 'g');
    case 'l':
      return (n * 1000, 'ml');
    case 'cl':
      return (n * 10, 'ml');
    case 'ml':
      return (n, 'ml');
    default:
      return (n, null);
  }
}

String _cleanText(String value) =>
    value.trim().replaceAll(RegExp('^["\'«“]+|["\'»”]+\$'), '').trim();

List<String> _cells(String line, String sep) =>
    line.split(sep).map((c) => c.trim()).toList();

/// Le coppie (chiave, valore) del testo, in uno dei formati descritti in
/// testa al file.
List<(String, String)> _pairs(List<String> lines) {
  // Tabella: intestazioni nella prima riga, valori nella seconda.
  if (lines.length >= 2 && !RegExp(r'[=:]').hasMatch(lines[0])) {
    for (final sep in ['\t', ';', '|', ',']) {
      final header = _cells(lines[0], sep);
      if (header.length < 2) continue;
      // Almeno due intestazioni diverse riconosciute: «Valori nutrizionali |
      // Per 100 g» in testa a un'etichetta non è una tabella di questo tipo.
      if (header.map(_keyOf).whereType<_Key>().toSet().length < 2) continue;
      final row = _cells(lines[1], sep);
      if (row.length != header.length) continue;
      // Nelle etichette la seconda riga comincia con un nome («Energia»).
      if (_keyOf(row[0]) != null) continue;
      return [for (var i = 0; i < header.length; i++) (header[i], row[i])];
    }
  }

  final pairs = <(String, String)>[];
  final pairRe = RegExp(
    r'([^=:,;\t|]+?)\s*[=:]\s*(.*?)\s*'
    r'(?=[,;\t|]\s*[^=:,;\t|\d\s][^=:,;\t|]*[=:]|$)',
  );
  final labelLineRe = RegExp(r'^(.*?[^\d\s<>~≈])\s*([<>~≈]?\s*\d.*)$');
  for (final line in lines) {
    if (line.contains('=') || line.contains(':')) {
      for (final m in pairRe.allMatches(line)) {
        pairs.add((m.group(1)!, m.group(2)!));
      }
      continue;
    }
    final cells = line
        .split(RegExp(r'\t|\s*\|\s*|\s{2,}|;'))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    if (cells.length >= 2) {
      // Etichette con più colonne («per 100 g», «per porzione»): la prima.
      pairs.add((cells[0], cells[1]));
      continue;
    }
    final m = labelLineRe.firstMatch(line);
    if (m != null) pairs.add((m.group(1)!, m.group(2)!));
  }
  return pairs;
}

/// Riconosce i dati di un alimento in [text]. Il risultato è vuoto
/// ([PastedMeal.isEmpty]) se non c'è niente di riconoscibile.
PastedMeal parsePastedMeal(String text) {
  final result = PastedMeal();
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .take(300)
      .toList();
  if (lines.isEmpty) return result;

  for (final (rawKey, rawValue) in _pairs(lines)) {
    final key = _keyOf(rawKey);
    final value = rawValue.trim();
    if (key == null || value.isEmpty) continue;
    // Unità scritta nella chiave: «Energia (kcal)», «Sodio mg».
    final keyUnit = rawKey.toLowerCase();
    switch (key) {
      case _Key.name:
        result.name ??= _cleanText(value);
      case _Key.brands:
        result.brands ??= _cleanText(value);
      case _Key.barcode:
        final digits = value.replaceAll(RegExp(r'\D'), '');
        if (digits.isNotEmpty) result.barcode ??= digits;
      case _Key.energy:
      case _Key.kcal:
      case _Key.kj:
        final kcal = _numberWithUnit(value, 'kcal');
        final kj = _numberWithUnit(value, 'kj');
        if (kcal != null || kj != null) {
          result.kcal ??= kcal;
          result.kj ??= kj;
        } else {
          final n = _firstNumber(value);
          if (n == null) break;
          final isKj =
              key == _Key.kj ||
              (keyUnit.contains('kj') && !keyUnit.contains('kcal'));
          if (isKj) {
            result.kj ??= n;
          } else {
            result.kcal ??= n;
          }
        }
      case _Key.carbs:
        result.carbs ??= _grams(value);
      case _Key.fat:
        result.fat ??= _grams(value);
      case _Key.protein:
        result.protein ??= _grams(value);
      case _Key.fiber:
        result.fiber ??= _grams(value);
      case _Key.saturatedFat:
        result.saturatedFat ??= _grams(value);
      case _Key.sugars:
        result.sugars ??= _grams(value);
      case _Key.salt:
        // Sale = sodio × 2,5: 1 g di sale sono 400 mg di sodio.
        final g = _grams(value, unitHint: keyUnit);
        if (g != null) result.sodiumMg ??= g * 400;
      case _Key.sodium:
        result.sodiumMg ??= _amount(value, target: 'mg', unitHint: keyUnit);
      case _Key.calcium:
        result.calciumMg ??= _amount(value, target: 'mg', unitHint: keyUnit);
      case _Key.iron:
        result.ironMg ??= _amount(value, target: 'mg', unitHint: keyUnit);
      case _Key.potassium:
        result.potassiumMg ??= _amount(value, target: 'mg', unitHint: keyUnit);
      case _Key.magnesium:
        result.magnesiumMg ??= _amount(value, target: 'mg', unitHint: keyUnit);
      case _Key.vitaminD:
        result.vitaminDUg ??= _amount(value, target: 'µg', unitHint: keyUnit);
      case _Key.vitaminB12:
        result.vitaminB12Ug ??= _amount(value, target: 'µg', unitHint: keyUnit);
      case _Key.base:
      case _Key.serving:
      case _Key.package:
        // «Per 100 g | Per porzione (30 g)»: la quantità è nella chiave.
        final q =
            (RegExp(r'\d').hasMatch(rawKey) ? _quantity(rawKey) : null) ??
            _quantity(value);
        if (q == null) break;
        final (n, unit) = q;
        if (key == _Key.base) result.baseQuantity ??= n;
        if (key == _Key.serving) result.servingQuantity ??= n;
        if (key == _Key.package) result.packageQuantity ??= n;
        if (unit != null) result.quantityUnit ??= unit;
    }
  }

  // «Valori nutrizionali medi per 100 g» come titolo di una tabella.
  if (result.baseQuantity == null && !result.isEmpty) {
    final m = RegExp(
      '\\bper\\s+$_number\\s*(g|ml)\\b',
      caseSensitive: false,
    ).firstMatch(lines.join('\n'));
    if (m != null) {
      result.baseQuantity = _parseNumber(m.group(1)!);
      result.quantityUnit ??= m.group(2)!.toLowerCase();
    }
  }
  return result;
}

double? _grams(String value, {String unitHint = ''}) {
  final n = _firstNumber(value);
  if (n == null) return null;
  final mg =
      RegExp(r'\d\s*mg\b', caseSensitive: false).hasMatch(value) ||
      (!RegExp(r'\d\s*g\b').hasMatch(value) &&
          RegExp(r'\bmg\b').hasMatch(unitHint));
  return mg ? n / 1000 : n;
}

const _unitAlternatives = r'(mg|µg|μg|mcg|ug|g|ui|iu)';

/// Quanti mg vale un'unità; «ui» (unità internazionali) vale solo per la
/// vitamina D: 40 UI = 1 µg.
double? _unitToMg(String unit) => switch (unit.toLowerCase()) {
  'g' => 1000,
  'mg' => 1,
  'µg' || 'μg' || 'mcg' || 'ug' => 0.001,
  'ui' || 'iu' => 0.001 / 40,
  _ => null,
};

/// Una quantità di sodio, minerali o vitamine nell'unità del campo
/// ([target]: 'mg' o 'µg'). Senza unità nel valore vale quella scritta
/// nella chiave («Sodio (g)»), altrimenti quella del campo. Le percentuali
/// (% NRV delle etichette) non sono quantità e si saltano.
double? _amount(String value, {required String target, String unitHint = ''}) {
  double? n;
  String? unit;
  final withUnit = RegExp(
    '$_number\\s*$_unitAlternatives(?![a-z])',
    caseSensitive: false,
  ).firstMatch(value);
  if (withUnit != null) {
    n = _parseNumber(withUnit.group(1)!);
    unit = withUnit.group(2);
  } else {
    final bare = RegExp('$_number(?![\\d.,]*\\s*%)').firstMatch(value);
    if (bare == null) return null;
    n = _parseNumber(bare.group(1)!);
    unit = RegExp(
      '(?:^|[\\s(\\[])$_unitAlternatives(?:\$|[\\s)\\]])',
      caseSensitive: false,
    ).firstMatch(unitHint)?.group(1);
  }
  if (n == null) return null;
  final factor = _unitToMg(unit ?? target);
  if (factor == null) return null;
  final mg = n * factor;
  return target == 'mg' ? mg : mg * 1000;
}

/// Un numero per un campo del modulo: al massimo due decimali, col punto,
/// senza zeri inutili (97, 3.6, 0.25).
String formatPastedNumber(double v) {
  final rounded = (v * 100).round() / 100;
  if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
  return rounded
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// Il pulsante «Incolla dati» con la riga di spiegazione sotto.
class PasteMealButton extends StatelessWidget {
  final VoidCallback onPressed;

  const PasteMealButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          identifier: 'edit-meal-paste',
          child: OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.content_paste),
            label: Text(s.forkPasteMealButton),
          ),
        ),
        const SizedBox(height: 4),
        Text(s.forkPasteMealHint, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// La finestra per incollare o scrivere il testo, quando negli appunti non
/// c'è niente di riconoscibile. Restituisce null se l'utente annulla.
Future<PastedMeal?> showPasteMealDialog(
  BuildContext context, {
  String initialText = '',
}) => showDialog<PastedMeal>(
  context: context,
  builder: (_) => _PasteMealDialog(initialText: initialText),
);

class _PasteMealDialog extends StatefulWidget {
  final String initialText;

  const _PasteMealDialog({required this.initialText});

  @override
  State<_PasteMealDialog> createState() => _PasteMealDialogState();
}

class _PasteMealDialogState extends State<_PasteMealDialog> {
  late final _controller = TextEditingController(text: widget.initialText);
  bool _nothingFound = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _fill() {
    final pasted = parsePastedMeal(_controller.text);
    if (pasted.isEmpty) {
      setState(() => _nothingFound = true);
      return;
    }
    Navigator.of(context).pop(pasted);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(s.forkPasteMealDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.forkPasteMealDialogExample,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Semantics(
              identifier: 'edit-meal-paste-text',
              child: TextField(
                controller: _controller,
                minLines: 4,
                maxLines: 10,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: s.forkPasteMealDialogField,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                  errorText: _nothingFound ? s.forkPasteMealNothingFound : null,
                  errorMaxLines: 3,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _fill, child: Text(s.forkPasteMealFill)),
      ],
    );
  }
}
