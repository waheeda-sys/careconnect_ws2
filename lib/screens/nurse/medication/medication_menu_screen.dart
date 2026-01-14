import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:careconnect/providers/auth_provider.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'package:careconnect/core/constants/app_routes.dart';

class MedicationMenuScreen extends StatelessWidget {
  const MedicationMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medication'),
        backgroundColor: const Color(0xFF1F3A93),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const Text(
              'Medication Actions',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.add_circle,
              title: 'Add Medication for Patient',
              subtitle: 'Prescribe new medication',
              color: AppColors.primary,
              onTap: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.patientList,
                  arguments: {'mode': 'add'},
                );
              },
            ),
            _buildTile(
              context,
              icon: Icons.medication,
              title: 'Medication History',
              subtitle: 'View patient medication records',
              color: Colors.green,
              onTap: () {
                Navigator.pushNamed(
                  context,
                  AppRoutes.patientList,
                  arguments: {'mode': 'view'},
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTile(
      BuildContext context, {
        required IconData icon,
        required String title,
        required String subtitle,
        required Color color,
        required VoidCallback onTap,
      }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 28),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}
