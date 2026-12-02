import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/analytics/presentation/screens/analytics_screen.dart';
import '../../../features/dashboard/presentation/providers/dashboard_provider.dart';
import '../../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../../features/tasks/presentation/screens/task_dashboard_screen.dart';
import '../../../features/habits/presentation/screens/habit_dashboard_screen.dart';
import '../../../features/planner/presentation/screens/planner_screen.dart';
import '../../../features/social/presentation/screens/social_hub_screen.dart';
import '../../../features/timer/presentation/screens/timer_screen.dart';
import '../../../features/profile/presentation/screens/profile_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;

  void _onSelectIndex(int index) {
    if (index == 0 && _currentIndex != 0) {
      ref.invalidate(dashboardSummaryProvider);
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(
        onNavigateToTasks: () => _onSelectIndex(1),
        onNavigateToHabits: () => _onSelectIndex(2),
        onNavigateToTimer: () => _onSelectIndex(3),
        onNavigateToAnalytics: () => _onSelectIndex(4),
        onNavigateToPlanner: () => _onSelectIndex(5),
      ),
      const TaskDashboardScreen(),
      const HabitDashboardScreen(),
      const TimerScreen(),
      const AnalyticsScreen(),
      const PlannerScreen(),
      const SocialHubScreen(),
      const ProfileScreen(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isMobile = width < 600;
        final isDesktop = width >= 1024;

        if (isMobile) {
          return Scaffold(
            body: screens[_currentIndex],
            bottomNavigationBar: BottomNavigationBar(
              backgroundColor: const Color(0xFF121026),
              selectedItemColor: const Color(0xFF6C5CE7),
              unselectedItemColor: Colors.white54,
              type: BottomNavigationBarType.fixed,
              selectedFontSize: 11,
              unselectedFontSize: 10,
              currentIndex: _currentIndex,
              onTap: _onSelectIndex,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_rounded),
                  label: 'Dashboard',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.check_circle_outline),
                  label: 'Tasks',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.repeat),
                  label: 'Habits',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.timer),
                  label: 'Timer',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Analytics',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.calendar_month_rounded),
                  label: 'Planner',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.groups_rounded),
                  label: 'Social',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFF121026),
          body: Row(
            children: [
              NavigationRail(
                backgroundColor: const Color(0xFF161332),
                extended: isDesktop,
                selectedIndex: _currentIndex,
                onDestinationSelected: _onSelectIndex,
                labelType: isDesktop
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                selectedIconTheme:
                    const IconThemeData(color: Color(0xFF6C5CE7)),
                unselectedIconTheme: const IconThemeData(color: Colors.white54),
                selectedLabelTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelTextStyle:
                    const TextStyle(color: Colors.white54),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: isDesktop
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.track_changes,
                                color: Color(0xFF00D9C0), size: 24),
                            SizedBox(width: 8),
                            Text(
                              'Mind On Track',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        )
                      : const Icon(Icons.track_changes,
                          color: Color(0xFF00D9C0), size: 28),
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.dashboard_rounded),
                    label: Text('Dashboard'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.check_circle_outline),
                    label: Text('Tasks'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.repeat),
                    label: Text('Habits'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.timer),
                    label: Text('Timer'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.bar_chart_rounded),
                    label: Text('Analytics'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.calendar_month_rounded),
                    label: Text('Planner'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.groups_rounded),
                    label: Text('Social'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.person_outline),
                    label: Text('Profile'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1, color: Colors.white12),
              Expanded(child: screens[_currentIndex]),
            ],
          ),
        );
      },
    );
  }
}
