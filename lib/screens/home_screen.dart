// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'dashboard_screen.dart';
import 'checkin/checkin_start.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int currentIndex = 0;

  // Added 'const' to the list to improve performance
  final List<Widget> pages = const [
    DashboardScreen(),
    CheckInStart(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Accessing the current page from the list
      body: pages[currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        // Best practice: specify selected and unselected colors to avoid confusion
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (currentIndex != index) {
            setState(() => currentIndex = index);
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: "Dashboard",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.health_and_safety),
            label: "Check-In",
          ),
        ],
      ),
    );
  }
}