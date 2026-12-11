import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/repository.dart';
import 'parent_home.dart';
import 'alerts.dart';
import 'children.dart';

class ParentShell extends StatefulWidget {
  final int initial;
  const ParentShell({super.key, this.initial = 0});
  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
  final sim = repo.liveTrip();
  late int i = widget.initial;
  @override
  void dispose() {
    sim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [ParentHome(sim: sim), const AlertsScreen(), const ChildrenScreen()];
    return Scaffold(
      body: SafeArea(child: pages[i]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.notifications_none_rounded), selectedIcon: Icon(Icons.notifications_rounded), label: 'التنبيهات'),
          NavigationDestination(icon: Icon(Icons.child_care_outlined), selectedIcon: Icon(Icons.child_care_rounded), label: 'الأبناء'),
        ],
      ),
    );
  }
}
