import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';

/// Displays a sleek floating offline banner when the device loses network
/// connectivity so users know why live data or writes may be delayed.
class ConnectivityBanner extends StatefulWidget {
  const ConnectivityBanner({super.key});

  @override
  State<ConnectivityBanner> createState() => _ConnectivityBannerState();
}

class _ConnectivityBannerState extends State<ConnectivityBanner> {
  late final Stream<List<ConnectivityResult>> _connectivityStream =
      Connectivity().onConnectivityChanged;
  bool _initialOffline = false;

  @override
  void initState() {
    super.initState();
    _checkInitial();
  }

  Future<void> _checkInitial() async {
    try {
      final results = await Connectivity().checkConnectivity();
      if (mounted) {
        setState(() {
          _initialOffline = results.isNotEmpty &&
              results.every((r) => r == ConnectivityResult.none);
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ConnectivityResult>>(
      stream: _connectivityStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const SizedBox.shrink();
        final results = snapshot.data;
        final bool isOffline = results != null
            ? (results.isNotEmpty &&
                results.every((r) => r == ConnectivityResult.none))
            : _initialOffline;

        if (!isOffline) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          color: AppTheme.danger.withValues(alpha: 0.94),
          child: const SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white, size: 17),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'No internet connection — changes will sync when online',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
