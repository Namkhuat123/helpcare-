import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'dashboard_screen.dart';
import 'scanner_screen.dart';
import 'health_screen.dart';
import 'weight_tracking_screen.dart';
import 'chat_bot_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  final GlobalKey<DashboardScreenState> _dashboardKey = GlobalKey<DashboardScreenState>();
  final GlobalKey<WeightTrackingScreenState> _weightKey = GlobalKey<WeightTrackingScreenState>();

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      DashboardScreen(key: _dashboardKey),
      const ScannerScreen(),
      const HealthScreen(),
      WeightTrackingScreen(key: _weightKey),
    ];
  }

  void _onTabTapped(int index) {
    if (index == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatBotScreen()));
      return;
    }
    final realIndex = index > 2 ? index - 1 : index;
    setState(() => _currentIndex = realIndex);
    if (realIndex == 0) {
      _dashboardKey.currentState?.refresh();
    } else if (realIndex == 3) {
      _weightKey.currentState?.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex == 0 ? 0 : (_currentIndex == 1 ? 1 : (_currentIndex == 2 ? 3 : 4)),
        onTap: _onTabTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppColors.primaryGreen,
        unselectedItemColor: AppColors.textSecondary,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          const BottomNavigationBarItem(icon: Icon(Icons.camera_alt), label: 'Quét'),
          BottomNavigationBarItem(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: AppColors.primaryGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 28),
            ),
            label: '',
          ),
          const BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'Sức khỏe'),
          const BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: 'Tiến độ'),
        ],
      ),
    );
  }
}
