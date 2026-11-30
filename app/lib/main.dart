import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/auth_provider.dart';
import 'core/theme.dart';
import 'features/auth/login_screen.dart';
import 'features/coach/coach_workspace.dart';
import 'features/manager/manager_workspace.dart';
import 'features/parent/parent_workspace.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AuthController.instance.bootstrap();
  runApp(const QingChengSwimApp());
}

class QingChengSwimApp extends StatelessWidget {
  const QingChengSwimApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        Widget home;
        if (!auth.initialized) {
          home = const Scaffold(body: SizedBox.shrink());
        } else if (!auth.isLoggedIn) {
          home = const LoginScreen();
        } else {
          switch (auth.activeRole) {
            case 'MANAGER':
              home = const ManagerWorkspace();
              break;
            case 'COACH':
              home = const CoachWorkspace();
              break;
            default:
              home = const ParentWorkspace();
          }
        }

        return MaterialApp(
          title: '青橙私教',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: auth.themeMode,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('zh', 'CN'),
            Locale('en', 'US'),
          ],
          home: home,
        );
      },
    );
  }
}
