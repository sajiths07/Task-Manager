import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/connectivity_controller.dart';
import '../utils/app_theme.dart';

class NetworkStatusListener extends StatefulWidget {
  const NetworkStatusListener({super.key, required this.child});

  final Widget child;

  @override
  State<NetworkStatusListener> createState() => _NetworkStatusListenerState();
}

class _NetworkStatusListenerState extends State<NetworkStatusListener> {
  ConnectivityController? _connectivity;
  bool _dialogVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final connectivity = context.read<ConnectivityController>();
    if (!identical(_connectivity, connectivity)) {
      _connectivity?.removeListener(_onConnectivityChanged);
      _connectivity = connectivity;
      _connectivity!.addListener(_onConnectivityChanged);
    }
  }

  @override
  void dispose() {
    _connectivity?.removeListener(_onConnectivityChanged);
    super.dispose();
  }

  void _onConnectivityChanged() {
    final connectivity = _connectivity;
    if (connectivity == null || !mounted) return;

    if (connectivity.justWentOffline) {
      connectivity.acknowledgeOfflineTransition();
      _showOfflineDialog();
    }
  }

  Future<void> _showOfflineDialog() async {
    if (_dialogVisible || !mounted) return;
    _dialogVisible = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          icon: Icon(
            Icons.wifi_off_rounded,
            size: 40,
            color: Theme.of(ctx).colorScheme.error,
          ),
          title: const Text('Connection lost'),
          content: const Text(
            'Your internet connectivity is lost. Tasks will stay on this device '
            'and sync again when you are back online.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.secondary,
              ),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    _dialogVisible = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
