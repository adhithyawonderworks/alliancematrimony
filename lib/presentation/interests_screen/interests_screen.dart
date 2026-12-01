import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/app_localizations.dart';
import '../../services/supabase_service.dart';
import '../../widgets/paid_messaging_alert.dart';
import '../browse_profiles_screen/browse_profiles_screen.dart';
import '../browse_profiles_screen/profile_details_screen.dart';
import '../chat_screen/chat_conversation_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final AppLocalizations _localizations = AppLocalizations();
  final SupabaseService _supabase = SupabaseService.instance;

  List<Map<String, dynamic>> _receivedInterests = [];
  List<Map<String, dynamic>> _sentInterests = [];
  bool _isLoadingReceived = true;
  bool _isLoadingSent = true;
  String _receivedStatusFilter = 'pending';
  String _sentStatusFilter = 'pending';
  RealtimeChannel? _interestsChannel;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _localizations.addListener(_onLanguageChanged);
    _loadData();
    _subscribeToInterests();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      // Re-fetch latest status whenever the user switches tabs, so an
      // interest accepted elsewhere is reflected immediately even if the
      // realtime event was missed.
      if (_tabController.index == 0) {
        _loadReceived();
      } else {
        _loadSent();
      }
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _localizations.removeListener(_onLanguageChanged);
    _interestsChannel?.unsubscribe();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    await Future.wait([_loadReceived(), _loadSent()]);
  }

  Future<bool> _undoSentInterest(Map<String, dynamic> interest) async {
    final otherUserId = interest['other_user_id'] as String? ?? '';
    if (otherUserId.isEmpty) return false;
    final withdrawn = await _supabase.withdrawInterest(otherUserId);
    if (!mounted) return withdrawn;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (withdrawn) {
      setState(
        () => _sentInterests.removeWhere((i) => i['id'] == interest['id']),
      );
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          withdrawn
              ? 'Interest withdrawn'
              : 'Unable to undo this interest. It may already be answered.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    return withdrawn;
  }

  void _openProfile(Map<String, dynamic> interest, {bool received = false}) {
    final otherUserId = interest['other_user_id'] as String? ?? '';
    final profileMap = interest['profile'] as Map<String, dynamic>? ?? {};
    final profile = MatrimonyProfile.fromMap({
      ...profileMap,
      'user_id': otherUserId,
    });
    if (profile.id.isEmpty) return;
    final interestId = interest['id'] as String? ?? '';
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileDetailsScreen(
          profile: profile,
          hasInterest: !received,
          receivedStatus: received
              ? (interest['status'] as String? ?? 'pending')
              : null,
          onAccept: received ? () => _acceptInterest(interestId) : null,
          onDecline: received ? () => _declineInterest(interestId) : null,
          onMessage: () => _messageProfile(profile),
          onInterest: () async {
            if (!received) await _undoSentInterest(interest);
          },
        ),
      ),
    );
  }

  Future<void> _messageProfile(MatrimonyProfile profile) async {
    if (!await _supabase.hasActivePremiumAccess()) {
      if (!mounted) return;
      await showPaidMessagingAlert(context);
      return;
    }
    final conversationId = await _supabase.getOrCreateConversation(profile.id);
    if (!mounted || conversationId == null) return;
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationScreen(
          conversationId: conversationId,
          name: profile.displayName,
          avatarUrl: profile.imageUrl,
          isOnline: false,
          otherUserId: profile.id,
        ),
      ),
    );
  }

  Future<void> _loadReceived() async {
    if (!mounted) return;
    setState(() => _isLoadingReceived = true);
    final data = await _supabase.fetchReceivedInterests();
    if (mounted) {
      setState(() {
        _receivedInterests = data;
        _isLoadingReceived = false;
      });
    }
  }

  Future<void> _loadSent() async {
    if (!mounted) return;
    setState(() => _isLoadingSent = true);
    final data = await _supabase.fetchSentInterests();
    if (mounted) {
      setState(() {
        _sentInterests = data;
        _isLoadingSent = false;
      });
    }
  }

  void _subscribeToInterests() {
    _interestsChannel = _supabase.subscribeToInterests(
      onUpdate: () {
        if (mounted) _loadData();
      },
    );
  }

  Future<void> _acceptInterest(String interestId) async {
    final success = await _supabase.acceptInterest(interestId);
    if (!mounted) return;
    if (success) {
      setState(() {
        final idx = _receivedInterests.indexWhere((i) => i['id'] == interestId);
        if (idx != -1) {
          _receivedInterests[idx] = {
            ..._receivedInterests[idx],
            'status': 'accepted',
          };
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _localizations.get('interest_accepted'),
            style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
          ),
          backgroundColor: const Color(0xFF2D7A4F),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  Future<void> _declineInterest(String interestId) async {
    final success = await _supabase.declineInterest(interestId);
    if (!mounted) return;
    if (success) {
      setState(() {
        final idx = _receivedInterests.indexWhere((i) => i['id'] == interestId);
        if (idx != -1) {
          _receivedInterests[idx] = {
            ..._receivedInterests[idx],
            'status': 'declined',
          };
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _localizations.get('interest_declined'),
            style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
          ),
          backgroundColor: AppColors.border,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [_buildReceivedTab(), _buildSentTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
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
                _localizations.get('interests_title'),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Manage your connections and discover matches',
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

  Widget _buildTabBar() {
    final receivedCount = _receivedInterests
        .where((i) => i['status'] == 'pending')
        .length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line10),
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFC8556A), Color(0xFFB03050)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          labelColor: Colors.white,
          unselectedLabelColor: AppColors.muted2,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.inbox_rounded, size: 15),
                  const SizedBox(width: 6),
                  Text(_localizations.get('received')),
                  if (receivedCount > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFC8556A).withAlpha(51),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$receivedCount',
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC8556A),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.send_rounded, size: 15),
                  const SizedBox(width: 6),
                  Text(_localizations.get('sent')),
                  if (_sentInterests.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8A87C).withAlpha(51),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${_sentInterests.length}',
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFE8A87C),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceivedTab() {
    if (_isLoadingReceived) return _buildLoadingState();
    final filtered = _receivedInterests
        .where((interest) => interest['status'] == _receivedStatusFilter)
        .toList();
    return Column(
      children: [
        _buildStatusFilters(
          value: _receivedStatusFilter,
          labels: const {
            'pending': 'Pending',
            'accepted': 'Accepted',
            'declined': 'Rejected',
          },
          onChanged: (value) => setState(() => _receivedStatusFilter = value),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyState(
                  icon: Icons.inbox_rounded,
                  title:
                      'No ${_receivedStatusFilter == 'declined' ? 'rejected' : _receivedStatusFilter} interests',
                  subtitle: 'Interests in this status will appear here.',
                )
              : RefreshIndicator(
                  onRefresh: _loadReceived,
                  color: const Color(0xFFC8556A),
                  backgroundColor: AppColors.surface,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final interest = filtered[index];
                      return _InterestCard(
                        interest: interest,
                        isReceived: true,
                        formatTimestamp: _formatTimestamp,
                        onAccept: () =>
                            _acceptInterest(interest['id'] as String),
                        onDecline: () =>
                            _declineInterest(interest['id'] as String),
                        onTap: () => _openProfile(interest, received: true),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSentTab() {
    if (_isLoadingSent) return _buildLoadingState();
    final filtered = _sentInterests
        .where((interest) => interest['status'] == _sentStatusFilter)
        .toList();
    return Column(
      children: [
        _buildStatusFilters(
          value: _sentStatusFilter,
          labels: const {
            'pending': 'Pending',
            'accepted': 'Accepted',
            'declined': 'Declined',
          },
          onChanged: (value) => setState(() => _sentStatusFilter = value),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyState(
                  icon: Icons.send_rounded,
                  title:
                      'No ${_sentStatusFilter == 'declined' ? 'declined' : _sentStatusFilter} interests',
                  subtitle: 'Interests in this status will appear here.',
                )
              : RefreshIndicator(
                  onRefresh: _loadSent,
                  color: const Color(0xFFC8556A),
                  backgroundColor: AppColors.surface,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final interest = filtered[index];
                      return _InterestCard(
                        interest: interest,
                        isReceived: false,
                        formatTimestamp: _formatTimestamp,
                        onAccept: () {},
                        onDecline: () {},
                        onUndo: () => _undoSentInterest(interest),
                        onTap: () => _openProfile(interest),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStatusFilters({
    required String value,
    required Map<String, String> labels,
    required ValueChanged<String> onChanged,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: value == entry.key,
                selectedColor: const Color(0xFFC8556A).withAlpha(45),
                labelStyle: TextStyle(
                  color: value == entry.key
                      ? const Color(0xFFC8556A)
                      : AppColors.text,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      itemCount: 4,
      itemBuilder: (context, index) => _SkeletonCard(),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.line10),
              ),
              child: Icon(icon, size: 32, color: AppColors.muted2),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textSoft,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: AppColors.muted2,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InterestCard extends StatelessWidget {
  final Map<String, dynamic> interest;
  final bool isReceived;
  final String Function(String?) formatTimestamp;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback? onUndo;
  final VoidCallback? onTap;

  const _InterestCard({
    required this.interest,
    required this.isReceived,
    required this.formatTimestamp,
    required this.onAccept,
    required this.onDecline,
    this.onUndo,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final profile = interest['profile'] as Map<String, dynamic>?;
    final status = interest['status'] as String? ?? 'pending';
    final timestamp = formatTimestamp(interest['created_at'] as String?);
    final firstName = profile?['first_name'] as String? ?? 'Unknown';
    final lastName = profile?['last_name'] as String? ?? '';
    final displayName = lastName.isNotEmpty
        ? '$firstName $lastName'
        : firstName;
    final imageUrl = profile?['image_url'] as String? ?? '';
    final isVerified = profile?['is_verified'] as bool? ?? false;
    final message = interest['message'] as String? ?? '';

    Color statusColor;
    IconData statusIcon;
    String statusLabel;
    switch (status) {
      case 'accepted':
        statusColor = const Color(0xFF2D7A4F);
        statusIcon = Icons.check_circle_rounded;
        statusLabel = 'Accepted';
        break;
      case 'declined':
        statusColor = AppColors.muted2;
        statusIcon = Icons.cancel_rounded;
        statusLabel = 'Declined';
        break;
      default:
        statusColor = const Color(0xFFE8A87C);
        statusIcon = Icons.schedule_rounded;
        statusLabel = isReceived ? 'Awaiting response' : 'Pending';
    }

    final isPendingReceived = isReceived && status == 'pending';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isPendingReceived ? AppColors.surface : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isPendingReceived
              ? const Color(0xFFC8556A).withAlpha(100)
              : status == 'accepted'
              ? const Color(0xFF2D7A4F).withAlpha(77)
              : AppColors.line10,
          width: isPendingReceived ? 1.5 : 1,
        ),
        boxShadow: isPendingReceived
            ? [
                BoxShadow(
                  color: const Color(0xFFC8556A).withAlpha(25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile photo
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      children: [
                        imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                memCacheWidth: 240,
                                width: 72,
                                height: 80,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  width: 72,
                                  height: 80,
                                  color: AppColors.surfaceHigh,
                                  child: Icon(
                                    Icons.person_rounded,
                                    color: AppColors.muted2,
                                    size: 28,
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  width: 72,
                                  height: 80,
                                  color: AppColors.surfaceHigh,
                                  child: Icon(
                                    Icons.person_rounded,
                                    color: AppColors.muted2,
                                    size: 28,
                                  ),
                                ),
                              )
                            : Container(
                                width: 72,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceHigh,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  Icons.person_rounded,
                                  color: AppColors.muted2,
                                  size: 28,
                                ),
                              ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Profile info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isVerified)
                              const Tooltip(
                                message: 'Photo accepted',
                                child: Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Color(0xFF1A4A8A),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.all(3),
                                      child: Icon(
                                        Icons.verified_rounded,
                                        size: 12,
                                        color: Color(0xFF60A5FA),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const SizedBox(height: 6),
                        // Timestamp + status row
                        Row(
                          children: [
                            if (isPendingReceived)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC8556A).withAlpha(30),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(
                                      0xFFC8556A,
                                    ).withAlpha(60),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.schedule_rounded,
                                      size: 10,
                                      color: Color(0xFFC8556A),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      timestamp,
                                      style: const TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFC8556A),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else ...[
                              Icon(
                                isReceived
                                    ? Icons.call_received_rounded
                                    : Icons.send_rounded,
                                size: 11,
                                color: isReceived
                                    ? const Color(0xFFC8556A)
                                    : const Color(0xFFE8A87C),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                timestamp,
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withAlpha(31),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    statusIcon,
                                    size: 10,
                                    color: statusColor,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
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
            // Message if present
            if (message.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.format_quote_rounded,
                      size: 14,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 12,
                          color: AppColors.textSoft,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!isReceived && status == 'pending' && onUndo != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 38,
                child: OutlinedButton.icon(
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Undo interest'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC8556A),
                    side: const BorderSide(color: Color(0xFFC8556A)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
            // Accept / Decline actions for pending received interests
            if (isReceived && status == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: onDecline,
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.line20, width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppColors.muted,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Decline',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: onAccept,
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFC8556A), Color(0xFFB03050)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Accept',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      height: 110,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 14,
                    width: 120,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 11,
                    width: 160,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 11,
                    width: 100,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
