import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Failures are handled where they happen. Riverpod's own retry would repeat
  // requests behind the back of the sync engine.
  final container = ProviderContainer(retry: (_, _) => null);
  await container.read(sessionStoreProvider).restore();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CourierFlowApp(),
    ),
  );
}
