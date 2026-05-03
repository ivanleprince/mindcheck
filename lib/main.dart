// lib/main.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Screens
import 'screens/welcome_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/checkin/checkin_start.dart';
import 'screens/checkin/nlp_checkin_screen.dart';
import 'screens/feedback_screen.dart';

// Services
import 'services/scoring_service.dart';
import 'services/storage_service.dart';
import 'services/theme_service.dart';
import 'services/user_service.dart';
import 'services/api_service.dart';

void main() async {
  // 1. Ensure Flutter is ready
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Initialize local storage (SharedPreferences)
  final storage = StorageService();
  await storage.init();

  // 3. Create the services manually so we can link them before starting the app
  final apiService = ApiService();
  final userService = UserService(api: apiService);

  // 4. --- AUTO-LOGIN LOGIC ---
  // Look for a saved token from a previous session
  final token = await userService.getToken();
  if (token != null && token.isNotEmpty) {
    // Inject the token into the ApiService headers immediately
    apiService.setToken(token);
    
 
    debugPrint("Auto-Login: Token found and injected.");
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<ScoringService>(create: (_) => ScoringService()),
        Provider<StorageService>(create: (_) => storage),
        ChangeNotifierProvider<ThemeService>(create: (_) => ThemeService()),
        // Use the pre-created instances so they keep the token state
        Provider<ApiService>.value(value: apiService),
        Provider<UserService>.value(value: userService),
      ],
      child: const MindCheckApp(),
    ),
  );
}

class MindCheckApp extends StatelessWidget {
  const MindCheckApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = Provider.of<ThemeService>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MindCheck',
      themeMode: themeService.themeMode,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFF2196F3),
        scaffoldBackgroundColor: const Color(0xFFF0F7FF),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2196F3),
      ),
      initialRoute: '/welcome',
      routes: {
        '/welcome': (_) => const WelcomeScreen(),
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
        '/home': (_) => const DashboardScreen(), 
        '/checkin': (_) => const NlpCheckinScreen(),
        '/checkin-slider': (_) => const CheckInStart(),
        '/feedback': (_) => const FeedbackScreen(),
      },
    );
  }
}