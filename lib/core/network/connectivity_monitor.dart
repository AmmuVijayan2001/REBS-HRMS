import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports network-interface changes. A reachable interface does not guarantee
/// internet access; the API request itself is the final connectivity check.
class ConnectivityMonitor {
  ConnectivityMonitor({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_hasNetworkInterface).distinct();

  Future<bool> isOnline() async =>
      _hasNetworkInterface(await _connectivity.checkConnectivity());

  bool _hasNetworkInterface(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
