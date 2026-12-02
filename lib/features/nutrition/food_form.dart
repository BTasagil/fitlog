import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/db/database.dart';

class FoodFormResult {
  const FoodFormResult(this.food, {required this.saveToLibrary});

  final FoodsCompanion food;
  final bool saveToLibrary;

  MealItemInput toInput({int? foodId, double servings = 1}) => MealItemInput(
        name: food.name.value,
        foodId: foodId,
        servings: servings,
        kcal: food.kcal.value,
        protein: food.protein.value,
        carbs: food.carbs.value,
        fat: food.fat.value,
      );
}

/// quick = öğün içinden hızlı ekleme (kütüphaneye kaydetmek isteğe bağlı).
Future<FoodFormResult?> showFoodForm(
  BuildContext context, {
  Food? existing,
  bool quick = false,
  String initialName = '',
}) {
  return showDialog<FoodFormResult>(
    context: context,
    builder: (_) => _FoodForm(
      existing: existing,
      quick: quick,
      initialName: initialName,
    ),
  );
}

class _FoodForm extends StatefulWidget {
  const _FoodForm({
    required this.existing,
    required this.quick,
    required this.initialName,
  });

  final Food? existing;
  final bool quick;
  final String initialName;

  @override
  State<_FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends State<_FoodForm> {
  late final Food? e = widget.existing;
  late final _name = TextEditingController(text: e?.name ?? widget.initialName);
  late final _serving =
      TextEditingController(text: e?.servingLabel ?? '1 porsiyon');
  late final _grams = TextEditingController(text: _num(e?.servingGrams));
  late final _kcal = TextEditingController(text: _num(e?.kcal));
  late final _p = TextEditingController(text: _num(e?.protein));
  late final _c = TextEditingController(text: _num(e?.carbs));
  late final _f = TextEditingController(text: _num(e?.fat));
  late bool _fav = e?.isFavorite ?? false;
  bool _save = false;
  String? _error;

  static String _num(double? v) =>
      v == null || v == 0 ? '' : fmtNum(v, digits: 1);

  @override
  void dispose() {
    for (final c in [_name, _serving, _grams, _kcal, _p, _c, _f]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'İsim gerekli');
      return;
    }
    final p = parseNum(_p.text) ?? 0;
    final c = parseNum(_c.text) ?? 0;
    final f = parseNum(_f.text) ?? 0;
    // Atwater: protein/karb 4, yağ 9 kcal/g
    final kcal = parseNum(_kcal.text) ?? (4 * p + 4 * c + 9 * f);
    final serving = _serving.text.trim();

    final food = FoodsCompanion(
      id: e == null ? const Value.absent() : Value(e!.id),
      name: Value(name),
      servingLabel: Value(serving.isEmpty ? '1 porsiyon' : serving),
      servingGrams: Value(parseNum(_grams.text)),
      kcal: Value(kcal),
      protein: Value(p),
      carbs: Value(c),
      fat: Value(f),
      isFavorite: Value(_fav),
    );
    Navigator.pop(
      context,
      FoodFormResult(food, saveToLibrary: !widget.quick || _save),
    );
  }

  Widget _numField(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final title = widget.quick
        ? 'Hızlı ekle'
        : (e == null ? 'Yeni yemek' : 'Yemeği düzenle');

    return AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: e == null && widget.initialName.isEmpty,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'İsim', errorText: _error),
          ),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _serving,
                  decoration: const InputDecoration(labelText: 'Servis'),
                ),
              ),
              const SizedBox(width: 12),
              _numField(_grams, 'Gram'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '1 servis için değerler',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Row(
            children: [
              _numField(_kcal, 'kcal'),
              const SizedBox(width: 8),
              _numField(_p, 'Protein'),
            ],
          ),
          Row(
            children: [
              _numField(_c, 'Karb'),
              const SizedBox(width: 8),
              _numField(_f, 'Yağ'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'kcal boşsa makrolardan hesaplanır (4/4/9).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (widget.quick)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _save,
              onChanged: (v) => setState(() => _save = v ?? false),
              title: const Text('Kütüphaneye de kaydet'),
            )
          else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _fav,
              onChanged: (v) => setState(() => _fav = v),
              title: const Text('Favori'),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Kaydet')),
      ],
    );
  }
}
