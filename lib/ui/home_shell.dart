import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/antro_repository.dart';
import 'bulky_screen.dart';
import 'dashboard_screen.dart';
import 'quick_calc_screen.dart';
import 'references_screen.dart';

/// Kerangka navigasi utama AntroPedia dengan top bar bersih ala web SaaS medis.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AntroRepository>();
    final session = repo.session;
    final cs = Theme.of(context).colorScheme;
    final isWide = MediaQuery.of(context).size.width >= 760;

    final pages = [
      DashboardScreen(
        onOpenQuickCalc: () => setState(() => _index = 1),
        onOpenBulky: () => setState(() => _index = 2),
      ),
      QuickCalcScreen(
        onSavedOpenPatient: () => setState(() => _index = 0),
      ),
      const BulkyScreen(),
      const ReferencesScreen(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.monitor_weight_outlined, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Text(
              'AntroPedia',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: cs.primary,
              ),
            ),
            if (isWide && session != null) ...[
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${session.institutionName} • ${session.planLabel}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.teal.shade900,
                  ),
                ),
              ),
            ],
            if (isWide) ...[
              const Spacer(),
              _navBtn(0, 'Dashboard', Icons.dashboard_outlined),
              _navBtn(1, 'Hitung Cepat', Icons.bolt),
              _navBtn(2, 'Bulky (Excel)', Icons.table_chart_outlined),
              _navBtn(3, 'Referensi', Icons.menu_book_outlined),
            ],
          ],
        ),
        actions: [
          if (session != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: OutlinedButton.icon(
                onPressed: () => repo.logout(),
                icon: const Icon(Icons.logout, size: 16),
                label: Text(isWide ? 'Keluar (${session.username})' : 'Keluar'),
              ),
            ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bolt),
                  label: 'Cepat',
                ),
                NavigationDestination(
                  icon: Icon(Icons.table_chart_outlined),
                  label: 'Bulky',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  label: 'Referensi',
                ),
              ],
            ),
    );
  }

  Widget _navBtn(int idx, String label, IconData icon) {
    final selected = _index == idx;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextButton.icon(
        onPressed: () => setState(() => _index = idx),
        style: TextButton.styleFrom(
          backgroundColor: selected ? cs.primary.withValues(alpha: 0.1) : null,
          foregroundColor: selected ? cs.primary : Colors.blueGrey.shade700,
        ),
        icon: Icon(icon, size: 17),
        label: Text(
          label,
          style: TextStyle(fontWeight: selected ? FontWeight.bold : FontWeight.w500),
        ),
      ),
    );
  }
}
