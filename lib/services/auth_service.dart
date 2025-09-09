import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<Map<String, dynamic>>> getAllBloodRequests() async {
    try {
      final snapshot = await _firestore
          .collection('requests')
          .orderBy('createdAt', descending: true)
          .get();
          
      return snapshot.docs
          .where((doc) => doc.data()['done'] != true)
          .map((doc) {
        return {
          'id': doc.id,
          ...doc.data(),
        };
      }).toList();
    } catch (e) {
      print("Error fetching blood requests: $e");
      return [];
    }
  }

 // --- FIXED: works without a custom database index ---
Future<List<Map<String, dynamic>>> getHistoryRequests() async {
  final currentUser = _auth.currentUser;
  if (currentUser == null) return [];

  try {
    // 1. Fetch ALL of the current user's requests (no orderBy).
    final snapshot = await _firestore
        .collection('requests')
        .where('userId', isEqualTo: currentUser.uid)
        .get();

    // 2. Filter for 'done' requests and sort locally by createdAt.
    final docs = snapshot.docs
        .where((doc) => doc.data()['done'] == true)
        .map((doc) {
          return {
            'id': doc.id,
            ...doc.data(),
          };
        })
        .toList();

    // 3. Sort by createdAt descending in Dart
    docs.sort((a, b) {
      final aTime = a['createdAt'];
      final bTime = b['createdAt'];
      if (aTime is Timestamp && bTime is Timestamp) {
        return bTime.compareTo(aTime); // descending
      }
      return 0;
    });

    return docs;
  } catch (e) {
    print("Error fetching history requests: $e");
    return [];
  }
}


  Future<void> acceptRequest(Map<String, dynamic> request, Position donorPosition) async {
    final currentUser = _auth.currentUser;
    final userData = await getUserData();
    if (currentUser == null || userData == null) {
      throw Exception('Could not get your user data.');
    }

    final requestId = request['id'];
    if (requestId == null) {
      throw Exception('Request ID is missing.');
    }

    final requestRef = _firestore.collection('requests').doc(requestId);
    final acceptanceRef = requestRef.collection('acceptances').doc(currentUser.uid);

    await _firestore.runTransaction((transaction) async {
      final requestSnapshot = await transaction.get(requestRef);
      if (!requestSnapshot.exists) {
        throw Exception("This request no longer exists.");
      }
      if (requestSnapshot.data()?['done'] == true) {
        throw Exception("This request has already been fulfilled.");
      }

      transaction.set(acceptanceRef, {
        'requestId': requestId,
        'requesterId': request['userId'],
        'donorId': currentUser.uid,
        'donorName': userData['fullName'] ?? 'Anonymous Donor',
        'donorPhone': userData['phone'] ?? '',
        'donorLatitude': donorPosition.latitude,
        'donorLongitude': donorPosition.longitude,
        'acceptedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(requestRef, {'acceptedUnits': FieldValue.increment(1)});

      final requiredUnitsString = request['units'] as String;
      final requiredUnits = int.tryParse(requiredUnitsString.split(' ')[0]) ?? 0;
      
      final currentAccepted = requestSnapshot.data()?['acceptedUnits'] ?? 0;
      final newCount = currentAccepted + 1;

      if (newCount >= requiredUnits) {
        transaction.update(requestRef, {'done': true});
      }
    });
  }

  Future<void> cancelAcceptance(String requestId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception('You must be logged in.');
    }
    final requestRef = _firestore.collection('requests').doc(requestId);
    final acceptanceRef = requestRef.collection('acceptances').doc(currentUser.uid);
    
    await _firestore.runTransaction((transaction) async {
      transaction.delete(acceptanceRef);
      
      transaction.update(requestRef, {
        'done': false,
        'acceptedUnits': FieldValue.increment(-1),
      });
    });
  }

  Stream<QuerySnapshot> getAcceptancesStream(String requestId) {
    return _firestore
        .collection('requests')
        .doc(requestId)
        .collection('acceptances')
        .snapshots();
  }
  
  Future<bool> isRequestAcceptedByCurrentUser(String requestId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return false;
    final doc = await _firestore
        .collection('requests')
        .doc(requestId)
        .collection('acceptances')
        .doc(currentUser.uid)
        .get();
    return doc.exists;
  }
  
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  Future<UserCredential> signInWithEmailPassword(String email, String password) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _firestore.collection("Users").doc(userCredential.user!.uid).set(
        {'lastLogin': FieldValue.serverTimestamp(),},
        SetOptions(merge: true),
      );
      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<UserCredential> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        throw Exception('Google Sign-In was cancelled.');
      }
      final GoogleSignInAuthentication? googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth?.accessToken,
        idToken: googleAuth?.idToken,
      );
      UserCredential userCredential = await _auth.signInWithCredential(credential);
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
      if (isNewUser) {
        await userCredential.user?.delete();
        await GoogleSignIn().signOut();
        throw Exception('No account found with this email. Please Sign Up first.');
      }
      await _firestore.collection("Users").doc(userCredential.user!.uid).set({
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential> signUpWithEmailPassword(String email, String password, String phone, String fullName) async {
    try {
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await userCredential.user?.updateDisplayName(fullName);
      await _firestore.collection("Users").doc(userCredential.user!.uid).set({
        'uid': userCredential.user!.uid,
        'email': email,
        'phone': phone,
        'fullName': fullName,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }

  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }

  Future<Map<String, dynamic>?> getUserData() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return null;
    try {
      final docSnapshot = await _firestore.collection("Users").doc(currentUser.uid).get();
      if (docSnapshot.exists) {
        return docSnapshot.data();
      }
    } catch (e) {
      print("Error fetching user data: $e");
    }
    return null;
  }

  Future<void> createBloodRequest({
    required String patientName,
    required String contactNumber,
    required String bloodType,
    required String bloodGroup,
    required String units,
    required DateTime requiredDate,
    required Position position,
    required bool isCritical,
    required String notes,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception('You must be logged in to make a request.');
    }
    try {
      await _firestore.collection('requests').add({
        'userId': currentUser.uid,
        'patientName': patientName,
        'contactNumber': contactNumber,
        'bloodType': bloodType,
        'bloodGroup': bloodGroup,
        'units': units,
        'requiredDate': Timestamp.fromDate(requiredDate),
        'latitude': position.latitude,
        'longitude': position.longitude,
        'isCritical': isCritical,
        'notes': notes,
        'createdAt': FieldValue.serverTimestamp(),
        'done': false,
        'acceptedUnits': 0,
      });
    } catch (e) {
      throw Exception('Error creating request: $e');
    }
  }
}