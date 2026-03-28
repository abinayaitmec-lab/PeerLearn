import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/main_screen.dart';
import 'screens/teach_skills_screen.dart';
import 'screens/learn_skills_screen.dart';
import 'screens/matched_peers_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'services/local_notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await Supabase.initialize(
    url: 'https://pstoxitzomjkulahioal.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBzdG94aXR6b21qa3VsYWhpb2FsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA4MjIzMTYsImV4cCI6MjA4NjM5ODMxNn0.mtTWRiVmEaykIsJVqr98oB8FcLqEMJ9M5ZGCZwdrIRs',
  );

  try {
    await LocalNotificationService.initialize();
    await LocalNotificationService.requestPermissions();
    await LocalNotificationService.scheduleDailyMorningLearningSuggestion();
  } catch (error) {
    debugPrint('Local notification init failed: $error');
  }

  runApp(const PeerLearnApp());
}

class PeerLearnApp extends StatelessWidget {
  const PeerLearnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PeerLearn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/onboarding': (context) => const OnboardingScreen(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/profile_setup': (context) => const ProfileSetupScreen(),
        '/home': (context) => const MainScreen(),
        '/teach': (context) => const TeachSkillsScreen(),
        '/learn': (context) => const LearnSkillsScreen(),
        '/matched_peers': (context) => const MatchedPeersScreen(),
      },
    );
  }
}
