import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/app_localizations.dart';
import '../services/supabase_service.dart';
import '../presentation/my_profile_screen/my_profile_screen.dart';
import '../presentation/browse_profiles_screen/browse_profiles_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class _TabSpec {
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;
  final int? branchIndex;
  const _TabSpec({
    required this.labelKey,
    required this.icon,
    required this.selectedIcon,
    this.branchIndex,
  });
}

class AppNavigation extends StatefulWidget {
  final StatefulNavigationShell navigationShell;
  const AppNavigation({required this.navigationShell, super.key});

  @override
  State<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends State<AppNavigation>
    with SingleTickerProviderStateMixin {
  int _selectedVisualIndex = 0;
  final AppLocalizations _localizations = AppLocalizations();
  final SupabaseService _supabase = SupabaseService.instance;

  int _pendingInterestsCount = 0;
  late final AnimationController _heartController;

  static const List<_TabSpec> _tabs = [
    _TabSpec(
      labelKey: 'discover',
      icon: Icons.favorite_border_rounded,
      selectedIcon: Icons.favorite_rounded,
      branchIndex: 0,
    ),
    _TabSpec(
      labelKey: 'interests',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications_rounded,
      branchIndex: 1,
    ),
    _TabSpec(
      labelKey: 'matches',
      icon: Icons.people_outline_rounded,
      selectedIcon: Icons.people_rounded,
      branchIndex: 2,
    ),
    _TabSpec(
      labelKey: 'my_profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      branchIndex: 4,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      lowerBound: 0.94,
      upperBound: 1.06,
    )..repeat(reverse: true);
    _localizations.addListener(_onLanguageChanged);
    _loadPendingCount();
    _supabase.subscribeToInterests(onUpdate: _loadPendingCount);
  }

  @override
  void dispose() {
    _localizations.removeListener(_onLanguageChanged);
    _heartController.dispose();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant AppNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final branchIndex = widget.navigationShell.currentIndex;
    final tabIndex = _tabs.indexWhere((tab) => tab.branchIndex == branchIndex);
    if (tabIndex >= 0 && tabIndex != _selectedVisualIndex) {
      _selectedVisualIndex = tabIndex;
    } else if (branchIndex == 3) {
      _selectedVisualIndex = -1;
    }
  }

  Future<void> _loadPendingCount() async {
    final received = await _supabase.fetchReceivedInterests();
    final count = received.where((i) => i['status'] == 'pending').length;
    if (mounted) setState(() => _pendingInterestsCount = count);
  }

  Future<void> _openMessages() async {
    if (widget.navigationShell.currentIndex == 4 &&
        !await MyProfileScreen.savePendingEdits()) {
      return;
    }
    if (!mounted) return;
    setState(() => _selectedVisualIndex = -1);
    widget.navigationShell.goBranch(3);
  }

  Widget _buildTab(int index) {
    final tab = _tabs[index];
    final isActive = index == _selectedVisualIndex;
    final showBadge = index == 1 && _pendingInterestsCount > 0;
    return Expanded(
      child: GestureDetector(
        onTap: () async {
          if (widget.navigationShell.currentIndex == 4 &&
              tab.branchIndex != 4 &&
              !await MyProfileScreen.savePendingEdits()) {
            return;
          }
          if (!mounted) return;
          setState(() => _selectedVisualIndex = index);
          widget.navigationShell.goBranch(
            tab.branchIndex!,
            initialLocation: tab.branchIndex == 0 ||
                tab.branchIndex == 1 ||
                tab.branchIndex == 2,
          );
          if (tab.branchIndex == 0) {
            BrowseProfilesScreen.discoverTapped.value++;
          }
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0xFFC8556A).withAlpha(46)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      isActive ? tab.selectedIcon : tab.icon,
                      key: ValueKey(isActive),
                      size: 22,
                      color: isActive
                          ? const Color(0xFFC8556A)
                          : AppColors.muted2,
                    ),
                  ),
                  if (showBadge)
                    Positioned(
                      top: -4,
                      right: -6,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC8556A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                            _pendingInterestsCount > 99
                              ? '99+'
                              : '$_pendingInterestsCount',
                          style: const TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  color: isActive
                      ? const Color(0xFFC8556A)
                      : AppColors.muted2,
                ),
                child: Text(
                  tab.labelKey == 'matches'
                      ? 'Matches'
                      : _localizations.get(tab.labelKey),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecommendationsButton() {
    return SizedBox(
      width: 62,
      child: Center(
        child: AnimatedBuilder(
          animation: _heartController,
          builder: (context, child) =>
              Transform.scale(scale: _heartController.value, child: child),
          child: Tooltip(
            message: 'Messages',
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _openMessages,
                customBorder: const CircleBorder(),
                child: Ink(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFC8556A), Color(0xFFE8A87C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFC8556A).withAlpha(90),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.chat_bubble_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 12,
        left: 12,
        right: 12,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.surface.withAlpha(210),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: AppColors.line10, width: 1),
            ),
            child: Row(
              children: [
                _buildTab(0),
                _buildTab(1),
                _buildRecommendationsButton(),
                _buildTab(2),
                _buildTab(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
