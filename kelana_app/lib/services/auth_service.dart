import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
  }) : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  bool _googleSignInInitialized = false;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<UserCredential?> signInWithGoogle() async {
    try {
      if (!_googleSignInInitialized) {
        await _googleSignIn.initialize();
        _googleSignInInitialized = true;
      }

      if (!_googleSignIn.supportsAuthenticate()) {
        throw const AuthServiceException(
          'Login Google belum didukung pada platform ini.',
        );
      }

      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;

      if (idToken == null || idToken.isEmpty) {
        throw const AuthServiceException(
          'Token Google tidak tersedia. Coba lagi.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      return await _firebaseAuth.signInWithCredential(credential);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const AuthServiceException(
          'Konfigurasi Login Google belum lengkap. Hubungi admin aplikasi.',
        );
      }
      throw AuthServiceException(_friendlyGoogleMessage(error));
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(_friendlyFirebaseMessage(error));
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Terjadi kesalahan saat login Google. Coba lagi.',
      );
    }
  }

  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    if (_googleSignInInitialized) {
      await _googleSignIn.signOut();
    }
  }

  String _friendlyGoogleMessage(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Layar login Google tidak dapat dibuka. Coba lagi.';
      case GoogleSignInExceptionCode.unknownError:
      default:
        return 'Login Google gagal. Periksa koneksi internet lalu coba lagi.';
    }
  }

  String _friendlyFirebaseMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'account-exists-with-different-credential':
        return 'Email ini sudah terdaftar dengan metode login lain.';
      case 'invalid-credential':
      case 'invalid-id-token':
        return 'Kredensial Google tidak valid. Coba login kembali.';
      default:
        return error.message?.isNotEmpty == true
            ? error.message!
            : 'Terjadi kesalahan saat login Google.';
    }
  }
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}
