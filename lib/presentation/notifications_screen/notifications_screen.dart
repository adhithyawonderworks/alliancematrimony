import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import '../browse_profiles_screen/browse_profiles_screen.dart';
import '../chat_screen/chat_conversation_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class NotificationLinkText extends StatefulWidget {
  const NotificationLinkText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<NotificationLinkText> createState() => _NotificationLinkTextState();
}

class _NotificationLinkTextState extends State<NotificationLinkText> {
  final Map<Uri, TapGestureRecognizer> _recognizers = {};

  @override
  void didUpdateWidget(NotificationLinkText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      for (final recognizer in _recognizers.values) {
        recognizer.dispose();
      }
      _recognizers.clear();
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  Future<void> _openLink(Uri uri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open link'),
        content: Text('Open this link outside the app?\n\n$uri'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('No application could open this link.');
      }
    } on Exception catch (error) {
      debugPrint('Unable to open notification link: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open this link.')),
        );
      }
    } on StateError catch (error) {
      debugPrint('Unable to open notification link: $error');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final style = widget.style;
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final match in RegExp(
      r'https?://[^\s<>"\x27]+',
      caseSensitive: false,
    ).allMatches(text)) {
      var end = match.end;
      while (end > match.start && '.,!?;:'.contains(text[end - 1])) {
        end--;
      }
      while (end > match.start &&
          text[end - 1] == ')' &&
          ')'.allMatches(text.substring(match.start, end)).length >
              '('.allMatches(text.substring(match.start, end)).length) {
        end--;
      }
      final link = text.substring(match.start, end);
      final uri = Uri.tryParse(link);
      if (uri == null || uri.host.isEmpty) continue;
      spans.add(TextSpan(text: text.substring(offset, match.start)));
      spans.add(
        TextSpan(
          text: link,
          style: const TextStyle(
            color: Color(0xFFC8556A),
            decoration: TextDecoration.underline,
          ),
          recognizer: _recognizers.putIfAbsent(
            uri,
            () => TapGestureRecognizer()..onTap = () => _openLink(uri),
          ),
        ),
      );
      offset = end;
    }
    spans.add(TextSpan(text: text.substring(offset)));
    return Text.rich(TextSpan(style: style, children: spans));
  }
}

