import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show Cubit;
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import '../../../core/di/dependency_injection.dart';
import '../../../core/network/api_error_handler.dart';
import '../../../core/network/api_service.dart';
import '../../follow_up/services/follow_up_service.dart';
import '../model/chat_model.dart';
import '../services/chat_presence_service.dart';
import '../services/chat_storage.dart';
import '../services/supabase_chat_service.dart';

part 'chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  ChatCubit() : super(ChatInitial());
  final ApiService apiService = getIt<ApiService>();
  final ChatStorage _chatStorage = ChatStorage();
  final SupabaseChatService _supabaseChat = SupabaseChatService();
  final FollowUpService _followUp = FollowUpService();
  final Set<String> _recentlyReadPeerIds = <String>{};

  Future<String> _resolveCurrentUserId() async {
    final stored = await SharedPreferencesHelper.getString(AppConstants.userId);
    if (stored != null && stored.trim().isNotEmpty) return stored.trim();
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    if (token != null && token.trim().isNotEmpty) {
      return JwtHelper.extractUserId(token) ?? '';
    }
    return '';
  }

  Future<void> getAllChats({bool showLoader = true}) async {
    if (showLoader && state is! GetChatsSuccess) {
      emit(GetChatsLoading());
    }
    final currentUserId = await _resolveCurrentUserId();
    final readWatermarks = await _chatStorage.getReadWatermarks(currentUserId);

    try {
      final results = await Future.wait([
        apiService.getAllChas(),
        _supabaseChat.getChatSummaries(
          currentUserId,
          readWatermarks: readWatermarks,
        ),
      ]);

      final rawChats = results[0] as List<ChatUserModel>;
      final summaries = results[1] as Map<String, ChatSummaryInfo>;
      final chats = enrichContactsWithSummaries(
        rawChats,
        summaries,
        recentlyReadPeerIds: _recentlyReadPeerIds,
        readWatermarks: readWatermarks,
      );

      await _chatStorage.saveUsers(chats);
      await _chatStorage.saveLastSyncTime();

      if (chats.isNotEmpty) {
        log('chats loaded: ${chats.length}, top=${chats.first.userName}');
      }
      if (!isClosed) emit(GetChatsSuccess(chats: chats));
    } catch (e) {
      log('getAllChats Backend Error: $e');
      final cachedChats = await _chatStorage.getUsers();

      if (cachedChats.isNotEmpty) {
        final summaries = await _supabaseChat.getChatSummaries(
          currentUserId,
          readWatermarks: readWatermarks,
        );
        final enriched = enrichContactsWithSummaries(
          cachedChats,
          summaries,
          recentlyReadPeerIds: _recentlyReadPeerIds,
          readWatermarks: readWatermarks,
        );
        if (!isClosed) {
          emit(GetChatsSuccess(chats: enriched, isFromCache: true));
        }
        return;
      }

      try {
        final supabaseChats =
            await _supabaseChat.getRecentChatsFromSupabase(currentUserId);
        if (supabaseChats.isNotEmpty) {
          if (!isClosed) {
            emit(GetChatsSuccess(chats: supabaseChats, isFromCache: true));
          }
          return;
        }
      } catch (_) {}

      final errorMessage = ApiErrorHandler.handle(e).getErrorsMessage();
      if (!isClosed) {
        emit(
          GetChatsFailure(
            message: errorMessage ??
                safeTr('chat.loadFailed', fallback: 'تعذر تحميل المحادثات'),
          ),
        );
      }
    }
  }

  /// Silently refreshes the chat list without triggering a full-screen spinner.
  Future<void> refreshChatsSilently() => getAllChats(showLoader: false);

  /// Clears unread badge immediately in UI, persistent watermark, and backend.
  Future<void> markChatReadImmediately(
    String peerId, {
    DateTime? latestMessageTime,
  }) async {
    if (peerId.isEmpty) return;
    _recentlyReadPeerIds.add(peerId);

    final currentUserId = await _resolveCurrentUserId();
    final nowUtc = DateTime.now().toUtc();
    final candidateUtc = latestMessageTime?.toUtc();
    final watermarkUtc = (candidateUtc != null && candidateUtc.isAfter(nowUtc))
        ? candidateUtc
        : nowUtc;

    if (currentUserId.isNotEmpty) {
      await _chatStorage.markPeerReadAt(currentUserId, peerId, watermarkUtc);
    }

    final current = state;
    if (current is GetChatsSuccess) {
      final updated = current.chats
          .map(
            (u) => u.id == peerId ? u.copyWith(numOfUnReadMessages: 0) : u,
          )
          .toList();
      if (!isClosed) {
        emit(GetChatsSuccess(chats: updated, isFromCache: current.isFromCache));
      }
      await _chatStorage.saveUsers(updated);
    }

    await _supabaseChat.markMessagesAsRead(
      currentUserId,
      peerId,
      latestMessageTime: watermarkUtc,
    );
  }

  @visibleForTesting
  static List<ChatUserModel> enrichContactsWithSummaries(
    List<ChatUserModel> contacts,
    Map<String, ChatSummaryInfo> summaries, {
    Set<String> recentlyReadPeerIds = const <String>{},
    Map<String, DateTime> readWatermarks = const <String, DateTime>{},
  }) {
    return contacts.map((user) {
      final peerId = user.id ?? '';
      final summary = summaries[peerId];
      final watermark = readWatermarks[peerId]?.toUtc();
      final existingTime =
          DateTime.tryParse(user.lastMessageDateTime ?? '')?.toUtc();

      if (summary == null) {
        final suppressedByWatermark = watermark != null &&
            (existingTime == null || !existingTime.isAfter(watermark));
        if (recentlyReadPeerIds.contains(peerId) || suppressedByWatermark) {
          return user.copyWith(numOfUnReadMessages: 0);
        }
        return user;
      }

      final supaTime = DateTime.tryParse(summary.lastTimestamp)?.toUtc();
      final useSupaTime = supaTime != null &&
          (existingTime == null || supaTime.isAfter(existingTime));

      final suppressedByWatermark =
          watermark != null && supaTime != null && !supaTime.isAfter(watermark);
      final effectiveUnread = suppressedByWatermark ? 0 : summary.unreadCount;

      return user.copyWith(
        lastMessage: summary.lastMessage.isNotEmpty
            ? summary.lastMessage
            : user.lastMessage,
        lastMessageDateTime:
            useSupaTime ? summary.lastTimestamp : user.lastMessageDateTime,
        numOfUnReadMessages: effectiveUnread,
      );
    }).toList();
  }

  Future<void> getChatContent(String id) async {
    emit(GetChatContentLoading());

    try {
      final List<ChatMessageModel> chats = await apiService.getChat(id);
      await _chatStorage.saveMessages(id, chats);
      if (!isClosed) emit(GetChatContentSuccess(chatContent: chats));
    } catch (e) {
      log('GetChatContent Error: $e');
      final cachedMessages = await _chatStorage.getMessages(id);

      if (cachedMessages.isNotEmpty) {
        if (!isClosed) {
          emit(GetChatContentSuccess(
            chatContent: cachedMessages,
            isFromCache: true,
          ));
        }
      } else {
        final errorMessage = ApiErrorHandler.handle(e).getErrorsMessage();
        if (!isClosed) {
          emit(GetChatContentFailed(message: errorMessage.toString()));
        }
      }
    }
  }

  /// Sends a text message via Supabase and triggers backend FCM notification.
  /// Returns the persisted [ChatMessageModel] on success, or `null` on failure.
  Future<ChatMessageModel?> sendMessage(
    String message,
    String receiverId,
  ) async {
    emit(SendMessageLoading());

    try {
      final currentUserId =
          await SharedPreferencesHelper.getString(AppConstants.userId) ?? '';

      final sent = await _supabaseChat.sendMessage(
        currentUserId,
        receiverId,
        message,
        recipientOnline: ChatPresenceService.instance.isUserOnline(receiverId),
      );

      // Trigger backend FCM push notification (non-fatal)
      try {
        await apiService.sendMessage({
          'receiverId': receiverId,
          'message': message,
        });
      } catch (apiError) {
        log('Backend apiService.sendMessage non-fatal error: $apiError');
      }

      try {
        final role =
            await SharedPreferencesHelper.getString(AppConstants.userRole);
        if (role?.toLowerCase() == 'admin') {
          await _followUp.updateChatTimestamp(receiverId);
        } else if (currentUserId.isNotEmpty) {
          await _followUp.updateChatTimestamp(currentUserId);
        }
      } catch (_) {}

      if (!isClosed) emit(SendMessageSuccess());
      return sent;
    } catch (e) {
      log('SendMessage Error: $e');
      final errorMessage = ApiErrorHandler.handle(e).getErrorsMessage();
      if (!isClosed) emit(SendMessageFailed(message: errorMessage.toString()));
      return null;
    }
  }

  Future<void> saveMessageLocally(ChatMessageModel message) async {
    final targetId = message.receiverId;
    if (targetId == null || targetId.isEmpty) return;
    await _chatStorage.addMessage(targetId, message);
    if (!isClosed) emit(SendMessageSuccess());
  }
}
