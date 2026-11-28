import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'slot_availability.dart';

class FirebaseService {
  static final _db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    // dont change
    databaseURL: 'https://smartapp-9b5f4-default-rtdb.asia-southeast1.firebasedatabase.app/',
  );

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Authentication Methods

  /// Sign in with email and password
  static Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential;
    } catch (e) {
      print('Error signing in with email and password: $e');
      throw e;
    }
  }
  static Future<void> updateUserName(String name) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await FirebaseDatabase.instance.ref('users/$uid').update({'name': name});
    }
  }

  /// Sign up with email and password
  static Future<UserCredential> signUpWithEmailAndPassword(String email, String password) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential;
    } catch (e) {
      print('Error signing up with email and password: $e');
      throw e;
    }
  }

  /// Sign in with Google
  static Future<UserCredential?> signInWithGoogle() async {
    try {
      // Begin interactive sign in process
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();

      // If sign in was canceled by user
      if (googleUser == null) {
        return null;
      }

      // Obtain auth details from request
      final GoogleSignInAuthentication? googleAuth = await googleUser?.authentication;

      // Create a new credential for Firebase
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth?.accessToken,
        idToken: googleAuth?.idToken,
      );

      // Sign in to Firebase with the Google credential
      return await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      print('Error signing in with Google: $e. Try again later');
      throw e;
    }
  }

  /// Sign out
  static Future<void> signOut() async {
    try {
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
      await _auth.signOut();
    } catch (e) {
      print('Error signing out: $e');
      throw e;
    }
  }

  /// Get current user
  static User? getCurrentUser() {
    return _auth.currentUser;
  }

  /// Check if user is signed in
  static bool isUserSignedIn() {
    return _auth.currentUser != null;
  }
