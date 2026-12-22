import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "../../core/state/app_state.dart";
import "../dashboard/dashboard_screen.dart";
import "../inventory/products_screen.dart";
import "../more/more_screen.dart";
import "../pos/pos_screen.dart";

/// Main shell: bottom navigation Dashboard · POS · Inventory · More.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _titles = ["Dashboard", "Point of Sale", "Inventory", "More"];

  @override
  Widget build(BuildContext context) {
    final businessName =
        context.watch<AppState>().currentBusiness?.name ?? "";

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_titles[_index],
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            if (businessName.isNotEmpty)
              Text(businessName,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w400)),
          ],
        ),
      ),
      body: IndexedStack(
        index: _index,
        children: const [
          DashboardScreen(),
          PosScreen(),
          ProductsScreen(),
          MoreScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: "Dashboard",
          ),
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: "POS",
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: "Inventory",
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz),
            label: "More",
          ),
        ],
      ),
    );
  }
}