bool openNotificationDestination(BuildContext context, String type) {
  final path = switch (type) {
    'new_interest' => AppRoutes.interestsScreen,
    'interest_accepted' || 'new_match' => AppRoutes.matchesScreen,
    'new_recommendation' => AppRoutes.dailyRecommendationsScreen,
    'email_verification_reminder' => AppRoutes.myProfileScreen,
    _ => null,
  };
  if (path == null) return false;
  context.push(path);
  return true;
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final SupabaseService _supabase = SupabaseService.instance;
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  int _loadVersion = 0;
  dynamic _notificationChannel;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _notificationChannel = _supabase.subscribeToNotifications(
      onNew: (_) {
        if (!mounted) return;
        _loadNotifications(showLoading: false);
      },
    );
  }

  @override
  void dispose() {
    _notificationChannel?.unsubscribe();
    super.dispose();
  }

  Future<void> _loadNotifications({bool showLoading = true}) async {
    final version = ++_loadVersion;
    if (showLoading) setState(() => _isLoading = true);

    try {
      await _supabase.ensureEmailVerificationReminder();
    } catch (error) {
      debugPrint('Unable to prepare email verification reminder: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to check email verification reminders.'),
          ),
        );
      }
    }
    try {
      final notifications = await _supabase.fetchNotifications();
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
        _loadFailed = false;
      });
    } catch (error) {
      debugPrint('Unable to load notifications: $error');
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _openNotification(Map<String, dynamic> item) async {
    final notificationId = (item['id'] ?? '').toString();
    if (item['is_read'] == false && notificationId.isNotEmpty) {
      final marked = await _supabase.markNotificationRead(notificationId);
      if (!mounted) return;
      if (marked) {
        setState(() => item['is_read'] = true);
      }
    }

    final type = item['type'] as String? ?? '';
    final data = item['data'] as Map<String, dynamic>? ?? const {};
    if (openNotificationDestination(context, type)) return;
    switch (type) {
      case 'new_message':
        await _openConversation(data);
      default:
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: NotificationLinkText(
              (item['title'] ?? 'Notification').toString(),
            ),
            content: NotificationLinkText(
              (item['body'] ?? item['message'] ?? '').toString(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('OK'),
              ),
            ],
          ),
        );
    }
  }

  Future<void> _snoozeEmailReminder() async {
    try {
      final saved = await _supabase.snoozeEmailVerificationReminder();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'We will remind you in 2 days.'
                : 'Your email is already verified.',
          ),
        ),
      );
      await _loadNotifications();
    } catch (error) {
      debugPrint('Unable to snooze email verification reminder: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to set the reminder. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _respondToContactRequest(
    Map<String, dynamic> item, {
    required bool approve,
  }) async {
    final data = item['data'] as Map<String, dynamic>? ?? const {};
    final requestId = (data['request_id'] ?? '').toString();
    if (requestId.isEmpty) return;
    final updated = await _supabase.respondToContactDetailsRequest(
      requestId: requestId,
      approve: approve,
    );
    if (!mounted) return;
    if (!updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update this request.')),
      );
      return;
    }
    setState(() {
      item['data'] = {...data, 'status': approve ? 'approved' : 'rejected'};
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          approve ? 'Contact details request approved.' : 'Request declined.',
        ),
      ),
    );
  }

  Future<void> _openConversation(Map<String, dynamic> data) async {
    final conversationId = (data['conversation_id'] ?? '').toString();
    final senderId = (data['sender_id'] ?? '').toString();
    if (conversationId.isEmpty || senderId.isEmpty) {
      context.push(AppRoutes.chatScreen);
      return;
    }
    final profileMap = await _supabase.fetchConnectedProfile(senderId);
    if (!mounted) return;
    final profile = MatrimonyProfile.fromMap({
      ...?profileMap,
      'user_id': senderId,
    });
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationScreen(
          conversationId: conversationId,
          name: profile.firstName.isEmpty ? 'Chat' : profile.displayName,
          avatarUrl: profile.imageUrl,
          isOnline: false,
          otherUserId: senderId,
        ),
      ),
    );
  }

  Future<void> _clearAllNotifications() async {
    final count = _notifications.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1520),
        title: const Text(
          'Clear all notifications?',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            color: Color(0xFFEEE0F0),
          ),
        ),
        content: Text(
          'This will permanently delete all $count notifications.',
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            color: Color(0xFFCCBDD0),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC8556A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _supabase.deleteAllNotifications();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to clear notifications: $error')),
      );
      return;
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to clear notifications: $error')),
      );
      return;
    }
    if (!mounted) return;

    _loadVersion++;
    setState(() => _notifications.clear());

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cleared $count notifications'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF4ADE80),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatTimestamp(String? isoString) {
    if (isoString == null || isoString.isEmpty) return 'Just now';
    try {
      final dt = DateTime.parse(isoString).toLocal();
      final diff = DateTime.now().difference(dt);

      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return 'Just now';
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop = GoRouter.of(context).canPop();
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !canPop) context.go(AppRoutes.browseProfilesScreen);
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: AppColors.text),
            onPressed: () {
              if (canPop) {
                context.pop();
              } else {
                context.go(AppRoutes.browseProfilesScreen);
              }
            },
          ),
          title: Text(
            'Notifications',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          centerTitle: false,
          actions: [
            if (!_isLoading && _notifications.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_sweep_rounded),
                tooltip: 'Clear all notifications',
                onPressed: _clearAllNotifications,
              ),
          ],
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFC8556A)),
              )
            : _loadFailed
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to load notifications.'),
                    TextButton(
                      onPressed: _loadNotifications,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : _notifications.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                itemCount: _notifications.length,
                itemBuilder: (context, index) {
                  final item = _notifications[index];
                  final title = (item['title'] ?? 'New update') as String;
                  final message =
                      (item['body'] ??
                              item['message'] ??
                              'You have a new update.')
                          as String;
                  final createdAt = item['created_at'] as String?;
                  final isUnread = item['is_read'] == false;
                  final type = (item['type'] ?? '').toString();
                  final data =
                      item['data'] as Map<String, dynamic>? ?? const {};
                  final canRespond =
                      type == 'contact_details_request' &&
                      (data['status'] ?? 'pending') == 'pending';

                  return InkWell(
                    onTap: () => _openNotification(item),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isUnread
                            ? AppColors.surface
                            : AppColors.surfaceDim,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isUnread
                              ? const Color(0xFFC8556A).withAlpha(100)
                              : AppColors.surfaceHigh,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(top: 5, right: 10),
                            decoration: BoxDecoration(
                              color: isUnread
                                  ? const Color(0xFFC8556A)
                                  : AppColors.muted2,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: NotificationLinkText(
                                        title,
                                        style: TextStyle(
                                          fontFamily: 'Plus Jakarta Sans',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.text,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatTimestamp(createdAt),
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                NotificationLinkText(
                                  message,
                                  style: TextStyle(
                                    fontFamily: 'Plus Jakarta Sans',
                                    fontSize: 12,
                                    color: AppColors.textSoft,
                                    height: 1.5,
                                  ),
                                ),
                                if (type == 'email_verification_reminder') ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      TextButton(
                                        onPressed: _snoozeEmailReminder,
                                        child: const Text(
                                          'Remind me in 2 days',
                                        ),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            openNotificationDestination(
                                              context,
                                              'email_verification_reminder',
                                            ),
                                        child: const Text('Verify email'),
                                      ),
                                    ],
                                  ),
                                ],
                                if (canRespond) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              _respondToContactRequest(
                                                item,
                                                approve: false,
                                              ),
                                          child: const Text('Reject'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () =>
                                              _respondToContactRequest(
                                                item,
                                                approve: true,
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
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 32,
                color: AppColors.muted2,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No new notifications yet',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your matches, interests, and profile activity will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                color: AppColors.muted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
