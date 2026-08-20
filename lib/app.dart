import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'controllers/auth_controller.dart';
import 'controllers/connectivity_controller.dart';
import 'controllers/task_controller.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart';
import 'views/auth_screen.dart';
import 'views/task_list_screen.dart';
import 'widgets/network_status_listener.dart';

class TaskManagerApp extends StatelessWidget {
  const TaskManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => ConnectivityController()),
        ChangeNotifierProxyProvider2<ConnectivityController, AuthController,
            TaskController>(
          create: (context) => TaskController(
            connectivity: context.read<ConnectivityController>(),
            auth: context.read<AuthController>(),
          ),
          update: (context, connectivity, auth, previous) =>
              previous ??
              TaskController(
                connectivity: connectivity,
                auth: auth,
              ),
        ),
      ],
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemUi,
        child: MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          themeMode: ThemeMode.light,
          home: const NetworkStatusListener(child: _AuthGate()),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (!auth.isReady) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (auth.canEnterApp) {
      return const TaskListScreen();
    }
    return const AuthScreen();
  }
}
