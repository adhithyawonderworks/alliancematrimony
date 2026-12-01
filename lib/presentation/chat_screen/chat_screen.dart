import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/app_localizations.dart';
import '../../services/supabase_service.dart';
import '../../widgets/paid_messaging_alert.dart';
import './chat_conversation_screen.dart';
import '../browse_profiles_screen/browse_profiles_screen.dart';
import '../browse_profiles_screen/profile_details_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class ChatConversation {
  final String id;
  final String name;
  final String avatarUrl;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final bool isOnline;
  final String otherUserId;

  const ChatConversation({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.lastMessage,
    required this.time,
    required this.unreadCount,
    required this.isOnline,
    required this.otherUserId,
  });
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final SupabaseService _supabase = SupabaseService.instance;
  final AppLocalizations _localizations = AppLocalizations();

  List<ChatConversation> _conversations = [];
  bool _isLoading = true;
  bool _isLoadingRequests = true;
  bool _showSearchBar = false;
  String _selectedInbox = 'chats';
  List<Map<String, dynamic>> _receivedRequests = [];
  List<Map<String, dynamic>> _sentRequests = [];
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  dynamic _conversationSubscription;
  dynamic _requestSubscription;

  @override
  void initState() {
    super.initState();
    _localizations.addListener(_onLanguageChanged);
    _loadConversations();
    _loadChatRequests();
    _subscribeToConversations();
    _subscribeToRequests();
  }

  @override
  void dispose() {
    _localizations.removeListener(_onLanguageChanged);
    _conversationSubscription?.unsubscribe();
    _requestSubscription?.unsubscribe();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadConversations() async {
    final raw = await _supabase.fetchConversations();
    final convs = raw.map((c) {
      final lastMsgAt = c['last_message_at'] != null
          ? DateTime.tryParse(c['last_message_at'] as String)
          : null;
      return ChatConversation(
        id: c['id'] as String,
        name: (c['other_name'] as String?) ?? 'Unknown',
        avatarUrl: (c['other_avatar'] as String?) ?? '',
        lastMessage: (c['last_message'] as String?) ?? '',
        time: lastMsgAt != null ? _relativeTime(lastMsgAt) : '',
        unreadCount: 0,
        isOnline: false,
        otherUserId: (c['other_user_id'] as String?) ?? '',
      );
    }).toList();

    if (mounted) {
      setState(() {
        _conversations = convs;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadChatRequests() async {
    final results = await Future.wait([
      _supabase.fetchChatRequests(received: true),
      _supabase.fetchChatRequests(received: false),
    ]);
    if (!mounted) return;
    setState(() {
      _receivedRequests = results[0];
      _sentRequests = results[1];
      _isLoadingRequests = false;
    });
  }

  void _subscribeToConversations() {
    _conversationSubscription = _supabase.subscribeToConversations(
      onUpdate: () {
        if (mounted) _loadConversations();
      },
    );
  }

  void _subscribeToRequests() {
    _requestSubscription = _supabase.subscribeToChatRequests(
      onUpdate: () {
        if (mounted) _loadChatRequests();
      },
    );
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays} days ago';
  }

  List<ChatConversation> get _filteredConversations {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _conversations;

    return _conversations.where((conversation) {
      final haystack = [
        conversation.name,
        conversation.lastMessage,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _toggleSearch() {
    setState(() {
      _showSearchBar = !_showSearchBar;
      if (!_showSearchBar) {
        _searchController.clear();
        _searchQuery = '';
        _searchFocusNode.unfocus();
      }
    });

    if (_showSearchBar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    }
  }

  Future<void> _requestChat(MatrimonyProfile profile) async {
    final status = await _supabase.requestChat(profile.id);
    if (!mounted) return;
    if (status == 'not_paid') {
      await showPaidMessagingAlert(context);
      return;
    }
    if (status == 'pending') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message request sent.')));
      await _loadChatRequests();
      return;
    }
    if (status == 'accepted') {
      final conversationId = await _supabase.getOrCreateConversation(
        profile.id,
      );
      if (!mounted || conversationId == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatConversationScreen(
            conversationId: conversationId,
            name: profile.displayName,
            avatarUrl: profile.imageUrl,
            isOnline: profile.isOnline,
            otherUserId: profile.id,
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to send a message request.')),
    );
  }

  void _openRequestProfile(Map<String, dynamic> request) {
    final userId = request['other_user_id'] as String? ?? '';
    final details = request['profile'] as Map<String, dynamic>? ?? {};
    final profile = MatrimonyProfile.fromMap({...details, 'user_id': userId});
    if (profile.id.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileDetailsScreen(
          profile: profile,
          hasInterest: false,
          onMessage: () => _requestChat(profile),
          onInterest: () async {},
        ),
      ),
    );
  }

  Future<void> _respondToRequest(
    Map<String, dynamic> request, {
    required bool accept,
  }) async {
    final success = await _supabase.respondToChatRequest(
      request['id'] as String,
      accept: accept,
    );
    if (!mounted) return;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update this message request.')),
      );
      return;
    }
    await Future.wait([_loadChatRequests(), if (accept) _loadConversations()]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          _buildBackground(),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                _buildInboxTabs(),
                Expanded(
                  child: switch (_selectedInbox) {
                    'received' => _buildRequestList(received: true),
                    'sent' => _buildRequestList(received: false),
                    _ => _buildConversationsList(),
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInboxTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          segments: [
            const ButtonSegment(
              value: 'chats',
              icon: Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: Text('Chats'),
            ),
            ButtonSegment(
              value: 'received',
              icon: const Icon(Icons.inbox_rounded, size: 16),
              label: Text(
                _receivedRequests
                        .where((request) => request['status'] == 'pending')
                        .isEmpty
                    ? 'Received'
                    : 'Received (${_receivedRequests.where((request) => request['status'] == 'pending').length})',
              ),
            ),
            const ButtonSegment(
              value: 'sent',
              icon: Icon(Icons.schedule_rounded, size: 16),
              label: Text('Sent'),
            ),
          ],
          selected: {_selectedInbox},
          showSelectedIcon: false,
          onSelectionChanged: (selection) {
            setState(() => _selectedInbox = selection.first);
            if (selection.first == 'received' || selection.first == 'sent') {
              _loadChatRequests();
            }
          },
          style: ButtonStyle(
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? Colors.white
                  : AppColors.textSoft,
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? const Color(0xFFC8556A)
                  : AppColors.surface,
            ),
            side: WidgetStateProperty.all(BorderSide(color: AppColors.border)),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestList({required bool received}) {
    if (_isLoadingRequests) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFC8556A)),
      );
    }
    final requests = received ? _receivedRequests : _sentRequests;
    final visible = received
        ? requests.where((request) => request['status'] == 'pending').toList()
        : requests.where((request) => request['status'] != 'accepted').toList();
    if (visible.isEmpty) {
      return Center(
        child: Text(
          received
              ? 'No message requests received'
              : 'No pending or declined requests',
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFFC8556A),
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        await _loadChatRequests();
        if (received) await _loadConversations();
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final request = visible[index];
          final profile = request['profile'] as Map<String, dynamic>? ?? {};
          final firstName = (profile['first_name'] ?? 'Member').toString();
          final lastName = (profile['last_name'] ?? '').toString();
          final name = [
            firstName,
            lastName,
          ].where((part) => part.trim().isNotEmpty).join(' ');
          final imageUrl = (profile['image_url'] ?? '').toString();
          final pending = request['status'] == 'pending';
          return Card(
            color: AppColors.surface,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  InkWell(
                    onTap: () => _openRequestProfile(request),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          foregroundImage: imageUrl.isEmpty
                              ? null
                              : CachedNetworkImageProvider(imageUrl),
                          child: imageUrl.isEmpty
                              ? const Icon(Icons.person_outline_rounded)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.isEmpty ? 'Member' : name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                received
                                    ? 'Message request · Tap to view profile'
                                    : pending
                                    ? 'Awaiting response'
                                    : 'Message request declined',
                                style: TextStyle(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                  if (received && pending) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                _respondToRequest(request, accept: false),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () =>
                                _respondToRequest(request, accept: true),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFC8556A),
                            ),
                            child: const Text('Accept'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBackground() {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -0.8),
            radius: 1.2,
            colors: AppColors.isLight
                ? [const Color(0xFFFFF1F4), AppColors.bg]
                : [const Color(0xFF2A0D1A), AppColors.bg],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Text(
            _localizations.get('chat_title'),
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _toggleSearch,
            icon: Icon(
              _showSearchBar ? Icons.search_off_rounded : Icons.search_rounded,
              color: AppColors.text,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationsList() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFC8556A)),
      );
    }

    final filtered = _filteredConversations;

    if (_conversations.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 56,
              color: AppColors.border,
            ),
            const SizedBox(height: 16),
            Text(
              'No conversations yet',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start chatting with your matches\nfrom the Browse screen',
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
      );
    }

    return Column(
      children: [
        if (_showSearchBar)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line20, width: 1),
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: (value) => setState(() => _searchQuery = value),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  color: AppColors.text,
                ),
                decoration: InputDecoration(
                  hintText: 'Search chats by name or message',
                  hintStyle: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFFC8556A),
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            color: AppColors.muted,
                          ),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            color: const Color(0xFFC8556A),
            backgroundColor: AppColors.surface,
            onRefresh: _loadConversations,
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 52,
                          color: AppColors.border,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No chats match your search',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: const Text(
                            'Clear search',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: Color(0xFFC8556A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final conv = filtered[index];
                      return _ConversationTile(
                        conversation: conv,
                        onAvatarTap: () => openChatMemberProfile(
                          context,
                          conv.otherUserId,
                          onMessage: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChatConversationScreen(
                                  conversationId: conv.id,
                                  name: conv.name,
                                  avatarUrl: conv.avatarUrl,
                                  isOnline: conv.isOnline,
                                  otherUserId: conv.otherUserId,
                                ),
                              ),
                            );
                          },
                        ),
                        onTap: () {
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (_) => ChatConversationScreen(
                                    conversationId: conv.id,
                                    name: conv.name,
                                    avatarUrl: conv.avatarUrl,
                                    isOnline: conv.isOnline,
                                    otherUserId: conv.otherUserId,
                                  ),
                                ),
                              )
                              .then((_) => _loadConversations());
                        },
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final ChatConversation conversation;
  final VoidCallback onTap;
  final VoidCallback onAvatarTap;

  const _ConversationTile({
    required this.conversation,
    required this.onTap,
    required this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: conversation.unreadCount > 0
              ? AppColors.surface
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: conversation.unreadCount > 0
              ? Border.all(color: AppColors.line10, width: 1)
              : null,
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onAvatarTap,
              child: Stack(
                children: [
                  ClipOval(
                    child: conversation.avatarUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: conversation.avatarUrl,
                            memCacheWidth: 160,
                            width: 52,
                            height: 52,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 52,
                              height: 52,
                              color: AppColors.surfaceHigh,
                            ),
                            errorWidget: (_, __, ___) => Container(
                              width: 52,
                              height: 52,
                              color: AppColors.surfaceHigh,
                              child: Icon(
                                Icons.person_rounded,
                                color: AppColors.muted2,
                              ),
                            ),
                          )
                        : Container(
                            width: 52,
                            height: 52,
                            color: AppColors.surfaceHigh,
                            child: Icon(
                              Icons.person_rounded,
                              color: AppColors.muted2,
                            ),
                          ),
                  ),
                  if (conversation.isOnline)
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.bg, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.name,
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 14,
                            fontWeight: conversation.unreadCount > 0
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: AppColors.text,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        conversation.time,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: conversation.unreadCount > 0
                              ? const Color(0xFFC8556A)
                              : AppColors.muted2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.lastMessage.isNotEmpty
                              ? conversation.lastMessage
                              : 'Start a conversation',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 12,
                            color: conversation.unreadCount > 0
                                ? AppColors.textSoft
                                : AppColors.muted2,
                            fontWeight: conversation.unreadCount > 0
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFC8556A),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${conversation.unreadCount}',
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
    );
  }
}
