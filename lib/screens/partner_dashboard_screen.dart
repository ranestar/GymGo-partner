import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/check_in_backend_service.dart';
import 'partner_login_screen.dart';
import 'gym_registration_screen.dart';
import 'qr_scanner_screen.dart';

class PartnerDashboardScreen extends StatelessWidget {
  const PartnerDashboardScreen({super.key});

  // Signs out the current partner and navigates back to login screen
  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PartnerLoginScreen()),
    );
  }

  // Toggles whether the gym is currently active for check-ins
  Future<void> _toggleGymStatus(String gymId, bool currentValue) async {
    await FirebaseFirestore.instance.collection('gyms').doc(gymId).update({
      'isActive': !currentValue,
    });
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const PartnerLoginScreen();
    }

    final gymStream = FirebaseFirestore.instance
        .collection('gyms')
        .where('ownerUid', isEqualTo: user.uid)
        .snapshots();

    final CheckInBackendService checkInService = CheckInBackendService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Partner Dashboard'),
        actions: [
          IconButton(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StreamBuilder(
        stream: gymStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error loading gym data: ${snapshot.error}'),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          // Show gym registration prompt if partner has not registered a gym yet
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.fitness_center, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'No Gym Registered Yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Register your gym to start accepting QR check-ins and track settlements.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const GymRegistrationScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Register Your Gym'),
                    ),
                  ],
                ),
              ),
            );
          }

          final gymDoc = docs.first;
          final Map<String, dynamic> gymData = gymDoc.data();
          final String gymId = gymDoc.id;
          final String gymName = (gymData['gymName'] ?? 'Unnamed Gym')
              .toString();
          final String city = (gymData['city'] ?? '').toString();
          final bool isActive = gymData['isActive'] == true;
          final double perVisitFee = ((gymData['perVisitFee'] ?? 0) as num)
              .toDouble();
          final double pendingSettlement =
              ((gymData['pendingSettlement'] ?? 0) as num).toDouble();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                gymName,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Switch(
                              value: isActive,
                              onChanged: (_) =>
                                  _toggleGymStatus(gymId, isActive),
                            ),
                          ],
                        ),
                        if (city.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('City: $city'),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'Per Visit Fee: ₹${perVisitFee.toStringAsFixed(2)}',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isActive ? 'Status: Active' : 'Status: Inactive',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isActive ? Colors.green : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pending Settlement',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '₹${pendingSettlement.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: isActive
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QrScannerScreen(
                                gymId: gymId,
                                gymName: gymName,
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Scan Member QR Code'),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Recent Check-ins',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                StreamBuilder(
                  stream: checkInService.getGymCheckIns(gymId),
                  builder: (context, checkInSnapshot) {
                    if (checkInSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final checkInDocs = checkInSnapshot.data?.docs ?? [];
                    if (checkInDocs.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No check-ins recorded yet.'),
                        ),
                      );
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: checkInDocs.length,
                      itemBuilder: (context, index) {
                        final data =
                            checkInDocs[index].data() as Map<String, dynamic>;
                        final String userId = (data['userId'] ?? 'Unknown User')
                            .toString();
                        final double gymEarning =
                            ((data['gymEarning'] ?? 0) as num).toDouble();

                        return Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            ),
                            title: Text('Member: $userId'),
                            trailing: Text(
                              '+₹${gymEarning.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
