import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ommc_gabaritos/core/theme/app_theme.dart';
import 'package:ommc_gabaritos/firebase_options.dart';
import 'package:ommc_gabaritos/screens/exam_editor_screen.dart';
import 'package:ommc_gabaritos/screens/home_screen.dart';
import 'package:ommc_gabaritos/screens/login_screen.dart';
import 'package:ommc_gabaritos/screens/ranking_screen.dart';
import 'package:ommc_gabaritos/screens/review_screen.dart';
import 'package:ommc_gabaritos/screens/student_result_screen.dart';
import 'package:ommc_gabaritos/screens/upload_states_screen.dart';
import 'package:ommc_gabaritos/services/auth_service.dart';
import 'package:ommc_gabaritos/services/firestore_service.dart';
import 'package:ommc_gabaritos/state/app_controller.dart';
import 'package:ommc_gabaritos/widgets/ommc_components.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseEnabled = false;
  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      firebaseEnabled = true;
    } catch (e) {
      debugPrint('Firebase initialization skipped: $e');
      firebaseEnabled = false;
    }
  }

  runApp(OmmcGabaritosApp(firebaseEnabled: firebaseEnabled));
}

class OmmcGabaritosApp extends StatelessWidget {
  const OmmcGabaritosApp({
    super.key,
    required this.firebaseEnabled,
  });

  final bool firebaseEnabled;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppController>(
      create: (_) => AppController(
        firebaseEnabled: firebaseEnabled,
        authService: AuthService(firebaseEnabled: firebaseEnabled),
        firestoreService: FirestoreService(firebaseEnabled: firebaseEnabled),
      ),
      child: MaterialApp(
        title: 'OMMC Gabaritos',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _RootNavigator(),
      ),
    );
  }
}

class _RootNavigator extends StatelessWidget {
  const _RootNavigator();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    if (controller.isCheckingSession) {
      return const _SessionSplashScreen();
    }

    if (!controller.isAuthenticated) {
      return const LoginScreen();
    }

    return switch (controller.currentRoute) {
      AppRoute.home => const HomeScreen(),
      AppRoute.exams => const ExamEditorScreen(),
      AppRoute.uploadStates => const UploadStatesScreen(),
      AppRoute.review => const ReviewScreen(),
      AppRoute.ranking => const RankingScreen(),
      AppRoute.studentResult => const StudentResultScreen(),
    };
  }
}

class _SessionSplashScreen extends StatelessWidget {
  const _SessionSplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OmmcBrandMark(size: 72, borderRadius: 18, elevated: true),
            const SizedBox(height: 16),
            Text(
              'OMMC Gabaritos',
              style: AppTypography.display(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
