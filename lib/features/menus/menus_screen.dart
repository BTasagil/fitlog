import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/menu_models.dart';
import '../../domain/menu_nutrition_estimator.dart';
import 'menu_items_widget.dart';
import 'menu_providers.dart';

class MenusScreen extends ConsumerStatefulWidget {
  const MenusScreen({super.key});

  @override
  ConsumerState<MenusScreen> createState() => _MenusScreenState();
}

class _MenusScreenState extends ConsumerState<MenusScreen> {
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  String _filterMode = 'all'; // 'all' | 'iyte_lunch' | 'kyk_izmir_dinner'

  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  String _monthTitle(DateTime d) {
    const months = [
      '', 'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
      'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
    ];
    return '${months[d.month]} ${d.year}';
  }

  String _dayTitle(DateTime d) {
    const months = [
      '', 'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
      'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
    ];
    const days = ['', 'Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    return '${d.day} ${months[d.month]} ${days[d.weekday]}';
  }

  Future<void> _refresh() async {
    await ref.read(menuRepositoryProvider).fetchMenus(forceRefresh: true);
    ref.invalidate(menuPayloadProvider);
  }

  @override
  Widget build(BuildContext context) {
    final asyncMenu = ref.watch(menuPayloadProvider);
    final isAll = _filterMode == 'all';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yemekhane Takvimi'),
        actions: [
          IconButton(
            tooltip: 'Menüleri Yenile',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: asyncMenu.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off, size: 40),
                const SizedBox(height: 12),
                Text('Menü yüklenemedi:\n$err', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: _refresh,
                  child: const Text('Tekrar Dene'),
                ),
              ],
            ),
          ),
        ),
        data: (payload) {
          final proteinByDate = <String, double>{};
          final iyteByDate = <String, MenuDay>{};
          final kykByDate = <String, MenuDay>{};

          for (final d in payload.days) {
            if (normalizeMenuItems(d).isEmpty) continue;
            if (d.source == 'iyte_lunch') iyteByDate[d.date] = d;
            if (d.source == 'kyk_izmir_dinner') kykByDate[d.date] = d;

            if (isAll || d.source == _filterMode) {
              final t = menuDayTotals(d);
              proteinByDate[d.date] = (proteinByDate[d.date] ?? 0) + t.protein;
            }
          }

          final selectedKey = _isoDate(_selectedDate);
          final iyteDay = iyteByDate[selectedKey];
          final kykDay = kykByDate[selectedKey];
          final shownProtein = proteinByDate[selectedKey];

          final visibleDays = <MenuDay>[
            if ((isAll || _filterMode == 'iyte_lunch') && iyteDay != null)
              iyteDay,
            if ((isAll || _filterMode == 'kyk_izmir_dinner') && kykDay != null)
              kykDay,
          ];

          final filterCaption = switch (_filterMode) {
            'iyte_lunch' => 'Renkler sadece İYTE Öğle proteinine göredir',
            'kyk_izmir_dinner' => 'Renkler sadece KYK Akşam proteinine göredir',
            _ => 'Renkler günün toplam proteinine (İYTE + KYK) göredir',
          };

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            children: [
              // Ay başlığı
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() {
                      _visibleMonth = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month - 1,
                      );
                    }),
                  ),
                  Text(
                    _monthTitle(_visibleMonth),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() {
                      _visibleMonth = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month + 1,
                      );
                    }),
                  ),
                ],
              ),

              // Haftanın günleri
              Row(
                children: [
                  for (final w in ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'])
                    Expanded(
                      child: Center(
                        child: Text(
                          w,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),

              // Takvim ızgarası
              _buildCalendarGrid(proteinByDate, isAll: isAll),
              const SizedBox(height: 10),

              // 5 kademeli renk skalası açıklaması
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isAll ? '<35g P' : '<18g P',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(width: 8),
                  for (var lvl = 1; lvl <= 5; lvl++)
                    Container(
                      width: 18,
                      height: 12,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: proteinColorForLevel(lvl),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: const Color(0xFF94A3B8),
                          width: 0.7,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    isAll ? '80g+ P' : '42g+ P',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  filterCaption,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),

              const Divider(height: 24),

              // Seçili gün başlığı
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _dayTitle(_selectedDate),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (shownProtein != null)
                    Text(
                      '${isAll ? 'Toplam' : 'Öğün'} ~${shownProtein.round()}g P',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Üst satır: Hepsini Göster
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  emptySelectionAllowed: true,
                  segments: const [
                    ButtonSegment(
                      value: 'all',
                      label: Text('Hepsini Göster'),
                      icon: Icon(Icons.layers_outlined),
                    ),
                  ],
                  selected: isAll ? const {'all'} : const {},
                  onSelectionChanged: (_) =>
                      setState(() => _filterMode = 'all'),
                ),
              ),
              const SizedBox(height: 6),

              // Alt satır: İYTE Öğle | KYK Akşam
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  emptySelectionAllowed: true,
                  segments: const [
                    ButtonSegment(
                      value: 'iyte_lunch',
                      label: Text('İYTE Öğle'),
                      icon: Icon(Icons.school_outlined),
                    ),
                    ButtonSegment(
                      value: 'kyk_izmir_dinner',
                      label: Text('KYK Akşam'),
                      icon: Icon(Icons.dinner_dining_outlined),
                    ),
                  ],
                  selected: isAll ? const {} : {_filterMode},
                  onSelectionChanged: (s) => setState(
                    () => _filterMode = s.isEmpty ? 'all' : s.first,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (visibleDays.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('Bu seçim için menü yok.')),
                )
              else
                for (var i = 0; i < visibleDays.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  _buildMealSection(visibleDays[i]),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildMealSection(MenuDay day) {
    final totals = menuDayTotals(day);
    final isIyte = day.source == 'iyte_lunch';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isIyte ? 'İYTE Öğle' : 'KYK Akşam',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                '~${totals.kcal} kcal · ~${totals.protein.round()}g P',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        MenuDayPicker(day: day),
      ],
    );
  }

  Widget _buildCalendarGrid(
    Map<String, double> proteinByDate, {
    required bool isAll,
  }) {
    final firstDay = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leadingEmpty = firstDay.weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;
    final selectedKey = _isoDate(_selectedDate);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        if (index < leadingEmpty) return const SizedBox.shrink();
        final dayNum = index - leadingEmpty + 1;
        final date = DateTime(_visibleMonth.year, _visibleMonth.month, dayNum);
        final key = _isoDate(date);
        final totalP = proteinByDate[key];
        final isSelected = key == selectedKey;

        final hasData = totalP != null;
        final level = hasData
            ? (isAll
                ? dailyTotalProteinLevel(totalP)
                : singleMealProteinLevel(totalP))
            : 0;
        final bgColor = hasData
            ? proteinColorForLevel(level)
            : Theme.of(context).colorScheme.surfaceContainerLowest;
        final fgColor = hasData
            ? proteinTextColorForLevel(level)
            : Theme.of(context).disabledColor;

        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _selectedDate = date),
          child: Container(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : const Color(0xFFCBD5E1),
                width: isSelected ? 2.5 : 0.8,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNum',
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                if (hasData)
                  Text(
                    '${totalP.round()}g',
                    style: TextStyle(
                      color: fgColor.withValues(alpha: 0.85),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}