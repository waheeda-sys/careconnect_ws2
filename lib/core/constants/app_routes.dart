import 'package:careconnect/screens/patient/dashboard/patient_dashboard_tab.dart';
import 'package:careconnect/screens/patient/health/health_monitoring.dart';
import 'package:careconnect/screens/patient/profile/patient_profile_tab.dart';
import 'package:flutter/material.dart';
import 'package:careconnect/screens/auth/login_screen.dart';
import 'package:careconnect/screens/patient/patient_home_screen.dart';
import 'package:careconnect/screens/auth/registration_screen.dart';
import 'package:careconnect/screens/onboarding/welcome_screen.dart';
import 'package:careconnect/screens/auth/forgot_password_screen.dart';
import 'package:careconnect/core/utils/dashboard_router.dart';

import '../../screens/family/family_home_screen.dart';

import '../../screens/nurse/nurse_home_screen.dart';
//medication nurse
import 'package:careconnect/screens/nurse/medication/add_medication.dart';
import 'package:careconnect/screens/nurse/medication/edit_medication.dart';
import 'package:careconnect/screens/nurse/medication/medication_list.dart';
import 'package:careconnect/screens/nurse/medication/patient_list.dart';
import 'package:careconnect/data/models/medication_model.dart';

class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String welcome = '/welcome';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';

  static const String patientHome = '/patient-home';
  static const String patientDashboard = '/patient-dashboard';
  static const String patientHealth = '/patient-health';
  static const String patientProfile = '/patient-profile';

  static const String nurseHome = '/nurse-home';
  static const String patientList = '/patient-list';
  static const String medicationList = '/medication-list';
  static const String addMedication = '/add-medication';
  static const String editMedication = '/edit-medication';

  static const String familyHome = '/family-home';


  static Map<String, WidgetBuilder> routes = {
    login: (context) => const LoginScreen(),
    register: (context) => const RegistrationScreen(),
    welcome: (context) => const WelcomeScreen(),
    patientHome: (context) => const PatientHomeScreen(),
    forgotPassword: (context) => const ForgotPasswordScreen(),
    patientDashboard: (context) => const PatientDashboard(),
    patientHealth: (context) => const HealthMonitoringPage(),
    patientProfile: (context) => const PatientProfileTab(),
    nurseHome: (context) => const NurseHomeScreen(),
    medicationList: (_) => const PatientMedicationListPage(),
    familyHome: (context) => const FamilyHomeScreen(),
    home: (context) => const DashboardRouter(),
  };

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case patientList:
        final args = settings.arguments as Map<String, dynamic>?;
        final mode = args?['mode'] as String?;
        return MaterialPageRoute(
          builder: (_) => PatientListScreen(
            isForAdding: mode == 'add',
          ),
        );

      case addMedication:
        final args = settings.arguments as Map<String, dynamic>;
        return MaterialPageRoute(
          builder: (_) => AddMedicationPage(
            patientId: args['patientId'],
          ),
        );

      case editMedication:
        final medication = settings.arguments as Medication;
        return MaterialPageRoute(
          builder: (_) => EditMedicationPage(
            medication: medication,
          ),
        );

      default:
        return null;
    }
  }
}