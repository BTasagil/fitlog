import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../data/db/database.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';
import 'food_form.dart';
import 'food_picker.dart';

class FoodLibraryScreen extends ConsumerStatefulWidget {
  const FoodLibraryScreen({super.key});

  @override
  ConsumerState<FoodLibraryScreen> createState() => _FoodLibraryScreenState();
}

class _FoodLibraryScreenState extends ConsumerState<FoodLibraryScreen> {
  String _query = '';

  Future<void> _edit([Food? f]) async {
    final r = await showFoodForm(context, existing: f);
    if (r == null || !mounted) return;
    await ref.read(dbProvider).foodsDao.saveFood(r.food);
  }

  Future<void> _delete(Food f) async {
    final ok = await confirmDialog(
      context,
      '"${f.name}" silinsin mi?',
      message: 'Geçmiş öğünler etkilenmez (değerler kayıt anında kopyalandı).',
      ok: 'Sil',
    );
    if (ok && mounted) await ref.read(dbProvider).foodsDao.deleteFood(f.id);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(foodsProvider).value ?? const <Food>[];
    final list = _query.trim().isEmpty
        ? all
        : all.where((f) => matchesQuery(f.name, _query)).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Yemek kütüphanesi (${all.length})')),
      floatingActionButton: FloatingActionButton(
        onPressed: _edit,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Ara',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final f in list)
                  ListTile(
                    title: Text(f.name),
                    subtitle: Text(foodSubtitle(f)),
                    onTap: () => _edit(f),
                    onLongPress: () => _delete(f),
                    trailing: IconButton(
                      icon: Icon(f.isFavorite ? Icons.star : Icons.star_border),
                      onPressed: () => ref
                          .read(dbProvider)
                          .foodsDao
                          .setFavorite(f.id, !f.isFavorite),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
