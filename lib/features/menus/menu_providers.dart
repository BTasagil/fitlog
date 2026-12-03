import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/menu_repository.dart';
import '../../domain/menu_models.dart';

final menuRepositoryProvider = Provider<MenuRepository>((ref) {
  return MenuRepository();
});

final menuPayloadProvider = FutureProvider<MenuPayload>((ref) async {
  final repo = ref.read(menuRepositoryProvider);
  return repo.fetchMenus();
});