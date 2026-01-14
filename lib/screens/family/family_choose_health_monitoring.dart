import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:careconnect/core/constants/app_colors.dart';
import 'family_health_monitoring.dart';

class FamilyChooseHealthMonitoringPage extends StatefulWidget {
  const FamilyChooseHealthMonitoringPage({super.key});

  @override
  State<FamilyChooseHealthMonitoringPage> createState() => _FamilyChooseHealthMonitoringPageState();
}

class _FamilyChooseHealthMonitoringPageState extends State<FamilyChooseHealthMonitoringPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  List<Map<String, dynamic>> _linkedPatients = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLinkedPatients();
  }

  Future<void> _loadLinkedPatients() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      print('Loading patients for family member: ${user.uid}');

      // === UPDATED: Query patientLinks collection instead of patientFamily ===
      QuerySnapshot familyLinksSnapshot = await _firestore
          .collection('patientLinks')  // Changed from 'patientFamily'
          .where('linkedUserId', isEqualTo: user.uid)  // Changed from 'familyId'
          .where('status', isEqualTo: 'approved')
          .where('linkedUserType', isEqualTo: 'family')  // NEW: Filter for family only
          .get();

      print('Found ${familyLinksSnapshot.docs.length} approved family links');

      List<Map<String, dynamic>> patients = [];

      for (var doc in familyLinksSnapshot.docs) {
        final linkData = doc.data() as Map<String, dynamic>;
        final patientId = linkData['patientId'] as String;

        print('Fetching patient data for ID: $patientId');

        // Get patient details from users collection
        DocumentSnapshot patientSnapshot = await _firestore
            .collection('users')
            .doc(patientId)
            .get();

        if (patientSnapshot.exists) {
          final patientData = patientSnapshot.data() as Map<String, dynamic>;
          print('Found patient: ${patientData['fullName']}');

          // Get today's health reading for this patient
          final todaysReading = await _getTodaysReading(patientId);

          patients.add({
            'id': patientId,
            'name': patientData['fullName'] ?? 'Unknown',
            'email': patientData['email'] ?? '',
            'relationship': linkData['relationshipType'] ?? 'Family Member',
            'age': _calculateAge(patientData['dateOfBirth']),
            'todaysReading': todaysReading,
            'relationshipType': linkData['relationshipType'],
            'linkedUserName': linkData['linkedUserName'],  // Changed from 'familyName'
            'linkedUserPhone': linkData['linkedUserPhone'],  // Changed from 'familyPhone'
          });
        } else {
          print('Patient document not found for ID: $patientId');
        }
      }

      setState(() {
        _linkedPatients = patients;
        _isLoading = false;
      });

      print('Total patients loaded: ${patients.length}');
    } catch (e) {
      print('Error loading linked patients: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _getTodaysReading(String patientId) async {
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      print('Fetching today\'s reading for patient: $patientId');

      QuerySnapshot querySnapshot = await _firestore
          .collection('healthMonitor')
          .where('userId', isEqualTo: patientId)
          .where('Date', isEqualTo: today)
          .orderBy('CreatedAt', descending: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        final data = doc.data() as Map<String, dynamic>;

        final bp = data['BloodPressure']?.toString() ?? '';
        final List<String> bpParts = bp.split('/');
        final sys = bpParts.isNotEmpty ? bpParts[0] : '0';
        final dia = bpParts.length > 1 ? bpParts[1] : '0';

        print('Found today\'s reading: ${data['BloodPressure']}');

        return {
          "sys": sys,
          "dia": dia,
          "heart": data['HeartRate']?.toString() ?? '0',
          "temp": data['Temperature']?.toString() ?? '0.0',
        };
      }

      print('No reading found for today');
      return null;
    } catch (e) {
      print('Error getting today\'s reading: $e');
      return null;
    }
  }

  String? _calculateAge(String? dateOfBirth) {
    if (dateOfBirth == null) return null;
    try {
      final dob = DateTime.parse(dateOfBirth);
      final now = DateTime.now();
      final age = now.year - dob.year;
      return age.toString();
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose Patient'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _linkedPatients.isEmpty
          ? _buildEmptyState()
          : _buildPatientsList(),
    );
  }

  Widget _buildEmptyState() {
    final user = _auth.currentUser;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.users, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'No Patients Linked',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'You haven\'t been linked to any patients yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            const Text(
              'Use the "Link to Patient" button on the home screen to connect with a patient.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),

            // Debug information
            if (user != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[200] ?? Colors.grey),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Debug Information:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Your User ID: ${user.uid}'),
                    const SizedBox(height: 4),
                    Text('Your Email: ${user.email ?? "No email"}'),
                    const SizedBox(height: 8),
                    const Text(
                      'The system is looking for approved links in the patientLinks collection where linkedUserId matches your User ID.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPatientsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _linkedPatients.length,
      itemBuilder: (context, index) {
        final patient = _linkedPatients[index];
        return _buildPatientCard(patient);
      },
    );
  }

  Widget _buildPatientCard(Map<String, dynamic> patient) {
    final reading = patient['todaysReading'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FamilyHealthMonitoringPage(
                patientId: patient['id'],
                patientName: patient['name'],
                relationship: patient['relationship'] ?? 'Family Member',
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withOpacity(0.1),
                child: Text(
                  patient['name'][0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      patient['name'],
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (patient['relationship'] != null)
                      Text(
                        patient['relationship'],
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    if (patient['email'] != null && patient['email'].isNotEmpty)
                      Text(
                        patient['email'],
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                        ),
                      ),
                    if (reading != null) ...[
                      const SizedBox(height: 8),
                      _buildVitalsPreview(reading),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        'No readings today',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(LucideIcons.chevronRight, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVitalsPreview(Map<String, dynamic> reading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Today: ${reading['sys']}/${reading['dia']} mmHg • ${reading['heart']} BPM',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.green,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}