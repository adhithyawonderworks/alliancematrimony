import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/content_safety.dart';
import '../../services/supabase_service.dart';
import '../../widgets/paid_messaging_alert.dart';
import '../browse_profiles_screen/browse_profiles_screen.dart';
import '../browse_profiles_screen/profile_details_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

String formatChatTimestamp(DateTime timestamp) {
  final local = timestamp.toLocal();
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(local.day)}/${twoDigits(local.month)}/'
      '${local.year.toString().padLeft(4, '0')} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}:${twoDigits(local.second)}';
}

Future<void> openDiscoverProfileChat(
  BuildContext context,
  MatrimonyProfile profile,
) async {
  final service = SupabaseService.instance;
  final status = await service.requestChat(profile.id);
  if (!context.mounted) return;
  if (status == 'not_paid') {
    await showPaidMessagingAlert(context);
    return;
  }
  if (status != 'accepted') {
    final message = status == 'pending'
        ? 'Message request sent.'
        : 'Unable to send a message request.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    return;
  }
  final id = await service.getOrCreateConversation(profile.id);
  if (!context.mounted) return;
  if (id == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open the conversation.')),
    );
    return;
  }
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => ChatConversationScreen(
        conversationId: id,
        name: profile.displayName,
        avatarUrl: profile.imageUrl,
        isOnline: profile.isOnline,
        otherUserId: profile.id,
      ),
    ),
  );
}

Future<void> openChatMemberProfile(
  BuildContext context,
  String userId, {
  required VoidCallback onMessage,
}) async {
  if (userId.isEmpty) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile is unavailable.')));
    return;
  }
  final service = SupabaseService.instance;
  final data = await service.fetchConnectedProfile(userId);
  if (!context.mounted) return;
  if (data == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not load this profile.')),
    );
    return;
  }
  final profile = MatrimonyProfile.fromMap({...data, 'user_id': userId});
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (detailsContext) => ProfileDetailsScreen(
        profile: profile,
        hasInterest: false,
        onMessage: () {
          Navigator.of(detailsContext).pop();
          onMessage();
        },
        onInterest: () async {
          final sent = await service.hasSentInterest(userId);
          final success = sent
              ? await service.withdrawInterest(userId)
              : await service.sendInterest(userId);
          if (!detailsContext.mounted) return;
          if (!success) {
            ScaffoldMessenger.of(detailsContext).showSnackBar(
              const SnackBar(content: Text('Unable to update interest.')),
            );
          }
        },
      ),
    ),
  );
}

class ChatMessage {
  final String id;
  final String text;
  final bool isMe;
  final String time;
  final bool isRead;
  final bool isEdited;
  final bool isDeleted;
  final DateTime? createdAt;

  static const Duration editWindow = Duration(minutes: 1);

  bool get canModify =>
      isMe &&
      !isDeleted &&
      createdAt != null &&
      DateTime.now().difference(createdAt!) < editWindow;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.isMe,
    required this.time,
    this.isRead = false,
    this.isEdited = false,
    this.isDeleted = false,
    this.createdAt,
  });

  ChatMessage copyWith({
    String? id,
    String? text,
    bool? isRead,
    bool? isEdited,
    bool? isDeleted,
  }) => ChatMessage(
    id: id ?? this.id,
    text: text ?? this.text,
    isMe: isMe,
    time: time,
    isRead: isRead ?? this.isRead,
    isEdited: isEdited ?? this.isEdited,
    isDeleted: isDeleted ?? this.isDeleted,
    createdAt: createdAt,
  );
}

class ChatConversationScreen extends StatefulWidget {
  final String conversationId;
  final String name;
  final String avatarUrl;
  final bool isOnline;

  /// The other participant's user_id — used to create/fetch the Supabase conversation
  final String? otherUserId;

  const ChatConversationScreen({
    super.key,
    required this.conversationId,
    required this.name,
    required this.avatarUrl,
    required this.isOnline,
    this.otherUserId,
  });

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SupabaseService _supabase = SupabaseService.instance;

  final List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isOtherUserBlocked = false;
  bool _limitDialogShown = false;
  bool _message45NoticeShown = false;
  String? _supabaseConversationId;
  dynamic _messageSubscription;

