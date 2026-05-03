// lib/screens/onboarding_screen.dart
import 'package:flutter/material.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pc = PageController();
  int _page = 0;

  final List<Map<String, dynamic>> pages = [
    {
      'title': 'Welcome to MindCheck',
      'body': 'Quick daily check-ins to monitor your wellbeing and substance risk.',
      'icon': Icons.health_and_safety
    },
    {
      'title': 'Private & Confidential',
      'body': 'Data is stored on your device. You can export or clear anytime.',
      'icon': Icons.lock
    },
    {
      'title': 'Actionable Tips',
      'body': 'Receive short tips and next steps after each check-in.',
      'icon': Icons.lightbulb
    }
  ];

  @override
  void dispose() {
    _pc.dispose(); // Best practice: dispose controllers to save memory
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: pages.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) {
                final p = pages[i];
                return Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        p['icon'] as IconData, 
                        size: 96, 
                        color: Theme.of(context).colorScheme.primary
                      ),
                      const SizedBox(height: 24),
                      Text(
                        p['title'] as String, 
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)
                      ),
                      const SizedBox(height: 12),
                      Text(
                        p['body'] as String, 
                        textAlign: TextAlign.center, 
                        style: const TextStyle(fontSize: 16)
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
            child: Row(
              children: [
                TextButton(
                  onPressed: () {
                    if (!mounted) return;
                    Navigator.pushReplacementNamed(context, '/home');
                  }, 
                  child: const Text('Skip')
                ),
                const Spacer(),
                Row(
                  children: List.generate(
                    pages.length, 
                    (i) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _page == i ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _page == i ? Theme.of(context).colorScheme.primary : Colors.grey,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: () {
                    if (_page == pages.length - 1) {
                      if (!mounted) return;
                      Navigator.pushReplacementNamed(context, '/home');
                    } else {
                      _pc.nextPage(
                        duration: const Duration(milliseconds: 300), 
                        curve: Curves.easeInOut
                      );
                    }
                  },
                  child: Text(_page == pages.length - 1 ? 'Start' : 'Next'),
                )
              ],
            ),
          )
        ]),
      ),
    );
  }
}