//dont change
  // Realtime Database Methods

  /// Get all parking areas raw
  static Future<Map<String, dynamic>> getParkingAreas() async {
    final ref = _db.ref('parking_areas');
    final snapshot = await ref.get();

    print('Fetching parking areas...');

    if (snapshot.exists) {
      Map<String, dynamic> result = Map<String, dynamic>.from(snapshot.value as Map);
      print('Found ${result.length} parking areas');
      return result;
    } else {
      print('No parking areas found');
      return {};
    }
  }

  /// Decode the booking and physical occupancy fields consistently.
  static List<Map<String, dynamic>> decodeSlots(DataSnapshot snapshot) {
    final now = DateTime.now();
    return snapshot.children
        .where((child) => child.key != null)
        .map((child) => SlotAvailability.decode(child.key!, child.value, now))
        .toList();
  }

  /// Initial/manual read; booking expiry is derived from bookedUntil.
  static Future<List<Map<String, dynamic>>> getAvailableSlots(
      String parkingId) async {
    final ref = _db.ref('parking_areas/$parkingId/slots');
    return decodeSlots(await ref.get());
  }
  static Stream<DatabaseEvent> listenToSlotsChanges(String parkingId) {
    final ref = _db.ref('parking_areas/$parkingId/slots');
    return ref.onValue;
  }
  /// Book specific slot with duration in minutes
  // static Future<void> bookSlot(
  //     String parkingId,
  //     String slotId,
  //     int durationMinutes,
  //     ) async {
  //   final ref = _db.ref('parking_areas/$parkingId/slots/$slotId');
  //   final user = _auth.currentUser;
  //
  //   if (user == null) {
  //     throw Exception("User not signed in");
  //   }
  //
  //   DateTime now = DateTime.now();
  //   DateTime bookedUntil = now.add(Duration(minutes: durationMinutes));
  //
  //   // Update the slot
  //   await ref.update({
  //     "available": false,
  //     "bookedUntil": bookedUntil.toUtc().toIso8601String(),
  //   });
  //
  //   // Add booking history under the user
  //   final bookingHistoryRef = _db.ref('bookings/${user.uid}').push();
  //   await bookingHistoryRef.set({
  //     "parkingId": parkingId,
  //     "slotId": slotId,
  //     "startTime": now.toUtc().toIso8601String(),
  //     "endTime": bookedUntil.toUtc().toIso8601String(),
  //   });
  // }
  // static Future<void> bookSlot(String parkingId, String slotId,
  //     int durationMinutes) async {
  //   final ref = _db.ref('parking_areas/$parkingId/slots/$slotId');
  //
  //   DateTime bookedUntil = DateTime.now().add(
  //       Duration(minutes: durationMinutes));
  //
  //   // First check the current structure of the slot
  //   final snapshot = await ref.get();
  //   if (snapshot.exists) {
  //     final value = snapshot.value;
  //
  //     // If it's a direct boolean value
  //     if (value is bool) {
  //       // Create a new structure with both available and bookedUntil
  //       await ref.set({
  //         "available": false,
  //         "bookedUntil": bookedUntil.toUtc().toIso8601String(),
  //       });
  //     }
  //     // If it's already a map structure
  //     else if (value is Map) {
  //       // Just update the existing fields
  //       await ref.update({
  //         "available": false,
  //         "bookedUntil": bookedUntil.toUtc().toIso8601String(),
  //       });
  //     }
  //   } else {
  //     // If the slot doesn't exist yet, create it
  //     await ref.set({
  //       "available": false,
  //       "bookedUntil": bookedUntil.toUtc().toIso8601String(),
  //     });
  //   }
  // }
  static Future<void> bookSlot(String parkingId, String slotId, int durationMinutes) async {
    final ref = _db.ref('parking_areas/$parkingId/slots/$slotId');
    final user = _auth.currentUser;

    if (user == null) throw Exception("User not signed in");

    DateTime now = DateTime.now();
    DateTime bookedUntil = now.add(Duration(minutes: durationMinutes));

    final snapshot = await ref.get();

    if (snapshot.exists) {
      final value = snapshot.value;

      if (value is bool) {
        await ref.set({
          "available": false,
          "bookedUntil": bookedUntil.toUtc().toIso8601String(),
        });
      } else if (value is Map) {
        await ref.update({
          "available": false,
          "bookedUntil": bookedUntil.toUtc().toIso8601String(),
        });
      }
    } else {
      await ref.set({
        "available": false,
        "bookedUntil": bookedUntil.toUtc().toIso8601String(),
      });
    }

    // ✅ Add this block to save to booking history
    final bookingHistoryRef = _db.ref('bookings/${user.uid}').push();
    await bookingHistoryRef.set({
      "parkingId": parkingId,
      "slotId": slotId,
      "startTime": now.toUtc().toIso8601String(),
      "endTime": bookedUntil.toUtc().toIso8601String(),
    });
  }
  /// Save user data to the database
  static Future<void> saveUserData(String uid, Map<String, dynamic> userData) async {
    try {
      await _db.ref('users/$uid').set(userData);
    } catch (e) {
      print('Error saving user data: $e');
      throw e;
    }
  }
  static Future<List<Map<String, dynamic>>> getUserBookings() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User not signed in");

    final ref = _db.ref('bookings/${user.uid}');
    final snapshot = await ref.get();

    List<Map<String, dynamic>> bookings = [];
    if (snapshot.exists) {
      Map<String, dynamic> data = Map<String, dynamic>.from(snapshot.value as Map);
      data.forEach((key, value) {
        bookings.add({
          "id": key,
          ...Map<String, dynamic>.from(value),
        });
      });
    }

    return bookings;
  }
  /// Get user data from the database
  static Future<Map<String, dynamic>?> getUserData(String uid) async {
    try {
      final snapshot = await _db.ref('users/$uid').get();

      if (snapshot.exists) {
        return Map<String, dynamic>.from(snapshot.value as Map);
      } else {
        return null;
      }
    } catch (e) {
      print('Error getting user data: $e');
      throw e;
    }
  }
}