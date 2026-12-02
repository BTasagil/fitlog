import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../core/time.dart';
import '../../data/backup.dart';
import '../../data/db/daos/settings_dao.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editTarget(
    BuildContext context,
    WidgetRef ref,
    String key,
    String title,
    String? current,
  ) async {
    final v = await askNumber(
      context,
      title,
      initial: current == null ? null : parseNum(current),
      hint: '0 = hedefi kaldır',
    );
    if (v == null) return;
    await ref
        .read(dbProvider)
        .settingsDao
        .setValue(key, v <= 0 ? null : fmtNum(v));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kcal = ref.watch(settingProvider(SettingKeys.targetKcal)).value;
    final protein = ref.watch(settingProvider(SettingKeys.targetProtein)).value;

    return ListView(
      children: [
        const ListTile(title: Text('Hedefler')),
        ListTile(
          leading: const Icon(Icons.local_fire_department_outlined),
          title: const Text('Günlük kalori'),
          subtitle: Text(kcal == null ? 'Ayarlanmadı' : '$kcal kcal'),
          onTap: () => _editTarget(
            context,
            ref,
            SettingKeys.targetKcal,
            'Günlük kalori hedefi (kcal)',
            kcal,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.egg_outlined),
          title: const Text('Günlük protein'),
          subtitle: Text(protein == null ? 'Ayarlanmadı' : '$protein g'),
          onTap: () => _editTarget(
            context,
            ref,
            SettingKeys.targetProtein,
            'Günlük protein hedefi (g)',
            protein,
          ),
        ),
        const Divider(),
        const ListTile(title: Text('Veri')),
        ListTile(
          leading: const Icon(Icons.ios_share),
          title: const Text('JSON yedeğini paylaş'),
          subtitle: const Text('Tüm veriler tek dosya. Drive\'a kaydetmen yeterli.'),
          onTap: () async {
            try {
              await shareBackup(ref.read(dbProvider));
            } catch (e) {
              if (context.mounted) toast(context, 'Yedek alınamadı: $e');
            }
          },
        ),
        const Divider(),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('Gün başlangıcı'),
          subtitle: Text(
            'Gün $kDefaultRolloverHour:00\'te başlar; gece yarısından sonraki '
            'atıştırmalar önceki güne yazılır.',
          ),
        ),
      ],
    );
  }
}