  @override
  void initState() {
    super.initState();
    _initConversation();
    _loadBlockedState();
  }

  Future<void> _loadBlockedState() async {
    final otherUserId = widget.otherUserId;
    if (otherUserId == null) return;
    final blockedIds = await _supabase.fetchBlockedUserIds();
    if (mounted) {
      setState(() => _isOtherUserBlocked = blockedIds.contains(otherUserId));
    }
  }

  Future<void> _initConversation() async {
    String? convId;

    // If we have a real Supabase conversation id (UUID format), use it directly
    if (widget.otherUserId != null) {
      convId = await _supabase.getOrCreateConversation(widget.otherUserId!);
    } else if (_isUuid(widget.conversationId)) {
      convId = widget.conversationId;
    }

    if (convId != null) {
      _supabaseConversationId = convId;
      await _loadMessages(convId);
      _subscribeToMessages(convId);
      // Catch anything that arrived between the load and the subscription.
      await _loadMessages(convId);
    } else {
      // Fallback: no Supabase conversation, just show empty state
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isUuid(String s) {
    final uuidRegex = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    return uuidRegex.hasMatch(s);
  }

  Future<void> _loadMessages(String convId) async {
    final raw = await _supabase.fetchMessages(convId);
    final currentUid = _supabase.currentUserId;
    final msgs = raw.map((m) {
      final dt = DateTime.tryParse('${m['created_at'] ?? ''}');
      if (dt == null) debugPrint('Message has an invalid creation timestamp.');
      return ChatMessage(
        id: m['id'] as String,
        text: m['content'] as String,
        isMe: m['sender_id'] == currentUid,
        time: dt == null ? 'Time unavailable' : formatChatTimestamp(dt),
        isRead: m['is_read'] == true,
        isEdited: m['edited_at'] != null,
        isDeleted: m['deleted_at'] != null,
        createdAt: dt,
      );
    }).toList();

    if (mounted) {
      setState(() {
        _messages
          ..clear()
          ..addAll(msgs);
        _isLoading = false;
      });
      _scrollToBottom();
      await _supabase.markReceivedMessagesRead(convId);
      await _checkMessageMilestones();
    }
  }

  void _subscribeToMessages(String convId) {
    _messageSubscription = _supabase.subscribeToMessages(
      conversationId: convId,
      onNewMessage: (msg) {
        final currentUid = _supabase.currentUserId;
        // Avoid duplicating messages we sent ourselves (already added optimistically)
        if (msg['sender_id'] == currentUid) return;
        if (_messages.any((m) => m.id == msg['id'])) return;
        final dt = DateTime.tryParse('${msg['created_at'] ?? ''}');
        if (dt == null) {
          debugPrint('Message has an invalid creation timestamp.');
        }
        final chatMsg = ChatMessage(
          id: msg['id'] as String,
          text: msg['content'] as String,
          isMe: false,
          time: dt == null ? 'Time unavailable' : formatChatTimestamp(dt),
          createdAt: dt,
          isRead: false,
        );
        if (mounted) {
          setState(() => _messages.add(chatMsg));
          _scrollToBottom();
          _supabase.markReceivedMessagesRead(convId);
          unawaited(_checkMessageMilestones());
        }
      },
      onMessageUpdated: (msg) {
        if (!mounted) return;
        final messageId = msg['id'] as String?;
        setState(() {
          final index = _messages.indexWhere(
            (message) => message.id == messageId,
          );
          if (index >= 0) {
            final deleted = msg['deleted_at'] != null;
            _messages[index] = _messages[index].copyWith(
              text: deleted ? '' : msg['content'] as String?,
              isRead: msg['is_read'] == true,
              isEdited: msg['edited_at'] != null,
              isDeleted: deleted,
            );
          }
        });
      },
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _messageSubscription?.unsubscribe();
    super.dispose();
  }

  void _showMessageActions(ChatMessage message) {
    if (!message.canModify || message.id.startsWith('temp_')) {
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy'),
              onTap: () {
                Navigator.pop(sheetContext);
                Clipboard.setData(ClipboardData(text: message.text));
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(sheetContext);
                _editMessage(message);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
              title: const Text(
                'Delete for everyone',
                style: TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _deleteMessage(message);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editMessage(ChatMessage message) async {
    final controller = TextEditingController(text: message.text);
    final newText = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit message'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: null,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newText == null || newText.isEmpty || newText == message.text) return;
    if (!mounted) return;
    final verdict = ContentSafety.checkMessage(newText);
    if (!verdict.isOk) {
      unawaited(
        _supabase.reportSuspiciousActivity(
          'blocked_${verdict.issue!.name}',
          newText,
        ),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(verdict.message)));
      return;
    }
    final updated = await _supabase.editMessage(
      messageId: message.id,
      content: newText,
    );
    if (!mounted) return;
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not edit. Messages can only be edited within 1 minute.',
          ),
        ),
      );
      return;
    }
    setState(() {
      final index = _messages.indexWhere((m) => m.id == message.id);
      if (index >= 0) {
        _messages[index] = _messages[index].copyWith(
          text: newText,
          isEdited: true,
        );
      }
    });
  }

  Future<void> _deleteMessage(ChatMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete for everyone?'),
        content: const Text(
          'This message will be removed for you and the other person.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await _supabase.deleteMessageForEveryone(message.id);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not delete. Messages can only be deleted within 1 minute.',
          ),
        ),
      );
      return;
    }
    setState(() {
      final index = _messages.indexWhere((m) => m.id == message.id);
      if (index >= 0) {
        _messages[index] = _messages[index].copyWith(text: '', isDeleted: true);
      }
    });
  }

  final RateLimiter _sendLimiter = RateLimiter(
    maxEvents: 6,
    window: const Duration(seconds: 20),
  );
  final RepeatDetector _repeatDetector = RepeatDetector();

  /// Returns true if the text may be sent; otherwise tells the user why.
  bool _passesSafetyChecks(String text) {
    final verdict = ContentSafety.checkMessage(text);
    String? problem;
    String? flag;
    if (!verdict.isOk) {
      problem = verdict.message;
      flag = 'blocked_${verdict.issue!.name}';
    } else if (!_sendLimiter.allow()) {
      problem = 'You are sending messages too fast. Please wait a moment.';
      flag = 'message_flood';
    } else if (_repeatDetector.isRepeat(text)) {
      problem = 'You already sent this message several times.';
      flag = 'repeated_message';
    }
    if (problem == null) return true;
    unawaited(_supabase.reportSuspiciousActivity(flag!, text));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(problem)));
    return false;
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;
    final hasPremiumAccess = await _supabase.hasActivePremiumAccess();
    if (!mounted) return;
    if (!hasPremiumAccess) {
      await showPaidMessagingAlert(context);
      return;
    }
    if (!_passesSafetyChecks(text)) return;

    final conversationId = _supabaseConversationId;
    if (conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This conversation is unavailable.')),
      );
      return;
    }
    final messageCount = await _supabase.countConversationMessages(
      conversationId,
    );
    if (!mounted) return;
    if (messageCount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to check the message limit. Please try again.'),
        ),
      );
      return;
    }
    if (messageCount >= SupabaseService.maxMessagesPerConversation) {
      await _showMessageLimitDialog();
      return;
    }

    _messageController.clear();

    // Optimistic UI update
    final optimisticMsg = ChatMessage(
      id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
      text: text,
      isMe: true,
      time: formatChatTimestamp(DateTime.now()),
      isRead: false,
    );
    setState(() {
      _messages.add(optimisticMsg);
      _isSending = true;
    });
    _scrollToBottom();

    final message = await _supabase.sendMessage(
      conversationId: conversationId,
      content: text,
    );
    if (!mounted) return;
    setState(() {
      if (message == null) {
        _messages.removeWhere((item) => item.id == optimisticMsg.id);
        _messageController.text = text;
      } else {
        // Swap the temp id for the real one so read receipts can match it.
        final realId = message['id'] as String;
        final index = _messages.indexWhere((m) => m.id == optimisticMsg.id);
        if (index >= 0) {
          final createdAt = DateTime.tryParse('${message['created_at'] ?? ''}');
          if (createdAt == null) {
            debugPrint('Sent message has an invalid creation timestamp.');
          }
          _messages[index] = ChatMessage(
            id: realId,
            text: optimisticMsg.text,
            isMe: true,
            time: createdAt == null
                ? 'Time unavailable'
                : formatChatTimestamp(createdAt),
            isRead: message['is_read'] == true,
            createdAt: createdAt,
          );
        }
      }
      _isSending = false;
    });
    if (message == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message not sent. Please retry.')),
      );
      return;
    }
    await _checkMessageMilestones();
  }

  Future<void> _checkMessageMilestones() async {
    final conversationId = _supabaseConversationId;
    if (conversationId == null) return;
    final count = await _supabase.countConversationMessages(conversationId);
    if (!mounted || count == null) return;
    if (count >= SupabaseService.maxMessagesPerConversation) {
      await _showMessageLimitDialog();
    } else if (count >= 45 && !_message45NoticeShown) {
      _message45NoticeShown = true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'You’ve exchanged 45 messages. If you’re both comfortable, consider exchanging WhatsApp details and continuing there.',
          ),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'Download PDF',
            onPressed: () => unawaited(_downloadMessagesPdf()),
          ),
        ),
      );
    }
  }

  Future<void> _showMessageLimitDialog() async {
    if (_limitDialogShown || !mounted) return;
    _limitDialogShown = true;
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('50-message limit reached'),
          content: const Text(
            'This conversation has reached 50 messages. Download a PDF before deleting the messages, or delete them without a backup. You cannot send more messages until this conversation is cleared.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'delete'),
              child: const Text('Delete without downloading'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'download'),
              child: const Text('Download PDF'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'download') {
      final exported = await _downloadMessagesPdf();
      if (!mounted) return;
      if (exported) await _confirmDeleteAfterDownload();
    } else if (choice == 'delete') {
      await _confirmDeleteWithoutDownload();
    }
    if (mounted &&
        _messages.length >= SupabaseService.maxMessagesPerConversation) {
      _limitDialogShown = false;
    }
  }

  Future<bool> _downloadMessagesPdf() async {
    if (_messages.isEmpty) return false;
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text(
            'Chat with ${widget.name}',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 16),
          ..._messages
              .where((m) => !m.isDeleted)
              .map(
                (message) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 10),
                  child: pw.Text(
                    '${message.isMe ? 'You' : widget.name} · ${message.time}\n${message.text}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ),
              ),
        ],
      ),
    );
    try {
      await Printing.sharePdf(
        bytes: await document.save(),
        filename: 'alliance_chat_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to create the PDF: $error')),
        );
      }
      return false;
    }
  }

  Future<void> _confirmDeleteAfterDownload() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete chat messages?'),
        content: const Text(
          'If you were able to save a PDF, confirm that you want to delete the messages from this conversation. If not, keep them and try downloading again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep messages'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete messages'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _deleteConversationMessages();
  }

  Future<void> _confirmDeleteWithoutDownload() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete without downloading?'),
        content: const Text(
          'Delete messages without downloading them? These messages cannot be retrieved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete messages'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _deleteConversationMessages();
  }

  Future<void> _deleteConversationMessages() async {
    final conversationId = _supabaseConversationId;
    if (conversationId == null) return;
    final deleted = await _supabase.deleteConversationMessages(conversationId);
    if (!mounted) return;
    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to delete chat messages.')),
      );
      return;
    }
    setState(() {
      _messages.clear();
      _limitDialogShown = false;
      _message45NoticeShown = false;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Chat messages deleted.')));
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _buildAppBar(context),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Do not ask for or exchange financial information or engage '
                  'in illegal activities punishable by law.',
                  style: TextStyle(color: AppColors.text, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  'A conversation supports up to 50 messages. If you both '
                  'agree, you may continue communicating on WhatsApp.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(child: _buildMessagesList()),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_rounded,
          color: AppColors.text,
          size: 20,
        ),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          GestureDetector(
            onTap: () => openChatMemberProfile(
              context,
              widget.otherUserId ?? '',
              onMessage: () {},
            ),
            child: Stack(
              children: [
                ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: widget.avatarUrl,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      width: 36,
                      height: 36,
                      color: AppColors.surfaceHigh,
                    ),
                    errorWidget: (_, __, ___) => Container(
                      width: 36,
                      height: 36,
                      color: AppColors.surfaceHigh,
                      child: Icon(
                        Icons.person_rounded,
                        size: 18,
                        color: AppColors.muted2,
                      ),
                    ),
                  ),
                ),
                if (widget.isOnline)
                  Positioned(
                    bottom: 1,
                    right: 1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4ADE80),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.surface,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.name,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              Text(
                widget.isOnline ? 'Online' : 'Last seen recently',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 11,
                  color: widget.isOnline
                      ? const Color(0xFF4ADE80)
                      : AppColors.muted2,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Download messages as PDF',
          onPressed: _messages.isEmpty ? null : () => _downloadMessagesPdf(),
          icon: Icon(Icons.picture_as_pdf_outlined, color: AppColors.muted),
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, color: AppColors.muted),
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onSelected: (value) async {
            if (value == 'copy') {
              await Clipboard.setData(ClipboardData(text: widget.name));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Match name copied.',
                    style: TextStyle(fontFamily: 'Plus Jakarta Sans'),
                  ),
                  backgroundColor: Color(0xFF2D7A4F),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }

            if ((value == 'block' || value == 'unblock') &&
                widget.otherUserId != null) {
              final blocked = value == 'block'
                  ? await _supabase.blockUser(widget.otherUserId!)
                  : await _supabase.unblockUser(widget.otherUserId!);
              if (!mounted) return;
              setState(() => _isOtherUserBlocked = value == 'block' && blocked);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    blocked
                        ? (value == 'block'
                              ? 'Profile blocked'
                              : 'Profile unblocked')
                        : (value == 'block'
                              ? 'Unable to block profile'
                              : 'Unable to unblock profile'),
                  ),
                ),
              );
              if (blocked && value == 'block') Navigator.of(context).pop();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'copy',
              child: Row(
                children: [
                  Icon(Icons.copy_rounded, size: 18, color: AppColors.text),
                  SizedBox(width: 10),
                  Text(
                    'Copy name',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.otherUserId != null)
              PopupMenuItem<String>(
                value: _isOtherUserBlocked ? 'unblock' : 'block',
                child: Row(
                  children: [
                    Icon(
                      _isOtherUserBlocked
                          ? Icons.undo_rounded
                          : Icons.block_rounded,
                      size: 18,
                      color: Color(0xFFE57373),
                    ),
                    SizedBox(width: 10),
                    Text(
                      _isOtherUserBlocked ? 'Unblock user' : 'Block user',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: AppColors.line10),
      ),
    );
  }

  Widget _buildMessagesList() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFC8556A)),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 48,
              color: AppColors.border,
            ),
            const SizedBox(height: 12),
            Text(
              'Say hello to ${widget.name}!',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 14,
                color: AppColors.muted2,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final msg = _messages[index];
        return _MessageBubble(
          message: msg,
          onLongPress: () => _showMessageActions(msg),
        );
      },
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 80,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line10, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.line20, width: 1),
              ),
              child: TextField(
                controller: _messageController,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  color: AppColors.text,
                ),
                decoration: InputDecoration(
                  hintText: 'Type a message or paste a link...',
                  hintStyle: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    color: AppColors.muted2,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFC8556A),
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onLongPress;
  const _MessageBubble({required this.message, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final deleted = message.isDeleted;
    return Align(
      alignment: message.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.72,
          ),
          child: Column(
            crossAxisAlignment: message.isMe
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: message.isMe
                      ? const Color(0xFFC8556A)
                      : AppColors.surfaceHigh,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(message.isMe ? 18 : 4),
                    bottomRight: Radius.circular(message.isMe ? 4 : 18),
                  ),
                  border: message.isMe
                      ? null
                      : Border.all(color: AppColors.line10, width: 1),
                ),
                child: Text(
                  deleted ? 'This message was deleted' : message.text,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontStyle: deleted ? FontStyle.italic : FontStyle.normal,
                    color: deleted
                        ? (message.isMe ? Colors.white70 : AppColors.muted2)
                        : (message.isMe ? Colors.white : AppColors.text),
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message.isEdited && !deleted
                        ? 'Edited · ${message.time}'
                        : message.time,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 10,
                      color: AppColors.muted2,
                    ),
                  ),
                  if (message.isMe && !deleted) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.isRead
                          ? Icons.done_all_rounded
                          : Icons.done_rounded,
                      size: 13,
                      color: message.isRead
                          ? const Color(0xFF55D6BE)
                          : AppColors.muted2,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
