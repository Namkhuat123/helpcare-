import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/main_navigation.dart';
import 'screens/onboarding_screen.dart';
import 'theme/app_colors.dart';

import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  
  // Bắt lỗi không xác định để tránh crash app (đặc biệt hữu ích khi test trên máy ảo với các plugin phần cứng như Pedometer)
  PlatformDispatcher.instance.onError = (error, stack) {
    print("Unhandled Exception caught: $error");
    return true; // Ngăn ứng dụng crash
  };
  
  // Khởi tạo thông báo (chỉ init và xin quyền ở đây)
  // Việc đặt lịch sẽ được thực hiện sau khi hoàn tất Onboarding
  final notificationService = NotificationService();
  await notificationService.init();
  await notificationService.requestPermissions();
  
  // Load cài đặt nhắc nhở từ bộ nhớ và áp dụng lịch
  await notificationService.loadAndApplyReminderSettings();
  
  SharedPreferences prefs = await SharedPreferences.getInstance();
  bool showOnboarding = !(prefs.getBool('onboarding_complete') ?? false);
  
  runApp(MyApp(showOnboarding: showOnboarding));
}

class MyApp extends StatelessWidget {
  final bool showOnboarding;
  
  const MyApp({super.key, required this.showOnboarding});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Food Calo App',
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryGreen),
        textTheme: GoogleFonts.quicksandTextTheme(
          Theme.of(context).textTheme,
        ),
        useMaterial3: true,
      ),
      home: showOnboarding ? const OnboardingScreen() : const MainNavigation(),
      routes: {
        '/onboarding': (context) => const OnboardingScreen(),
        '/home': (context) => const MainNavigation(),
      },
    );
  }
}