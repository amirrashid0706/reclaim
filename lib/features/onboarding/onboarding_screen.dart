import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../core/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  bool _isLastPage = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReclaimTheme.background,
      body: Stack(
        children: [
          PageView(
            controller: _controller,
            onPageChanged: (index) {
              setState(() {
                _isLastPage = index == 3;
              });
            },
            children: const [
              _OnboardingPage(
                title: "Reclaim Your Time.",
                subtitle: "Social media isn't the enemy.\nLosing control is.",
              ),
              _OnboardingPage(
                title: "Scrolling is designed to keep you.",
                body: "Infinite feeds.\nEndless dopamine.\nHours gone without noticing.",
              ),
              _OnboardingPage(
                title: "Earn Your Scroll.",
                body: "Set your limit.\nWhen time runs out, complete a short challenge.\nUnlock more time intentionally.",
              ),
              _OnboardingPage(
                title: "What Reclaim Does",
                bulletPoints: [
                  "Track TikTok & Instagram usage",
                  "Set daily time limits",
                  "Lock apps when limit is reached",
                  "Unlock time through short challenges",
                  "Built-in countdown focus timer",
                  "Weekly progress stats",
                  "Difficulty modes (Soft / Strict / Beast)"
                ],
              ),
            ],
          ),
          Container(
            alignment: const Alignment(0, 0.75),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SmoothPageIndicator(
                  controller: _controller,
                  count: 4,
                  effect: const WormEffect(
                    spacing: 16,
                    dotColor: ReclaimTheme.accentGray,
                    activeDotColor: ReclaimTheme.primaryText,
                  ),
                ),
                if (_isLastPage)
                  ElevatedButton(
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('onboarding_complete', true);
                      if (context.mounted) {
                        Navigator.pushReplacementNamed(context, '/home');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ReclaimTheme.primaryText,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    ),
                    child: const Text(
                      "Get Started",
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  TextButton(
                    onPressed: () {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.ease,
                      );
                    },
                    child: const Text(
                      "Next",
                      style: TextStyle(color: ReclaimTheme.primaryText, fontSize: 16),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? body;
  final List<String>? bulletPoints;

  const _OnboardingPage({
    required this.title,
    this.subtitle,
    this.body,
    this.bulletPoints,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: ReclaimTheme.lightTheme.textTheme.displayLarge?.copyWith(
              height: 1.2,
            ),
          ),
          const SizedBox(height: 24),
          if (subtitle != null)
            Text(
              subtitle!,
              style: ReclaimTheme.lightTheme.textTheme.displayMedium,
            ),
          if (body != null)
            Text(
              body!,
              style: ReclaimTheme.lightTheme.textTheme.bodyLarge?.copyWith(fontSize: 20),
            ),
          if (bulletPoints != null)
            ...bulletPoints!.map(
              (point) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: ReclaimTheme.successGreen, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        point,
                        style: ReclaimTheme.lightTheme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
