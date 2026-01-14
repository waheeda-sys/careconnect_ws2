import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/screens/patient/patient_home_screen.dart';
import 'package:careconnect/screens/nurse/nurse_home_screen.dart';
import 'package:careconnect/screens/family/family_home_screen.dart';
import 'package:careconnect/screens/auth/login_screen.dart';

class DashboardRouter extends StatelessWidget {
  const DashboardRouter({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        // Show loading while checking auth state
        if (authProvider.isLoading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // No user logged in
        if (authProvider.currentUser == null) {
          print('🔴 No current user, showing LoginScreen');
          return const LoginScreen();
        }

        // Route based on user role
        final userRole = authProvider.currentUser!.role.toLowerCase();

        print('🔄 Routing to dashboard for role: $userRole');
        print('🔍 Current user: ${authProvider.currentUser!.name}');
        print('🔍 User email: ${authProvider.currentUser!.email}');

        switch (userRole) {
          case 'patient':
          case 'patient':  // Support both for backward compatibility
            print('✅ Navigating to SeniorHomeScreen');
            return const PatientHomeScreen();

          case 'nurse':
            print('✅ Navigating to NurseHomeScreen');
            return const NurseHomeScreen();

          case 'family':
          case 'family member':
            print('✅ Navigating to FamilyHomeScreen');
            return const FamilyHomeScreen();

          default:
          // Unknown role - show error screen with logout option
            print('❌ Unknown user role: $userRole');
            return Scaffold(
              appBar: AppBar(
                title: const Text('Error'),
                backgroundColor: Colors.red,
              ),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Unknown User Role',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Role: "$userRole"',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'User: ${authProvider.currentUser!.name}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      Text(
                        'Email: ${authProvider.currentUser!.email}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 32),
                      ElevatedButton.icon(
                        onPressed: () async {
                          await authProvider.signOut();
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text('Logout'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {
                          // Try to reload user data
                          authProvider.loadCurrentUser();
                        },
                        child: const Text('Refresh User Data'),
                      ),
                    ],
                  ),
                ),
              ),
            );
        }
      },
    );
  }
}