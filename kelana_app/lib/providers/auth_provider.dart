import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';

String? _normalizeError(String? raw) {
  final trimmed = raw?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final UserProfile? user;
  final String? errorMessage;

  AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.user,
    this.errorMessage,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    UserProfile? user,
    bool clearUser = false,
    bool clearError = false,
    String? errorMessage,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : user ?? this.user,
      errorMessage: clearError ? null : _normalizeError(errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AuthService _authService = AuthService();

  AuthNotifier() : super(AuthState()) {
    _auth.authStateChanges().listen((user) {
      if (user == null) {
        state = state.copyWith(isAuthenticated: false, clearUser: true);
        return;
      }

      final profile = UserProfile(
        userId: user.uid,
        name: user.isAnonymous
            ? 'Tamu Kelana'
            : user.displayName ?? user.email?.split('@').first ?? 'Kelana User',
        email: user.email ??
            (user.isAnonymous ? 'guest@kelana.app' : 'user@kelana.app'),
        photoUrl: user.photoURL,
        createdAt: user.metadata.creationTime?.toIso8601String() ??
            DateTime.now().toIso8601String(),
      );

      state = state.copyWith(
        isAuthenticated: true,
        user: profile,
      );
    });
  }

  Future<bool> login(String email, String password) async {
    clearError();
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      if (credential.user == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Login gagal. Coba lagi.',
        );
        return false;
      }

      state = state.copyWith(isLoading: false, isAuthenticated: true);
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message ?? 'Email atau password tidak valid.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan saat login.',
      );
      return false;
    }
  }

  Future<bool> register(String name, String email, String password) async {
    clearError();
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      if (credential.user != null) {
        await credential.user!.updateDisplayName(name.trim());
      }

      state = state.copyWith(isLoading: false, isAuthenticated: true);
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message ?? 'Registrasi gagal.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan saat mendaftar.',
      );
      return false;
    }
  }

  Future<bool> loginAsGuest() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final credential = await _auth.signInAnonymously();
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Gagal masuk sebagai tamu. Coba lagi.',
        );
        return false;
      }

      state = state.copyWith(
        isLoading: false,
        isAuthenticated: true,
        user: UserProfile(
          userId: firebaseUser.uid,
          name: 'Tamu Kelana',
          email: 'guest@kelana.app',
          createdAt: firebaseUser.metadata.creationTime?.toIso8601String() ??
              DateTime.now().toIso8601String(),
        ),
      );
      return true;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message ?? 'Gagal masuk sebagai tamu.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan saat masuk sebagai tamu.',
      );
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    clearError();
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final credential = await _authService.signInWithGoogle();
      if (credential == null) {
        state = state.copyWith(isLoading: false);
        return false;
      }

      state = state.copyWith(isLoading: false, isAuthenticated: true);
      return true;
    } on AuthServiceException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Terjadi kesalahan saat login Google.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _authService.signOut();
      state = AuthState(isAuthenticated: false);
    } on AuthServiceException catch (error) {
      final isStillAuthenticated = _auth.currentUser != null;
      state = AuthState(
        isAuthenticated: isStillAuthenticated,
        user: isStillAuthenticated ? state.user : null,
        errorMessage: error.message,
      );
    } on FirebaseAuthException catch (error) {
      final isStillAuthenticated = _auth.currentUser != null;
      state = AuthState(
        isAuthenticated: isStillAuthenticated,
        user: isStillAuthenticated ? state.user : null,
        errorMessage: error.message ?? 'Gagal keluar dari akun.',
      );
    } catch (_) {
      final isStillAuthenticated = _auth.currentUser != null;
      state = AuthState(
        isAuthenticated: isStillAuthenticated,
        user: isStillAuthenticated ? state.user : null,
        errorMessage: 'Terjadi kesalahan saat keluar dari akun.',
      );
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  void setError(String message) {
    state = state.copyWith(errorMessage: message);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
