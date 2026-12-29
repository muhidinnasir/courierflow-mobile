import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/shift/presentation/shift_controller.dart';
import '../ui/theme.dart';
import 'providers.dart';
import 'router.dart';

class CourierFlowApp extends ConsumerWidget {
  const CourierFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(syncCoordinatorProvider)
      // Riverpod pauses providers that only hidden widgets use. The shift has
      // to keep its notification current from every tab.
      ..listen(shiftProvider, (_, _) {});
    return MaterialApp.router(
      title: 'CourierFlow',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
