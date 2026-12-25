import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_assets.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/services/chat_presence_service.dart';
import 'package:team_ar/features/chat/services/coach_ai_copilot_service.dart';
import 'package:team_ar/features/chat/widget/coach_smart_reply_strip.dart';
import 'package:team_ar/features/chat/widget/message_actions_sheet.dart';
import 'package:team_ar/features/chat/widget/whatsapp_chat_input_bar.dart';
import 'package:team_ar/features/chat/widget/whatsapp_date_chip.dart';
import 'package:team_ar/features/chat/widget/whatsapp_message_bubble.dart';
import 'package:team_ar/features/notification/services/push_notifications_services.dart';
import '../logic/chat_cubit.dart';
import '../model/chat_model.dart';
import '../services/supabase_chat_service.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.receiver});

  final ChatUserModel receiver;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen>
    with WidgetsBindingObserver {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final SupabaseChatService _supabaseChat = SupabaseChatService();
  final CoachAiCopilotService _copilot = CoachAiCopilotService();

  String? _currentUserId;
  bool _isCoachOrAdmin = false;
  List<CoachReplySuggestion> _replySuggestions = const [];
  bool _isLoadingReplies = false;
  String? _lastSuggestedForKey;
  String? _activeSelectedSuggestion;
  bool _welcomeChecked = false;
  Stream<List<ChatMessageModel>>? _chatStream;
  StreamSubscription<PeerPresenceStatus>? _presenceSub;
  PeerPresenceStatus _peerPresence = const PeerPresenceStatus(isOnline: false);
  final List<ChatMessageModel> _pendingMessages = [];
  bool _showScrollToBottom = false;
  DateTime? _lastMarkedReadAt;
  DateTime? _latestIncomingMessageTime;
  bool _hadUnreadIncoming = false;
  bool _hasInitialScrolled = false;
  String? _lastRenderedTailKey;
  int _lastRenderedCount = 0;
  double _lastBottomInset = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    unawaited(ChatPresenceService.instance.onAppResumed());
    _subscribePeerPresence();
    _initializeUserAndStream();
  }

  void _subscribePeerPresence() {
    final otherId = widget.receiver.id ?? '';
    final fallbackLast = DateTime.tryParse(
      widget.receiver.lastMessageDateTime ?? '',
    )?.toLocal();
    _presenceSub = ChatPresenceService.instance
        .watchPeerPresence(otherId, fallbackLastActivity: fallbackLast)
        .listen((status) {
      if (mounted) {
        setState(() => _peerPresence = status);
      }
    });
  }

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;
    final pos = _scrollController.position;
    return (pos.maxScrollExtent - pos.pixels) <= 180;
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final newInset = views.first.viewInsets.bottom;
    if (newInset > _lastBottomInset && _isNearBottom) {
      _scrollToBottom(animate: true);
    }
    _lastBottomInset = newInset;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final distanceFromBottom = pos.maxScrollExtent - pos.pixels;
    final shouldShow = distanceFromBottom > 220;
    if (shouldShow != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  Future<void> _initializeUserAndStream() async {
    String? id = await SharedPreferencesHelper.getString(AppConstants.userId);

    if (id == null || id.isEmpty) {
      final token = await SharedPreferencesHelper.getString(AppConstants.token);
      if (token != null && token.isNotEmpty) {
        id = JwtHelper.extractUserId(token);
        if (id != null && id.isNotEmpty) await SharedPreferencesHelper.setString(AppConstants.userId, id);
      }
    }

    final role = await SharedPreferencesHelper.getString(AppConstants.userRole);
    final isCoach = CoachAiCopilotService.isCoachOrAdminRole(role);
    final suggestEnabled = AiFeatureFlagsService.instance.isEnabled(
      AiFeatureFlag.suggestReply,
      userId: id,
    );
    final effectiveId = (id != null && id.isNotEmpty) ? id : 'admin';
    final otherId = widget.receiver.id ?? '';
    if (!mounted) return;
    setState(() {
      _currentUserId = effectiveId;
      _isCoachOrAdmin = isCoach;
      _chatStream = _supabaseChat.getChatStream(effectiveId, otherId);
    });
    if (isCoach && suggestEnabled && effectiveId.isNotEmpty) {
      unawaited(_copilot.learnCoachStyleSilently(effectiveId));
    }

    if (id != null && id.isNotEmpty) FirebaseNotificationsServices.subscribeToTopic('chat_$id');
    final initialLast = DateTime.tryParse(widget.receiver.lastMessageDateTime ?? '');
    unawaited(
      _supabaseChat.markMessagesAsRead(
        effectiveId,
        otherId,
        latestMessageTime: initialLast,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceSub?.cancel();
    if (_hadUnreadIncoming && _currentUserId != null) {
      final otherId = widget.receiver.id ?? '';
      if (otherId.isNotEmpty) {
        unawaited(
          _supabaseChat.markMessagesAsRead(
            _currentUserId!,
            otherId,
            latestMessageTime: _latestIncomingMessageTime,
          ),
        );
      }
    }
    if (_currentUserId != null && _currentUserId != 'admin') {
      FirebaseNotificationsServices.unSubscribeFromTopic('chat_$_currentUserId');
    }
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(String text, {String? retryTempId}) async {
    final receiverId = widget.receiver.id;
    if (_currentUserId == null || receiverId == null || receiverId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            safeTr(
              'chat.missingRecipientError',
              fallback: 'تعذر إرسال الرسالة: لم يتم العثور على معرّف المستلم',
              context: context,
            ),
          ),
        ),
      );
      return;
    }

    final tempId = retryTempId ?? 'tmp_${DateTime.now().microsecondsSinceEpoch}';
    final optimistic = ChatMessageModel(
      clientTempId: tempId,
      senderId: _currentUserId,
      receiverId: receiverId,
      message: text,
      timestamp: DateTime.now().toUtc().toIso8601String(),
      isRead: false,
      status: 'sending',
    );

    setState(() {
      _pendingMessages.removeWhere((m) => m.clientTempId == tempId);
      _pendingMessages.add(optimistic);
    });
    _scrollToBottom(animate: true);

    final selectedSuggestion = _activeSelectedSuggestion;
    _activeSelectedSuggestion = null;
    if (mounted && _replySuggestions.isNotEmpty) {
      setState(() => _replySuggestions = const []);
    }

    final sent = await context.read<ChatCubit>().sendMessage(text, receiverId);
    if (sent != null && _isCoachOrAdmin && selectedSuggestion != null) {
      unawaited(
        _copilot.recordReplySelection(
          coachId: _currentUserId!,
          traineeId: receiverId,
          suggestedText: selectedSuggestion,
          finalSentText: text,
        ),
      );
    }
    if (!mounted) return;

    setState(() {
      final idx = _pendingMessages.indexWhere((m) => m.clientTempId == tempId);
      if (idx == -1) return;
      _pendingMessages[idx] = sent != null
          ? optimistic.copyWith(
              cloudId: sent.cloudId,
              timestamp: sent.timestamp ?? optimistic.timestamp,
              isDelivered: sent.isDelivered,
              deliveredAt: sent.deliveredAt,
              status: sent.status ?? 'sent',
            )
          : optimistic.copyWith(status: 'failed');
    });
  }

  void _maybeTriggerCopilot(List<ChatMessageModel> chronological) {
    final myId = _currentUserId;
    final otherId = widget.receiver.id ?? '';
    if (myId == null || myId.isEmpty || otherId.isEmpty) return;
    // Fail-closed: zero AI calls or UI while remote flag is OFF.
    if (!AiFeatureFlagsService.instance.isEnabled(
      AiFeatureFlag.suggestReply,
      userId: myId,
    )) {
      return;
    }

    if (_isCoachOrAdmin) {
      if (chronological.isEmpty) return;
      final tail = chronological.last;
      if (tail.senderId == myId) return;
      final tailKey = '${tail.cloudId ?? tail.timestamp ?? ''}_${chronological.length}';
      if (tailKey == _lastSuggestedForKey) return;
      _lastSuggestedForKey = tailKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadCoachSuggestions(chronological));
      });
    } else if (chronological.isEmpty && !_welcomeChecked) {
      _welcomeChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_sendFirstTraineeWelcome(otherId, myId));
      });
    }
  }

  Future<void> _loadCoachSuggestions(List<ChatMessageModel> msgs) async {
    final coachId = _currentUserId;
    final traineeId = widget.receiver.id ?? '';
    if (!mounted || !_isCoachOrAdmin || coachId == null || traineeId.isEmpty) return;
    setState(() => _isLoadingReplies = true);
    final list = await _copilot.fetchReplySuggestions(
      coachId: coachId,
      traineeId: traineeId,
      traineeName: widget.receiver.userName ?? '',
      recentMessages: msgs,
    );
    if (!mounted) return;
    setState(() {
      _replySuggestions = list;
      _isLoadingReplies = false;
    });
  }

  Future<void> _sendFirstTraineeWelcome(String coachId, String traineeId) async {
    final msg = await _copilot.generateWelcomeMessage(
      coachId: coachId,
      traineeId: traineeId,
      traineeProfile: CoachAiCopilotService.traineeProfilePayload(
        name: await SharedPreferencesHelper.getString(AppConstants.userName),
      ),
    );
    if (msg == null || msg.isEmpty) return;
    await _supabaseChat.sendMessage(coachId, traineeId, msg);
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          final updatedMax = _scrollController.position.maxScrollExtent;
          if ((updatedMax - _scrollController.position.pixels).abs() > 2) {
            _scrollController.jumpTo(updatedMax);
          }
        });
      }
    });
  }

  List<ChatMessageModel> _mergeMessages(List<ChatMessageModel> streamMessages) {
    final cloudIds = streamMessages
        .map((m) => m.cloudId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();

    final remainingPending = _pendingMessages.where((p) {
      if (p.cloudId != null && cloudIds.contains(p.cloudId)) return false;
      if (p.status == 'sent' || p.status == 'delivered') {
        final alreadyInStream = streamMessages.any((s) {
          if (s.senderId != p.senderId || s.message != p.message) return false;
          final sDt = DateTime.tryParse(s.timestamp ?? '');
          final pDt = DateTime.tryParse(p.timestamp ?? '');
          return sDt != null && pDt != null && sDt.difference(pDt).abs().inSeconds < 15;
        });
        if (alreadyInStream) return false;
      }
      return true;
    }).toList();

    final combined = <ChatMessageModel>[...streamMessages, ...remainingPending];
    combined.sort((a, b) {
      final aDt = DateTime.tryParse(a.timestamp ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDt = DateTime.tryParse(b.timestamp ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDt.compareTo(bDt);
    });
    return combined;
  }

  void _scheduleMarkRead(List<ChatMessageModel> messages) {
    final otherId = widget.receiver.id ?? '';
    final currentId = _currentUserId ?? '';
    if (otherId.isEmpty || currentId.isEmpty) return;

    DateTime? latestIncoming;
    bool hasUnread = false;
    for (final m in messages) {
      if (m.senderId == otherId) {
        final dt = DateTime.tryParse(m.timestamp ?? '')?.toUtc();
        if (dt != null &&
            (latestIncoming == null || dt.isAfter(latestIncoming))) {
          latestIncoming = dt;
        }
        if (m.isRead != true) {
          hasUnread = true;
        }
      }
    }
    if (latestIncoming != null) {
      _latestIncomingMessageTime = latestIncoming;
    }
    if (!hasUnread) return;
    _hadUnreadIncoming = true;

    final now = DateTime.now();
    if (_lastMarkedReadAt != null &&
        now.difference(_lastMarkedReadAt!).inSeconds < 2) {
      return;
    }
    _lastMarkedReadAt = now;
    unawaited(
      _supabaseChat.markMessagesAsRead(
        currentId,
        otherId,
        latestMessageTime: latestIncoming,
      ),
    );
  }

  void _showMessageActions(ChatMessageModel msg, bool isMe, bool isDelivered) {
    showMessageActionsSheet(
      context: context,
      message: msg,
      isMe: isMe,
      isDelivered: isDelivered,
      formatTime: _formatTime,
      onDeleteCloudMessage: (cloudId) async {
        final deleted = await _supabaseChat.deleteMessage(cloudId, _currentUserId ?? '');
        if (!mounted) return;
        if (!deleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                safeTr(
                  'chat.deleteMessageFailed',
                  fallback: 'تعذر حذف الرسالة حالياً',
                  context: context,
                ),
              ),
            ),
          );
        }
      },
    );
  }

  String _formatTime(String? timestamp) {
    if (timestamp == null || timestamp.isEmpty) return '';
    try {
      final dateTime = DateTime.parse(timestamp).toLocal();
      return TimeOfDay.fromDateTime(dateTime).format(context);
    } catch (_) {
      return '';
    }
  }

  bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    context.locale;
    final String receiverName =
        (widget.receiver.userName?.trim().isNotEmpty ?? false)
            ? widget.receiver.userName!.trim()
            : safeTr('common.coach', fallback: 'المدرب', context: context);
    final String initialChar = receiverName.substring(0, 1).toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xFFEFEAE2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        leading: const AppBarBackButton(),
        centerTitle: false,
        title: Row(
          children: [
            CircleAvatar(
              radius: 20.r,
              backgroundColor: AppColors.newSecondaryColor.withValues(alpha: 0.14),
              child: Text(
                initialChar,
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: AppColors.newSecondaryColor),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    receiverName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Cairo', color: AppColors.black, fontSize: 15.5.sp, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_peerPresence.isOnline) ...[
                        Container(
                          width: 7.r,
                          height: 7.r,
                          decoration: const BoxDecoration(color: Color(0xFF00A884), shape: BoxShape.circle),
                        ),
                        SizedBox(width: 5.w),
                      ],
                      Flexible(
                        child: Text(
                          ChatPresenceService.formatStatusLabel(_peerPresence),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            color: _peerPresence.isOnline ? const Color(0xFF00A884) : const Color(0xFF64748B),
                            fontSize: 11.sp,
                            fontWeight: _peerPresence.isOnline ? FontWeight.w700 : FontWeight.w500,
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
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.12,
                      child: Image.asset(AppAssets.chatBackground, fit: BoxFit.cover),
                    ),
                  ),
                  _chatStream == null
                      ? const Center(child: CircularProgressIndicator())
                      : StreamBuilder<List<ChatMessageModel>>(
                          stream: _chatStream,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting &&
                                !snapshot.hasData &&
                                _pendingMessages.isEmpty) {
                              return const Center(child: CircularProgressIndicator());
                            }

                            final streamData = snapshot.data ?? const [];
                            _scheduleMarkRead(streamData);
                            final chronological = _mergeMessages(streamData);
                            _maybeTriggerCopilot(chronological);

                            if (chronological.isEmpty) {
                              return Center(
                                child: Container(
                                  padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 18.h),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(18.r),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.chat_bubble_outline_rounded, size: 48.sp, color: const Color(0xFF00A884)),
                                      SizedBox(height: 10.h),
                                      Text(
                                        safeTr(
                                          'chat.startChatPrompt',
                                          fallback: 'ابدأ المحادثة النصية الآن...',
                                          context: context,
                                        ),
                                        style: TextStyle(fontFamily: 'Cairo', color: const Color(0xFF334155), fontSize: 14.5.sp, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            final tail = chronological.last;
                            final tailKey = '${tail.cloudId ?? tail.clientTempId ?? ''}_${tail.timestamp ?? ''}_${chronological.length}';
                            if (!_hasInitialScrolled) {
                              _hasInitialScrolled = true;
                              _lastRenderedTailKey = tailKey;
                              _lastRenderedCount = chronological.length;
                              _scrollToBottom(animate: false);
                            } else if (tailKey != _lastRenderedTailKey || chronological.length > _lastRenderedCount) {
                              final wasNearBottom = _isNearBottom;
                              _lastRenderedTailKey = tailKey;
                              _lastRenderedCount = chronological.length;
                              if (wasNearBottom) _scrollToBottom(animate: true);
                            }

                            return ListView.builder(
                              controller: _scrollController,
                              reverse: false,
                              physics: const BouncingScrollPhysics(),
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
                              itemCount: chronological.length,
                              itemBuilder: (context, index) {
                                final msg = chronological[index];
                                final isMe = msg.senderId == _currentUserId;
                                final msgDate = DateTime.tryParse(msg.timestamp ?? '')?.toLocal();
                                final prevMsgDate = index > 0
                                    ? DateTime.tryParse(chronological[index - 1].timestamp ?? '')?.toLocal()
                                    : null;
                                final bool showDateChip = msgDate != null &&
                                    (prevMsgDate == null || !_isSameCalendarDay(msgDate, prevMsgDate));
                                final bool isDelivered = msg.isDelivered == true ||
                                    msg.status == 'delivered' ||
                                    msg.isRead == true ||
                                    (_peerPresence.isOnline && msg.status == 'sent');

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (showDateChip) WhatsAppDateChip(date: msgDate),
                                    WhatsAppMessageBubble(
                                      message: msg,
                                      isMe: isMe,
                                      isDelivered: isDelivered,
                                      formattedTime: _formatTime(msg.timestamp),
                                      onLongPress: () => _showMessageActions(msg, isMe, isDelivered),
                                      onRetry: msg.status == 'failed'
                                          ? () => _sendMessage(msg.message ?? '', retryTempId: msg.clientTempId)
                                          : null,
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                  if (_showScrollToBottom)
                    Positioned(
                      bottom: 12.h,
                      left: 14.w,
                      child: FloatingActionButton.small(
                        heroTag: 'chat_scroll_bottom',
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF00A884),
                        onPressed: () => _scrollToBottom(animate: true),
                        child: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                    ),
                ],
              ),
            ),
            if (_isCoachOrAdmin &&
                AiFeatureFlagsService.instance.isEnabled(
                  AiFeatureFlag.suggestReply,
                  userId: _currentUserId,
                ))
              CoachSmartReplyStrip(
                suggestions: _replySuggestions,
                isLoading: _isLoadingReplies,
                onSelect: (suggestion) {
                  _activeSelectedSuggestion = suggestion.text;
                  _controller.text = suggestion.text;
                  _controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: suggestion.text.length),
                  );
                },
                onRefresh: () {
                  _lastSuggestedForKey = null;
                  unawaited(_loadCoachSuggestions(const []));
                },
              ),
            WhatsAppChatInputBar(
              controller: _controller,
              onSend: (text) => _sendMessage(text),
            ),
          ],
        ),
      ),
    );
  }
}
