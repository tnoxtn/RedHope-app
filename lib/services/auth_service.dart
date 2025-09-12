import 'package:cloud_firestore/cloud_firestore.dart';    // Firestore database
import 'package:firebase_auth/firebase_auth.dart';        // Firebase Authentication
import 'package:geolocator/geolocator.dart';              // For getting user's GPS location
import 'package:google_sign_in/google_sign_in.dart';      // For Google Sign-In

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;                        // Firebase auth instance
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;         // Firestore instance

  Future<List<Map<String, dynamic>>> getAllBloodRequests() async {
    try {
      final snapshot = await _firestore
          .collection('requests')                   // Collection of blood requests
          .orderBy('createdAt', descending: true)   // Latest requests first
          .get();                                   // Fetch all documents
          
      return snapshot.docs
          .where((doc) => doc.data()['done'] != true)   // Only include active (not done) requests
          .map((doc) {                                  // Map to a List<Map>
        return {
          'id': doc.id,                                 // Include document ID
          ...doc.data(),                                // Include all fields
        };
      }).toList();
    } catch (e) {
      print("Error fetching blood requests: $e");
      return [];
    }
  }

 // --- FIXED: works without a custom database index ---
Future<List<Map<String, dynamic>>> getHistoryRequests() async {
  final currentUser = _auth.currentUser;                  // Get currently logged-in user
  if (currentUser == null) return [];                     // Return empty list if no user logged in

  try {
    // 1. Fetch ALL of the current user's requests (no orderBy).
    final snapshot = await _firestore
        .collection('requests')
        .where('userId', isEqualTo: currentUser.uid)      // Only requests made by current user
        .get();

    // 2. Filter for 'done' requests and sort locally by createdAt.
    final docs = snapshot.docs
        .where((doc) => doc.data()['done'] == true)        // Only completed requests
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
        return bTime.compareTo(aTime); // Sort descending by createdAt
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
    final currentUser = _auth.currentUser;                                                // Get current user
    final userData = await getUserData();                                                 // Get current user's profile data
    if (currentUser == null || userData == null) {
      throw Exception('Could not get your user data.');
    }

    final requestId = request['id'];                                                      // Get request ID
    if (requestId == null) {
      throw Exception('Request ID is missing.');
    }

    final requestRef = _firestore.collection('requests').doc(requestId);                  // Reference to request
    final acceptanceRef = requestRef.collection('acceptances').doc(currentUser.uid);      // Subcollection for donor

    await _firestore.runTransaction((transaction) async {
      final requestSnapshot = await transaction.get(requestRef);                          // Read request inside transaction
      if (!requestSnapshot.exists) {
        throw Exception("This request no longer exists.");
      }
      if (requestSnapshot.data()?['done'] == true) {
        throw Exception("This request has already been fulfilled.");
      }

      transaction.set(acceptanceRef, {                                                     // Add donor details in subcollection
        'requestId': requestId,
        'requesterId': request['userId'],
        'donorId': currentUser.uid,
        'donorName': userData['fullName'] ?? 'Anonymous Donor',
        'donorPhone': userData['phone'] ?? '',
        'donorLatitude': donorPosition.latitude,
        'donorLongitude': donorPosition.longitude,
        'acceptedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(requestRef, {'acceptedUnits': FieldValue.increment(1)});           // Increment accepted units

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
      transaction.delete(acceptanceRef);                                    // Remove donor from acceptances
      
      transaction.update(requestRef, {                                      // Decrement accepted units & mark not done
        'done': false,
        'acceptedUnits': FieldValue.increment(-1),
      });
    });
  }

  Stream<QuerySnapshot> getAcceptancesStream(String requestId) {            // Real-time stream of all donors for a request.
    return _firestore
        .collection('requests')
        .doc(requestId)
        .collection('acceptances')
        .snapshots();
  }
  
  Future<bool> isRequestAcceptedByCurrentUser(String requestId) async {     // Returns true if current user has already accepted the request.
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
  
  User? getCurrentUser() {           // Simple getter for current Firebase user.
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
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();              // Start Google Sign-In flow (opens Google account chooser)

      if (googleUser == null) {                                                           // If the user cancels sign-in, throw error
        throw Exception('Google Sign-In was cancelled.');
      }
      final GoogleSignInAuthentication? googleAuth = await googleUser.authentication;     // Get authentication tokens (accessToken + idToken) from Google
      final credential = GoogleAuthProvider.credential(                                   // Create Firebase credential using Google tokens
        accessToken: googleAuth?.accessToken,
        idToken: googleAuth?.idToken,
      );
      UserCredential userCredential = await _auth.signInWithCredential(credential);       // Sign in to Firebase with Google credentials
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;            // Check if this is a new user (first time logging in)
      if (isNewUser) {                                                                    // If it's a new user → don't allow direct login
        await userCredential.user?.delete();                                              // Delete the created Firebase user account
        await GoogleSignIn().signOut();                                                   // Sign out from Google as well
        throw Exception('No account found with this email. Please Sign Up first.');       // Force user to sign up first (with email/password or custom flow)
      }
      await _firestore.collection("Users").doc(userCredential.user!.uid).set({            // If user already exists → update "lastLogin" timestamp in Firestore
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return userCredential;                                                              // Return the signed-in user credentials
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
    final currentUser = _auth.currentUser;    // Get currently signed-in Firebase user
    if (currentUser == null) {                // If no user is logged in, throw an error
      throw Exception('You must be logged in to make a request.');
    }
    try {
      await _firestore.collection('requests').add({   // Add new document inside "requests" collection in Firestore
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