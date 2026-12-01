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

final appRouter = GoRouter(
  initialLocation: '/',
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
