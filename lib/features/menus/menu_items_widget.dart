import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/daos/meals_dao.dart';
import '../../data/providers.dart';
import '../../domain/menu_models.dart';
import '../../domain/menu_nutrition_estimator.dart';

class MenuDayPicker extends ConsumerStatefulWidget {
  const MenuDayPicker({
    super.key,
    required this.day,
    this.compact = false,
  });

  final MenuDay day;
  final bool compact;

  @override
  ConsumerState<MenuDayPicker> createState() => _MenuDayPickerState();
}

class _MenuDayPickerState extends ConsumerState<MenuDayPicker> {
  final Map<String, double> _quantities = {};
  final Map<String, _ItemMeta> _meta = {};
  bool _saving = false;

  @override
  void didUpdateWidget(covariant MenuDayPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day.date != widget.day.date ||
        oldWidget.day.source != widget.day.source) {
      _quantities.clear();
      _meta.clear();
    }
  }

  void _step(String key, _ItemMeta meta, {required bool increment}) {
    final next = stepMenuQuantity(_quantities[key] ?? 0.0, increment: increment);
    setState(() {
      if (next <= 0) {
        _quantities.remove(key);
      } else {
        _quantities[key] = next;
        _meta[key] = meta;
      }
    });
  }

  Future<void> _save() async {
    if (_quantities.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final items = <MealItemInput>[
        for (final entry in _quantities.entries)
          if (_meta[entry.key] != null && entry.value > 0)
            MealItemInput(
              name: _meta[entry.key]!.name,
              servings: entry.value,
              kcal: _meta[entry.key]!.nutrition.kcal.toDouble(),
              protein: _meta[entry.key]!.nutrition.protein,
              carbs: _meta[entry.key]!.nutrition.carbs,
              fat: _meta[entry.key]!.nutrition.fat,
            ),
      ];

      final d = DateTime.parse(widget.day.date);
      final now = DateTime.now();
      final eatenAt = DateTime(d.year, d.month, d.day, now.hour, now.minute);
      final label =
          widget.day.source == 'iyte_lunch' ? 'İYTE Öğle' : 'KYK Akşam';

      await ref.read(dbProvider).mealsDao.logMeal(
            eatenAt: eatenAt,
            tzOffsetMin: eatenAt.timeZoneOffset.inMinutes,
            items: items,
            label: label,
            menuSource: widget.day.source,
          );
      await ref.read(dbProvider).mealsDao.logMeal(
            eatenAt: eatenAt,
            tzOffsetMin: eatenAt.timeZoneOffset.inMinutes,
            items: items,
            label: label,
            menuSource: widget.day.source,
          );

      await ref.read(waterRepositoryProvider).addWater(
            400,
            at: eatenAt,
            tzOffsetMin: eatenAt.timeZoneOffset.inMinutes,
          );

      if (!mounted) return;
      setState(() {
        _quantities.clear();
        _meta.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$label (${items.length} kalem) öğüne eklendi · +400 ml su',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaydedilemedi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final items = normalizeMenuItems(day);

    var selectedKcal = 0;
    var selectedProtein = 0.0;
    _quantities.forEach((k, qty) {
      final n = _meta[k]?.nutrition;
      if (n != null) {
        selectedKcal += (n.kcal * qty).round();
        selectedProtein += n.protein * qty;
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(height: widget.compact ? 4 : 6),
          _buildGroup(items[i], '${day.date}_${day.source}_$i'),
        ],
        if (_quantities.isNotEmpty) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(
              'Öğüne Ekle (${_quantities.length} kalem · ~$selectedKcal kcal · ~${selectedProtein.round()}g P)',
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGroup(MenuItem item, String prefix) {
    final rows = <Widget>[];
    if (item.type == 'choice') {
      for (var i = 0; i < item.options.length; i++) {
        final opt = item.options[i];
        if (opt.type == 'combo') {
          for (var j = 0; j < opt.parts.length; j++) {
            rows.add(_buildRow('${prefix}_o${i}_p$j', opt.parts[j], null));
          }
        } else {
          rows.add(_buildRow('${prefix}_o$i', opt.name ?? '', opt.kcal));
        }
      }
    } else if (item.type == 'combo') {
      for (var i = 0; i < item.parts.length; i++) {
        rows.add(_buildRow('${prefix}_p$i', item.parts[i], null));
      }
    } else {
      rows.add(_buildRow('${prefix}_s', item.name ?? '', item.kcal));
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _buildRow(String key, String name, int? officialKcal) {
    final nutrition = estimateDishNutrition(name, officialKcal: officialKcal);
    final qty = _quantities[key] ?? 0.0;
    final selected = qty > 0;
    final multiplier = selected ? qty : 1.0;

    final shownKcal = (nutrition.kcal * multiplier).round();
    final shownProtein = (nutrition.protein * multiplier).round();
    final kcalPrefix = nutrition.isEstimatedKcal ? '~' : '';

    final qtyText = qty == qty.roundToDouble()
        ? qty.toInt().toString()
        : qty.toStringAsFixed(1);

    final level = dishProteinLevel(nutrition.protein);
    final dotColor = proteinColorForLevel(level);
    final meta = _ItemMeta(name: name, nutrition: nutrition);

    return ListTile(
      dense: true,
      visualDensity: widget.compact ? VisualDensity.compact : null,
      leading: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: dotColor,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF94A3B8), width: 1),
        ),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        '$kcalPrefix$shownKcal kcal · ~${shownProtein}g P'
        '${selected ? '' : ' / porsiyon'}',
        style: TextStyle(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).textTheme.bodySmall?.color,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _step(key, meta, increment: false),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            SizedBox(
              width: 30,
              child: Text(
                qtyText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _step(key, meta, increment: true),
            icon: Icon(
              selected ? Icons.add_circle : Icons.add_circle_outline,
              color: selected ? Theme.of(context).colorScheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemMeta {
  const _ItemMeta({required this.name, required this.nutrition});
  final String name;
  final DishNutrition nutrition;
}