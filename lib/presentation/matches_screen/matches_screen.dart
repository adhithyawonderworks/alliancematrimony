import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../widgets/profile_action_helpers.dart';
import '../../widgets/paid_messaging_alert.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../routes/app_routes.dart';
import '../../services/app_localizations.dart';
import '../../services/supabase_service.dart';
import '../chat_screen/chat_conversation_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen>
    with SingleTickerProviderStateMixin {
  final SupabaseService _supabase = SupabaseService.instance;
  final AppLocalizations _localizations = AppLocalizations();

  List<Map<String, dynamic>> _matches = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _showMatchHearts = false;
  RealtimeChannel? _channel;

  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _localizations.addListener(_onLanguageChanged);
    _loadMatches();
    _subscribeToInterests();
  }

  @override
  void dispose() {
    _animController.dispose();
    _localizations.removeListener(_onLanguageChanged);
    _channel?.unsubscribe();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadMatches() async {
    if (!mounted) return;
    if (_matches.isEmpty) setState(() => _isLoading = true);
    List<Map<String, dynamic>> data;
    try {
      data = await _supabase.fetchMatches(throwOnError: true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadFailed = _matches.isEmpty;
        });
      }
      return;
    }
    if (mounted) {
      _loadFailed = false;
      final previousIds = _matches
          .map((match) => (match['other_user_id'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
      final hasNewMatch =
          _matches.isNotEmpty &&
          data.any((match) {
            final id = (match['other_user_id'] ?? '').toString();
            return id.isNotEmpty && !previousIds.contains(id);
          });
      setState(() {
        _matches = data;
        _isLoading = false;
        _showMatchHearts = _showMatchHearts || hasNewMatch;
      });
      _animController.forward(from: 0);
    }
  }

  void _subscribeToInterests() {
    _channel = _supabase.subscribeToInterests(
      onUpdate: () {
        if (mounted) _loadMatches();
      },
    );
  }

  String _formatTimestamp(String? isoString) {
    if (isoString == null) return '';
    try {
      final dt = DateTime.parse(isoString).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _openChat(Map<String, dynamic> match) async {
    final otherUserId = match['other_user_id'] as String?;
    if (otherUserId == null) return;
    if (!await saveProfileForAction(context, otherUserId)) return;
    if (!mounted) return;
    if (!await _supabase.hasActivePremiumAccess()) {
      if (!mounted) return;
      await showPaidMessagingAlert(context);
      return;
    }

    final profile = match['profile'] as Map<String, dynamic>?;
    final firstName = profile?['first_name'] as String? ?? 'Match';
    final lastName = profile?['last_name'] as String? ?? '';
    final name = lastName.isNotEmpty ? '$firstName $lastName' : firstName;
    final imageUrl = profile?['image_url'] as String? ?? '';

    final conversationId = await _supabase.getOrCreateConversation(otherUserId);
    if (!mounted || conversationId == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(
          conversationId: conversationId,
          name: name,
          avatarUrl: imageUrl,
          isOnline: false,
          otherUserId: otherUserId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                Expanded(
                  child: _isLoading
                      ? _buildLoadingState()
                      : _loadFailed
                      ? _buildErrorState()
                      : _matches.isEmpty
                      ? _buildEmptyState()
                      : _buildMatchesList(),
                ),
              ],
            ),
          ),
          if (_showMatchHearts)
            _MatchHeartOverlay(
              onComplete: () {
                if (mounted) setState(() => _showMatchHearts = false);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC8556A), Color(0xFFE8A87C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Matches',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const Spacer(),
              if (_matches.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFC8556A), Color(0xFFB03050)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_matches.length}',
                    style: const TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Mutual connections — both of you said yes!',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchesList() {
    return RefreshIndicator(
      onRefresh: _loadMatches,
      color: const Color(0xFFC8556A),
      backgroundColor: AppColors.surface,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        itemCount: _matches.length,
        itemBuilder: (context, index) {
          final match = _matches[index];
          return _buildMatchCard(match, index);
        },
      ),
    );
  }

  Widget _buildMatchCard(Map<String, dynamic> match, int index) {
    final profile = match['profile'] as Map<String, dynamic>?;
    final firstName = profile?['first_name'] as String? ?? 'Unknown';
    final lastName = profile?['last_name'] as String? ?? '';
    final name = lastName.isNotEmpty ? '$firstName $lastName' : firstName;
    final imageUrl = profile?['image_url'] as String? ?? '';
    final isVerified = profile?['is_verified'] as bool? ?? false;
    final matchedAt = _formatTimestamp(match['updated_at'] as String?);

    final delay = index * 0.08;
    final animation = CurvedAnimation(
      parent: _animController,
      curve: Interval(
        delay.clamp(0.0, 0.9),
        (delay + 0.4).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, 24 * (1 - animation.value)),
        child: Opacity(opacity: animation.value, child: child),
      ),
      child: GestureDetector(
        onTap: () => _openChat(match),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFC8556A).withAlpha(51),
              width: 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                // Subtle gradient shimmer top-left
                Positioned(
                  top: -20,
                  left: -20,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFC8556A).withAlpha(18),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      // Avatar
                      GestureDetector(
                        onTap: () => openChatMemberProfile(
                          context,
                          (match['other_user_id'] ?? '').toString(),
                          onMessage: () => _openChat(match),
                        ),
                        child: Stack(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFC8556A),
                                    Color(0xFFE8A87C),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: imageUrl.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: CachedNetworkImage(
                                        imageUrl: imageUrl,
                                        memCacheWidth: 400,
                                        fit: BoxFit.cover,
                                        placeholder: (_, __) => Center(
                                          child: Icon(
                                            Icons.person_rounded,
                                            color: AppColors.muted,
                                            size: 28,
                                          ),
                                        ),
                                        errorWidget: (_, __, ___) => Center(
                                          child: Icon(
                                            Icons.person_rounded,
                                            color: AppColors.muted,
                                            size: 28,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: Icon(
                                        Icons.person_rounded,
                                        color: AppColors.muted,
                                        size: 28,
                                      ),
                                    ),
                            ),
                            // Match badge
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFC8556A),
                                      Color(0xFFE8A87C),
                                    ],
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.surface,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  color: Colors.white,
                                  size: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      // Info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                                if (isVerified) ...[
                                  const SizedBox(width: 4),
                                  const Tooltip(
                                    message: 'Photo accepted',
                                    child: Icon(
                                      Icons.verified_rounded,
                                      size: 14,
                                      color: Color(0xFF4A9EFF),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFC8556A,
                                    ).withAlpha(30),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.favorite_rounded,
                                        size: 10,
                                        color: Color(0xFFC8556A),
                                      ),
                                      const SizedBox(width: 3),
                                      const Text(
                                        'Matched',
                                        style: TextStyle(
                                          fontFamily: 'Plus Jakarta Sans',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFC8556A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (matchedAt.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    matchedAt,
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 11,
                                      color: AppColors.muted2,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Action buttons column
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Chat button
                          Tooltip(
                            message: 'Open chat',
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFC8556A),
                                    Color(0xFFB03050),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFC8556A,
                                    ).withAlpha(77),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.chat_bubble_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
      itemCount: 5,
      itemBuilder: (context, index) => _SkeletonMatchCard(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.muted2),
            const SizedBox(height: 16),
            Text(
              'Couldn\'t load your matches',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textSoft,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _loadMatches,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.line10),
              ),
              child: Icon(
                Icons.favorite_border_rounded,
                size: 36,
                color: AppColors.muted2,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No matches yet',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textSoft,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'When you and another person both accept each other\'s interest, they\'ll appear here as a match.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: AppColors.muted2,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () => context.go(AppRoutes.browseProfilesScreen),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC8556A), Color(0xFFB03050)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Browse Profiles',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchHeartOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const _MatchHeartOverlay({required this.onComplete});

  @override
  State<_MatchHeartOverlay> createState() => _MatchHeartOverlayState();
}

class _MatchHeartOverlayState extends State<_MatchHeartOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _hearts = [
    (x: 0.10, size: 72.0, delay: 0.00, color: Color(0xFFFF5470)),
    (x: 0.27, size: 96.0, delay: 0.08, color: Color(0xFFFF7991)),
    (x: 0.46, size: 66.0, delay: 0.02, color: Color(0xFFE43D62)),
    (x: 0.65, size: 104.0, delay: 0.12, color: Color(0xFFFF5470)),
    (x: 0.86, size: 78.0, delay: 0.04, color: Color(0xFFFF91A5)),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..forward().whenComplete(widget.onComplete);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final heart in _hearts)
                  _buildHeart(
                    heart,
                    constraints.maxWidth,
                    constraints.maxHeight,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeart(
    ({double x, double size, double delay, Color color}) heart,
    double width,
    double height,
  ) {
    final start = heart.delay;
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
    );
    final progress = animation.value;
    final opacity = progress < 0.16
        ? progress / 0.16
        : progress > 0.78
        ? (1 - progress) / 0.22
        : 1.0;
    return Positioned(
      left: width * heart.x - heart.size / 2,
      top: height * (1.0 - progress * 1.28),
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Icon(
          Icons.favorite_rounded,
          size: heart.size,
          color: heart.color,
          shadows: const [
            Shadow(
              color: Color(0xAA000000),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonMatchCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line10),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 14,
                  width: 120,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 11,
                  width: 80,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 20,
                  width: 70,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ],
      ),
    );
  }
}
