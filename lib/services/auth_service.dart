import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ... (existing methods: getCurrentUser, signInWithEmailPassword, etc.)
  
  // --- UPDATED to return document ID ---
  Future<List<Map<String, dynamic>>> getAllBloodRequests() async {
    try {
      final snapshot = await _firestore.collection('requests').orderBy('createdAt', descending: true).get();
      // Now also includes the unique ID of each request document
      return snapshot.docs.map((doc) {
        return {
          'id': doc.id, // <-- Add the document ID here
          ...doc.data(),
        };
      }).toList();
    } catch (e) {
      print("Error fetching blood requests: $e");
      return [];
    }
  }

  // --- NEW METHODS for accepting requests ---

  // Accepts a blood request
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

    await _firestore.collection('accepted').doc(requestId).set({
      'requestId': requestId,
      'requesterId': request['userId'],
      'donorId': currentUser.uid,
      'donorName': userData['fullName'] ?? 'Anonymous Donor',
      'donorPhone': userData['phone'] ?? '',
      'donorLatitude': donorPosition.latitude,
      'donorLongitude': donorPosition.longitude,
      'acceptedAt': FieldValue.serverTimestamp(),
    });
  }

  // Cancels an acceptance
  Future<void> cancelAcceptance(String requestId) async {
    await _firestore.collection('accepted').doc(requestId).delete();
  }

  // Gets the status of a request to see if it's accepted
  Stream<DocumentSnapshot> getAcceptanceStatus(String requestId) {
    return _firestore.collection('accepted').doc(requestId).snapshots();
  }
  
  // (The rest of your AuthService methods remain unchanged)
  // ...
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
      });
    } catch (e) {
      throw Exception('Error creating request: $e');
    }
  }
}

