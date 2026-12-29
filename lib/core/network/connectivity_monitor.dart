import 'package:connectivity_plus/connectivity_plus.dart';

/// Says when it is worth trying the network again.
///
/// An active interface does not prove the server can be reached, so this only
/// triggers a sync. Whether the app is offline is decided by real requests.
abstract interface class ConnectivityMonitor {
  Stream<void> get onReconnected;
}

class PlatformConnectivityMonitor implements ConnectivityMonitor {
  const PlatformConnectivityMonitor();

  @override
  Stream<void> get onReconnected => Connectivity().onConnectivityChanged.where(
    (results) => results.any((result) => result != ConnectivityResult.none),
  );
}

class SilentConnectivityMonitor implements ConnectivityMonitor {
  const SilentConnectivityMonitor();

  @override
  Stream<void> get onReconnected => const Stream.empty();
}
