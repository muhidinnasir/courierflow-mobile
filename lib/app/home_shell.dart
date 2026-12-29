import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';

/// The bottom navigation. Only operations staff get the assistant.
class HomeShell extends ConsumerWidget {
  const HomeShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserProvider)?.role;
    final waiting = ref.watch(queueProvider).value?.length ?? 0;
    // Branch numbers follow the order of the branches in the router.
    final destinations = <(int, NavigationDestination)>[
      (
        0,
        const NavigationDestination(
          icon: Icon(Icons.local_shipping_outlined),
          label: 'Shipments',
        ),
      ),
      (
        1,
        const NavigationDestination(icon: Icon(Icons.search), label: 'Track'),
      ),
      if (role?.isOperations ?? false)
        (
          2,
          const NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            label: 'Assistant',
          ),
        ),
      (
        3,
        NavigationDestination(
          icon: Badge.count(
            count: waiting,
            isLabelVisible: waiting > 0,
            child: const Icon(Icons.person_outline),
          ),
          label: 'Account',
        ),
      ),
    ];
    final selected = destinations.indexWhere(
      (destination) => destination.$1 == shell.currentIndex,
    );
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected == -1 ? 0 : selected,
        onDestinationSelected: (index) {
          final branch = destinations[index].$1;
          shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
        },
        destinations: [for (final destination in destinations) destination.$2],
      ),
    );
  }
}
