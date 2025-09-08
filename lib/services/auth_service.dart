import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  //instance
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? getCurrentUser() {
    return _auth.currentUser;
  }

  // Sign in with email and password
  Future<UserCredential> signInWithEmailPassword(String email, String password) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // On login, update the lastLogin timestamp.
      await _firestore.collection("Users").doc(userCredential.user!.uid).set(
        {
          'lastLogin': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    }
  }

  // Sign In with Google (Sign-In ONLY)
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

      // Attempt to sign in with the credential
      UserCredential userCredential = await _auth.signInWithCredential(credential);

      // --- CHECK IF USER IS NEW ---
      // This is the modern replacement for fetchSignInMethodsForEmail
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;

      // If Firebase created a new user, it means they didn't exist before.
      if (isNewUser) {
        // We must delete the newly created user to enforce "sign-in only".
        await userCredential.user?.delete();
        // Also sign out of Google to clear the session.
        await GoogleSignIn().signOut();
        // Throw a specific error for the UI to handle.
        throw Exception('No account found with this email. Please Sign Up first.');
      }
      // ----------------------------

      // If the user is not new, proceed with updating their login time.
      await _firestore.collection("Users").doc(userCredential.user!.uid).set({
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      // Re-throw any other exceptions (like the custom one above).
      rethrow;
    }
  }

  // Sign up with email, password, phone number, and full name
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

  // Sign out
  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }

  // Get current user's data from Firestore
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


  // Create a new blood request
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
      // --- FIX ---
      // Changed from .doc(docId).set(...) to .add(...)
      // This lets Firestore automatically generate a unique ID for each request,
      // preventing requests from overwriting each other.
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

  // Fetch all blood requests from the 'requests' collection
  Future<List<Map<String, dynamic>>> getAllBloodRequests() async {
    try {
      final snapshot = await _firestore.collection('requests').orderBy('createdAt', descending: true).get();
      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print("Error fetching blood requests: $e");
      return [];
    }
  }
}

