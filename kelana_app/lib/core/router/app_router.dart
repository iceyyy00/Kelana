import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../navigation/kelana_transitions.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/get_started_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/chat/plan_screen.dart';
import '../../features/places/recommendations_screen.dart';
import '../../features/itinerary/itinerary_detail_screen.dart';
import '../../features/saved/saved_itineraries_screen.dart';
import '../../features/saved/trips_screen.dart';
import '../../features/profile/profile_screen.dart';

class AuthRouterRefreshNotifier extends ChangeNotifier {
  AuthRouterRefreshNotifier() {
    if (_firebaseIsInitialized) {
      _subscription = FirebaseAuth.instance.authStateChanges().listen((_) {
        notifyListeners();
      });
    }
  }

  StreamSubscription<User?>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

bool get _firebaseIsInitialized {
  try {
    Firebase.app();
    return true;
  } catch (_) {
    return false;
  }
}

User? get _currentUser {
  if (!_firebaseIsInitialized) return null;
  return FirebaseAuth.instance.currentUser;
}

final authRouterRefreshNotifier = AuthRouterRefreshNotifier();

final appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: authRouterRefreshNotifier,
  redirect: (context, state) {
    final user = _currentUser;
    final location = state.matchedLocation;
    const publicRoutes = {
      '/',
      '/get-started',
      '/login',
      '/register',
    };

    if (user == null && !publicRoutes.contains(location)) {
      return '/login';
    }
    if (user != null &&
        (location == '/login' ||
            location == '/register' ||
            location == '/get-started')) {
      return '/home';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const SplashScreen(),
      ),
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const LoginScreen(),
      ),
    ),
    GoRoute(
      path: '/get-started',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const GetStartedScreen(),
      ),
    ),
    GoRoute(
      path: '/register',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const RegisterScreen(),
      ),
    ),
    GoRoute(
      path: '/home',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const HomeScreen(),
        tab: true,
      ),
    ),
    GoRoute(
      path: '/chat',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const PlanScreen(),
        tab: true,
      ),
    ),
    GoRoute(
      path: '/recommendations',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const RecommendationsScreen(),
      ),
    ),
    GoRoute(
      path: '/itinerary',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const ItineraryDetailScreen(),
      ),
    ),
    GoRoute(
      path: '/saved',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const SavedItinerariesScreen(),
        tab: true,
      ),
    ),
    GoRoute(
      path: '/trips',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const TripsScreen(),
        tab: true,
      ),
    ),
    GoRoute(
      path: '/profile',
      pageBuilder: (context, state) => kelanaPage(
        key: state.pageKey,
        child: const ProfileScreen(),
        tab: true,
      ),
    ),
  ],
);
