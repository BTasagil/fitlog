import 'package:material_ui/material_ui.dart';

import '../today/today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = <Widget>[
    TodayScreen(),
    _Placeholder('Beslenme', 'Faz 2'),
    _Placeholder('Antrenman', 'Faz 4'),
    _Placeholder('Vücut', 'Faz 5'),
    _Placeholder('Ayarlar', 'Faz 7-8'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: _pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: 'Bugün'),
          NavigationDestination(icon: Icon(Icons.restaurant), label: 'Beslenme'),
          NavigationDestination(
            icon: Icon(Icons.fitness_center),
            label: 'Antrenman',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_weight),
            label: 'Vücut',
          ),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Ayarlar'),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title, this.phase);

  final String title;
  final String phase;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '$title\n($phase)',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}
