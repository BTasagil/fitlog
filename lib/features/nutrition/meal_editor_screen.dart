import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../core/time.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/db/daos/templates_dao.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';
import 'food_form.dart';
import 'food_picker.dart';

class MealEditorScreen extends ConsumerStatefulWidget {
  const MealEditorScreen({
    super.key,
    this.existing,
    this.initialTime,
    this.initialItems = const [],
    this.initialLabel,
  });

  final MealWithItems? existing;
  final DateTime? initialTime;
  final List<MealItemInput> initialItems;
  final String? initialLabel;

  @override
  ConsumerState<MealEditorScreen> createState() => _MealEditorScreenState();
}

class _MealEditorScreenState extends ConsumerState<MealEditorScreen> {
  late DateTime _at;
  String? _label;
  late List<MealItemInput> _items;
  bool _labelTouched = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _at = ex.meal.eatenAt.toLocal();
      _label = ex.meal.label;
      _items = ex.items.map(MealItemInput.fromItem).toList();
      _labelTouched = true;
    } else {
      _at = (widget.initialTime ?? DateTime.now()).toLocal();
      _items = [...widget.initialItems];
      _label = widget.initialLabel ?? suggestLabel(_at.hour);
      _labelTouched = widget.initialLabel != null;
    }
  }

  Widget _24h(BuildContext ctx, Widget? child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      );

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
      builder: _24h,
    );
    if (t == null || !mounted) return;
    setState(() {
      _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute);
      if (!_labelTouched) _label = suggestLabel(t.hour);
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
  }

  void _add(Iterable<MealItemInput> items) =>
      setState(() => _items.addAll(items));

  Future<void> _fromLibrary() async {
    final it = await pickFood(context);
    if (it != null && mounted) _add([it]);
  }

  Future<void> _quickAdd() async {
    final r = await showFoodForm(context, quick: true);
    if (r == null || !mounted) return;
    int? foodId;
    if (r.saveToLibrary) {
      foodId = await ref.read(dbProvider).foodsDao.saveFood(r.food);
    }
    if (mounted) _add([r.toInput(foodId: foodId)]);
  }

  Future<void> _fromTemplate() async {
    final t = await showModalBottomSheet<TemplateWithItems>(
      context: context,
      builder: (_) => const _TemplateSheet(),
    );
    if (t == null || !mounted) return;
    _add(t.toInputs());
    if (!_labelTouched && t.template.label != null) {
      setState(() => _label = t.template.label);
    }
  }

  Future<void> _editServings(int i) async {
    final s = await askNumber(
      context,
      '${_items[i].name}: servis',
      initial: _items[i].servings,
    );
    if (s == null || s <= 0 || !mounted) return;
    setState(() => _items[i] = _items[i].copyWith(servings: s));
  }

  void _step(int i, double delta) {
    final s = _items[i].servings + delta;
    if (s <= 0) return;
    setState(() => _items[i] = _items[i].copyWith(servings: s));
  }

  Future<void> _saveAsTemplate() async {
    final name = await askText(
      context,
      'Şablon adı',
      initial: _label ?? '',
      hint: 'ör. Standart kahvaltı',
    );
    if (name == null || !mounted) return;
    await ref.read(dbProvider).templatesDao.saveTemplate(
          name: name,
          label: _label,
          items: _items,
        );
    if (mounted) toast(context, 'Şablon kaydedildi');
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, 'Öğün silinsin mi?', ok: 'Sil');
    if (!ok || !mounted) return;
    await ref.read(dbProvider).mealsDao.deleteMeal(widget.existing!.meal.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_items.isEmpty) {
      toast(context, 'En az bir kalem ekle');
      return;
    }
    setState(() => _saving = true);
    final dao = ref.read(dbProvider).mealsDao;
    final tz = _at.timeZoneOffset.inMinutes;
    final ex = widget.existing;
    if (ex != null) {
      await dao.updateMeal(
        id: ex.meal.id,
        eatenAt: _at,
        tzOffsetMin: tz,
        items: _items,
        label: _label,
        note: ex.meal.note,
      );
    } else {
      await dao.logMeal(
        eatenAt: _at,
        tzOffsetMin: tz,
        items: _items,
        label: _label,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    double sum(double Function(MealItemInput) f) =>
        _items.fold(0.0, (a, i) => a + f(i) * i.servings);
    final tz = _at.timeZoneOffset.inMinutes;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Öğün ekle' : 'Öğünü düzenle'),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              tooltip: 'Şablon olarak kaydet',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: _saveAsTemplate,
            ),
          if (widget.existing != null)
            IconButton(
              tooltip: 'Sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            children: [
              ActionChip(
                avatar: const Icon(Icons.schedule),
                label: Text(hhmm(_at, tz), style: text.titleMedium),
                onPressed: _pickTime,
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: const Icon(Icons.event),
                label: Text(prettyDate(ymd(_at))),
                onPressed: _pickDate,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final l in kMealLabels)
                ChoiceChip(
                  label: Text(l),
                  selected: _label == l,
                  onSelected: (sel) => setState(() {
                    _label = sel ? l : null;
                    _labelTouched = true;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _fromLibrary,
                icon: const Icon(Icons.search),
                label: const Text('Kütüphane'),
              ),
              FilledButton.tonalIcon(
                onPressed: _quickAdd,
                icon: const Icon(Icons.bolt),
                label: const Text('Hızlı ekle'),
              ),
              FilledButton.tonalIcon(
                onPressed: _fromTemplate,
                icon: const Icon(Icons.bookmarks_outlined),
                label: const Text('Şablon'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _items.length; i++)
            Dismissible(
              key: ObjectKey(_items[i]),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                color: Theme.of(context).colorScheme.errorContainer,
                child: const Icon(Icons.delete),
              ),
              onDismissed: (_) => setState(() => _items.removeAt(i)),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_items[i].name),
                subtitle: Text(
                  '${fmtNum(_items[i].servings, digits: 2)} × · '
                  '${fmtNum(_items[i].totalKcal)} kcal · '
                  '${fmtNum(_items[i].totalProtein, digits: 1)} g P',
                ),
                onTap: () => _editServings(i),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () => _step(i, -0.5),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () => _step(i, 0.5),
                    ),
                  ],
                ),
              ),
            ),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Henüz kalem yok. Yukarıdan ekle.'),
            ),
          const Divider(),
          Text(
            'Toplam: ${fmtNum(sum((i) => i.kcal))} kcal · '
            'P ${fmtNum(sum((i) => i.protein))} g · '
            'K ${fmtNum(sum((i) => i.carbs))} g · '
            'Y ${fmtNum(sum((i) => i.fat))} g',
            style: text.titleSmall,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.check),
        label: const Text('Kaydet'),
      ),
    );
  }
}

class _TemplateSheet extends ConsumerWidget {
  const _TemplateSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(templatesProvider).value ?? const [];
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Şablon yok. Bir öğünü düzenlerken üstteki yer imi '
          'ikonuyla şablon olarak kaydedebilirsin.',
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      children: [
        for (final t in list)
          ListTile(
            title: Text(t.template.name),
            subtitle: Text(
              '${t.items.length} kalem · ${fmtNum(t.kcal)} kcal · '
              '${fmtNum(t.protein)} g P',
            ),
            onTap: () => Navigator.pop(context, t),
          ),
      ],
    );
  }
}
