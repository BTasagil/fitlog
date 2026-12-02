import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';
import 'meal_editor_screen.dart';

class TemplatesScreen extends ConsumerWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(templatesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Şablonlar')),
      body: list.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Şablon yok. Öğün düzenlerken yer imi ikonuna ya da öğün '
                  'kartındaki menüden "Şablon olarak kaydet"e bas.',
                ),
              ),
            )
          : ListView(
              children: [
                for (final t in list)
                  ListTile(
                    title: Text(t.template.name),
                    subtitle: Text(
                      '${t.items.map((i) => i.name).join(', ')}\n'
                      '${fmtNum(t.kcal)} kcal · ${fmtNum(t.protein)} g P',
                    ),
                    isThreeLine: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MealEditorScreen(
                          initialItems: t.toInputs(),
                          initialLabel: t.template.label,
                        ),
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await confirmDialog(
                          context,
                          '"${t.template.name}" silinsin mi?',
                          ok: 'Sil',
                        );
                        if (ok) {
                          await ref
                              .read(dbProvider)
                              .templatesDao
                              .deleteTemplate(t.template.id);
                        }
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
