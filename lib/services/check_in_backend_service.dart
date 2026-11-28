import 'package:cloud_firestore/cloud_firestore.dart';

class CheckInBackendService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Processes a gym check-in atomically using a Firestore transaction
  Future<String> processGymCheckIn({
    required String userId,
    required String gymId,
    Duration duplicateWindow = const Duration(hours: 6),
  }) async {
    final DocumentReference gymRef = _firestore.collection('gyms').doc(gymId);
    final DocumentReference checkInRef = _firestore.collection('check_ins').doc();

    // Prevent duplicate check-ins within the configured time window
    final recentQuery = await _firestore
        .collection('check_ins')
        .where('userId', isEqualTo: userId)
        .where('gymId', isEqualTo: gymId)
        .orderBy('checkedInAt', descending: true)
        .limit(1)
        .get();

    if (recentQuery.docs.isNotEmpty) {
      final lastDoc = recentQuery.docs.first.data();
      final Timestamp? lastTime = lastDoc['checkedInAt'] as Timestamp?;
      if (lastTime != null) {
        final diff = DateTime.now().difference(lastTime.toDate());
        if (diff < duplicateWindow) {
          throw Exception('User has already checked in recently at this gym.');
        }
      }
    }

    await _firestore.runTransaction((transaction) async {
      final DocumentSnapshot gymSnapshot = await transaction.get(gymRef);
      if (!gymSnapshot.exists) {
        throw Exception('Gym not found.');
      }

      final Map<String, dynamic> gymData =
          gymSnapshot.data() as Map<String, dynamic>;

      final bool isActive = gymData['isActive'] == true;
      if (!isActive) {
        throw Exception('Gym is currently inactive.');
      }

      final String partnerUid = (gymData['ownerUid'] ?? '').toString();
      final double grossAmount =
          ((gymData['perVisitFee'] ?? 0) as num).toDouble();
      final double commissionPercent =
          ((gymData['commissionPercent'] ?? 0) as num).toDouble();

      final double platformCommission = double.parse(
          ((grossAmount * commissionPercent) / 100).toStringAsFixed(2));
      final double gymEarning =
          double.parse((grossAmount - platformCommission).toStringAsFixed(2));

      final double currentPending =
          ((gymData['pendingSettlement'] ?? 0) as num).toDouble();
      final double updatedPending =
          double.parse((currentPending + gymEarning).toStringAsFixed(2));

      transaction.set(checkInRef, {
        'checkInId': checkInRef.id,
        'userId': userId,
        'gymId': gymId,
        'partnerUid': partnerUid,
        'grossAmount': grossAmount,
        'commissionPercent': commissionPercent,
        'platformCommission': platformCommission,
        'gymEarning': gymEarning,
        'status': 'completed',
        'checkedInAt': FieldValue.serverTimestamp(),
      });

      transaction.update(gymRef, {
        'pendingSettlement': updatedPending,
        'lastCheckInAt': FieldValue.serverTimestamp(),
      });
    });

    return checkInRef.id;
  }

  // Streams real-time check-ins for a specific gym
  Stream getGymCheckIns(String gymId) {
    return _firestore
        .collection('check_ins')
        .where('gymId', isEqualTo: gymId)
        .orderBy('checkedInAt', descending: true)
        .snapshots();
  }
}