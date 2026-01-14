import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

// Import your providers
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/providers/profile_provider.dart';

// Import your screens
import 'package:careconnect/screens/auth/login_screen.dart';
import 'package:careconnect/screens/onboarding//splash_screen.dart';
import 'package:careconnect/screens/patient/patient_home_screen.dart';
import 'package:careconnect/screens/family/family_home_screen.dart';
import 'package:careconnect/screens/nurse/nurse_home_screen.dart';
import 'package:careconnect/core/theme/app_theme.dart';

//notification medication
import 'package:careconnect/data/services/notification_service.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:firebase_messaging/firebase_messaging.dart';

//ai
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/constants/app_routes.dart';

// Background FCM handler
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('Background message: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load .env file
  await dotenv.load(fileName: ".env");
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  tz.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation('Asia/Kuala_Lumpur'));
    print('🌍 Timezone set to Asia/Kuala_Lumpur');

  } catch (e) {
    print('❌ Error setting timezone: $e');
    print('NotificationService initialized in main');
  }

  try {
    await NotificationService().initialize();
    print('✅ Notification service initialized in main()');
  } catch (e) {
    print('❌ Failed to initialize notification service: $e');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        // Add other providers here
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CareConnect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routes: AppRoutes.routes,
      onGenerateRoute: AppRoutes.onGenerateRoute,

      home: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          if (!authProvider.hasCheckedAuth) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              authProvider.checkCurrentUser();
            });
            return const SplashScreen();
          }

          final user = authProvider.currentUser;
          final firebaseUser = authProvider.firebaseUser;

          if (user == null || firebaseUser == null) {
            return const LoginScreen();
          }

          // Option 1: Use firebaseUser.uid + role
          return KeyedSubtree(
            key: ValueKey('${firebaseUser.uid}_${user.role}'),
            child: _buildHomeScreenForRole(user.role),
          );

          // OR Option 2 (simpler): Just use role
          // return KeyedSubtree(
          //   key: ValueKey(user.role),
          //   child: _buildHomeScreenForRole(user.role),
          // );
        },
      ),
    );
  }

  /// Build appropriate home screen based on user role
  Widget _buildHomeScreenForRole(String role) {
    switch (role.toLowerCase()) {
      case 'patient':
        return const PatientHomeScreen();

      case 'family':
        return const FamilyHomeScreen();

      case 'nurse':
        return const NurseHomeScreen();

      default:
      // Fallback to login if role is unknown
        return const LoginScreen();
    }
  }
}