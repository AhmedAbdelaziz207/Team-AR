import 'dart:async';
import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/services/chat_storage.dart';

typedef ChatSummaryInfo = ({
  String lastMessage,
  String lastTimestamp,
  int unreadCount,
});

class SupabaseChatService {
  final SupabaseClient _client = Supabase.instance.client;
  final ChatStorage _chatStorage = ChatStorage();

  /// Streams messages in real time via Supabase Realtime (`postgres_changes`),
  /// yielding cached data immediately and maintaining a lightweight fallback sync.
  Stream<List<ChatMessageModel>> getChatStream(
    String currentUserId,
    String otherUserId,
  ) {
    late final StreamController<List<ChatMessageModel>> controller;
    RealtimeChannel? channel;
    Timer? fallbackTimer;
    bool isDisposed = false;
    bool isFetching = false;
    bool hasEmittedOnce = false;

    Future<void> fetchAndEmit() async {
      if (isDisposed || isFetching) return;
      isFetching = true;
      try {
        final messages = await _fetchMessages(currentUserId, otherUserId);
        if (isDisposed) return;

        if (messages.isNotEmpty) {
          await _chatStorage.saveMessages(otherUserId, messages);
        }
        hasEmittedOnce = true;
        if (!controller.isClosed) {
          controller.add(messages);
        }
      } catch (e) {
        log('Supabase Realtime/Fetch Error: $e');
        try {
          final api = getIt<ApiService>();
          final restMessages = await api.getChat(otherUserId);
          if (!isDisposed && !controller.isClosed) {
            hasEmittedOnce = true;
            controller.add(restMessages);
          }
        } catch (restError) {
          log('REST chat fallback error: $restError');
          if (!hasEmittedOnce && !isDisposed) {
            final cached = await _chatStorage.getMessages(otherUserId);
            hasEmittedOnce = true;
            if (!controller.isClosed) {
              controller.add(cached);
            }
          }
        }
      } finally {
        isFetching = false;
      }
    }

    controller = StreamController<List<ChatMessageModel>>(
      onListen: () async {
        if (otherUserId.isNotEmpty) {
          final cached = await _chatStorage.getMessages(otherUserId);
          if (!isDisposed && cached.isNotEmpty && !controller.isClosed) {
            hasEmittedOnce = true;
            controller.add(cached);
          }
        }

        if (currentUserId.isEmpty || otherUserId.isEmpty) {
          if (!isDisposed && !controller.isClosed) {
            controller.add(const []);
          }
          return;
        }

        await fetchAndEmit();

        final pair = [currentUserId, otherUserId]..sort();
        final channelName =
            'chat_${pair[0]}_${pair[1]}_${DateTime.now().microsecondsSinceEpoch}';

        try {
          channel = _client.channel(channelName)
            ..onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'chats',
              callback: (payload) {
                if (isDisposed) return;
                final record = payload.newRecord.isNotEmpty
                    ? payload.newRecord
                    : payload.oldRecord;
                final s = record['sender_id']?.toString();
                final r = record['receiver_id']?.toString();
                final isPairMatch = (s == null && r == null) ||
                    (s == currentUserId && r == otherUserId) ||
                    (s == otherUserId && r == currentUserId);
                if (isPairMatch) {
                  unawaited(fetchAndEmit());
                }
              },
            )
            ..subscribe();
        } catch (e) {
          log('Supabase Realtime channel subscribe error: $e');
        }

        fallbackTimer = Timer.periodic(
          const Duration(seconds: 10),
          (_) => unawaited(fetchAndEmit()),
        );
      },
      onCancel: () async {
        isDisposed = true;
        fallbackTimer?.cancel();
        if (channel != null) {
          try {
            await _client.removeChannel(channel!);
          } catch (_) {}
        }
      },
    );

    return controller.stream;
  }

  Future<List<ChatMessageModel>> _fetchMessages(
    String currentUserId,
    String otherUserId,
  ) async {
    final response = await _client
        .from('chats')
        .select()
        .or(
          'and(sender_id.eq.$currentUserId,receiver_id.eq.$otherUserId),'
          'and(sender_id.eq.$otherUserId,receiver_id.eq.$currentUserId)',
        )
        .order('created_at', ascending: true);

    final List<dynamic> maps = response as List<dynamic>;
    return maps
        .whereType<Map>()
        .map(
          (msg) {
            final isRead = msg['is_read'] is bool ? msg['is_read'] as bool : false;
            final isDelivered =
                msg['is_delivered'] is bool ? msg['is_delivered'] as bool : false;
            final deliveredAt = msg['delivered_at']?.toString();
            final readAt = msg['read_at']?.toString();
            final derivedStatus = (isRead || readAt != null)
                ? 'read'
                : (isDelivered || deliveredAt != null)
                    ? 'delivered'
                    : 'sent';

            return ChatMessageModel(
              cloudId: msg['id']?.toString(),
              senderId: msg['sender_id']?.toString(),
              receiverId: msg['receiver_id']?.toString(),
              message: msg['message']?.toString(),
              timestamp: msg['created_at']?.toString(),
              isRead: isRead,
              isDelivered: isDelivered,
              deliveredAt: deliveredAt,
              readAt: readAt,
              status: derivedStatus,
            );
          },
        )
        .toList();
  }

  /// Sends a text message to Supabase and returns the persisted message model.
  /// Marks the message as delivered immediately if [recipientOnline] is `true`.
  Future<ChatMessageModel> sendMessage(
    String senderId,
    String receiverId,
    String message, {
    bool recipientOnline = false,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    Map<String, dynamic> inserted;
    try {
      inserted = Map<String, dynamic>.from(
        await _client
            .from('chats')
            .insert({
              'sender_id': senderId,
              'receiver_id': receiverId,
              'message': message,
              'is_read': false,
              'is_delivered': recipientOnline,
              if (recipientOnline) 'delivered_at': nowIso,
              'created_at': nowIso,
            })
            .select()
            .single(),
      );
    } catch (_) {
      // Fallback for databases where receipt columns haven't migrated yet.
      inserted = Map<String, dynamic>.from(
        await _client
            .from('chats')
            .insert({
              'sender_id': senderId,
              'receiver_id': receiverId,
              'message': message,
              'is_read': false,
              'created_at': nowIso,
            })
            .select()
            .single(),
      );
    }

    final isRead =
        inserted['is_read'] is bool ? inserted['is_read'] as bool : false;
    final isDelivered = inserted['is_delivered'] is bool
        ? inserted['is_delivered'] as bool
        : recipientOnline;
    final deliveredAt = inserted['delivered_at']?.toString();
    final readAt = inserted['read_at']?.toString();

    return ChatMessageModel(
      cloudId: inserted['id']?.toString(),
      senderId: inserted['sender_id']?.toString() ?? senderId,
      receiverId: inserted['receiver_id']?.toString() ?? receiverId,
      message: inserted['message']?.toString() ?? message,
      timestamp: inserted['created_at']?.toString(),
      isRead: isRead,
      isDelivered: isDelivered,
      deliveredAt: deliveredAt,
      readAt: readAt,
      status: isRead ? 'read' : (isDelivered ? 'delivered' : 'sent'),
    );
  }

  /// Marks incoming messages to [currentUserId] as delivered when app/device is active.
  Future<void> markMessagesAsDelivered(
    String currentUserId, {
    String? fromSenderId,
  }) async {
    if (currentUserId.isEmpty) return;
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      var query = _client
          .from('chats')
          .update({'is_delivered': true, 'delivered_at': nowIso})
          .eq('receiver_id', currentUserId)
          .eq('is_delivered', false);

      if (fromSenderId != null && fromSenderId.isNotEmpty) {
        query = query.eq('sender_id', fromSenderId);
      }
      await query;
    } catch (e) {
      log('markMessagesAsDelivered (optional pre-migration): $e');
    }
  }

  /// Marks all incoming messages from [otherUserId] to [currentUserId] as read,
  /// updating both local persistent read watermark and Supabase `chats` rows.
  Future<void> markMessagesAsRead(
    String currentUserId,
    String otherUserId, {
    DateTime? latestMessageTime,
  }) async {
    if (currentUserId.isEmpty || otherUserId.isEmpty) return;
    final nowUtc = DateTime.now().toUtc();
    final latestUtc = latestMessageTime?.toUtc();
    final watermarkUtc =
        (latestUtc != null && latestUtc.isAfter(nowUtc)) ? latestUtc : nowUtc;

    await _chatStorage.markPeerReadAt(currentUserId, otherUserId, watermarkUtc);

    final nowIso = watermarkUtc.toIso8601String();
    try {
      await _client
          .from('chats')
          .update({
            'is_read': true,
            'is_delivered': true,
            'read_at': nowIso,
          })
          .eq('sender_id', otherUserId)
          .eq('receiver_id', currentUserId);
    } catch (_) {
      try {
        await _client
            .from('chats')
            .update({'is_read': true})
            .eq('sender_id', otherUserId)
            .eq('receiver_id', currentUserId);
      } catch (e) {
        log('markMessagesAsRead error: $e');
      }
    }

    // Sync legacy backend unread flag non-fatally so stale counts stay clean.
    try {
      await getIt<ApiService>().getChat(otherUserId);
    } catch (_) {}
  }

  /// Emits a signal whenever any message involving [currentUserId] is inserted or updated.
  Stream<void> watchUserChatsSignal(String currentUserId) {
    late final StreamController<void> controller;
    RealtimeChannel? channel;
    bool disposed = false;

    controller = StreamController<void>(
      onListen: () {
        if (currentUserId.isEmpty) return;
        final chName =
            'chat_list_${currentUserId}_${DateTime.now().microsecondsSinceEpoch}';
        try {
          channel = _client.channel(chName)
            ..onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'chats',
              callback: (payload) {
                if (disposed || controller.isClosed) return;
                final rec = payload.newRecord.isNotEmpty
                    ? payload.newRecord
                    : payload.oldRecord;
                final s = rec['sender_id']?.toString();
                final r = rec['receiver_id']?.toString();
                if ((s == null && r == null) ||
                    s == currentUserId ||
                    r == currentUserId) {
                  controller.add(null);
                }
              },
            )
            ..subscribe();
        } catch (e) {
          log('watchUserChatsSignal subscribe error: $e');
        }
      },
      onCancel: () async {
        disposed = true;
        if (channel != null) {
          try {
            await _client.removeChannel(channel!);
          } catch (_) {}
        }
      },
    );

    return controller.stream;
  }

  /// Deletes a single message sent by [senderId].
  Future<bool> deleteMessage(String cloudId, String senderId) async {
    if (cloudId.isEmpty || senderId.isEmpty) return false;
    try {
      await _client
          .from('chats')
          .delete()
          .eq('id', cloudId)
          .eq('sender_id', senderId);
      return true;
    } catch (e) {
      log('deleteMessage error: $e');
      return false;
    }
  }

  /// Computes each peer's latest message snippet, timestamp, and unread count in O(N),
  /// filtering out messages already seen before the user's persistent [readWatermarks].
  Future<Map<String, ChatSummaryInfo>> getChatSummaries(
    String currentUserId, {
    Map<String, DateTime> readWatermarks = const {},
  }) async {
    if (currentUserId.isEmpty) return const {};
    try {
      final response = await _client
          .from('chats')
          .select('sender_id,receiver_id,message,created_at,is_read')
          .or('sender_id.eq.$currentUserId,receiver_id.eq.$currentUserId')
          .order('created_at', ascending: false)
          .limit(500);

      final Map<String, ChatSummaryInfo> summaries = {};
      for (final row in (response as List).whereType<Map>()) {
        final senderId = row['sender_id']?.toString() ?? '';
        final receiverId = row['receiver_id']?.toString() ?? '';
        final otherId = senderId == currentUserId ? receiverId : senderId;
        if (otherId.isEmpty) continue;

        final createdAtRaw = row['created_at']?.toString() ?? '';
        final rowTime = DateTime.tryParse(createdAtRaw)?.toUtc();
        final watermark = readWatermarks[otherId]?.toUtc();
        final isAfterWatermark =
            watermark == null || (rowTime != null && rowTime.isAfter(watermark));
        final isIncomingUnread = receiverId == currentUserId &&
            row['is_read'] != true &&
            isAfterWatermark;

        final existing = summaries[otherId];
        if (existing == null) {
          summaries[otherId] = (
            lastMessage: row['message']?.toString() ?? '',
            lastTimestamp: createdAtRaw,
            unreadCount: isIncomingUnread ? 1 : 0,
          );
        } else if (isIncomingUnread) {
          summaries[otherId] = (
            lastMessage: existing.lastMessage,
            lastTimestamp: existing.lastTimestamp,
            unreadCount: existing.unreadCount + 1,
          );
        }
      }
      return summaries;
    } catch (e) {
      log('getChatSummaries error: $e');
      return const {};
    }
  }

  /// Finds the trainer's ID by looking for messages sent TO the trainee.
  Future<String?> getTrainerIdForTrainee(String traineeId) async {
    try {
      final response = await _client
          .from('chats')
          .select('sender_id')
          .eq('receiver_id', traineeId)
          .order('created_at', ascending: false)
          .limit(1);

      final List<dynamic> data = response as List<dynamic>;
      if (data.isNotEmpty) {
        final trainerId = data.first['sender_id']?.toString();
        log('getTrainerIdForTrainee: found trainer id=$trainerId');
        return trainerId;
      }
    } catch (e) {
      log('getTrainerIdForTrainee error: $e');
    }
    return null;
  }

  /// Fetches recent chat contacts from Supabase (fallback when REST backend is unavailable).
  Future<List<ChatUserModel>> getRecentChatsFromSupabase(
    String currentUserId,
  ) async {
    try {
      final summaries = await getChatSummaries(currentUserId);
      return summaries.entries
          .map(
            (e) => ChatUserModel(
              id: e.key,
              userName: safeTr(
                'chat.userWithId',
                fallback: 'مستخدم ${e.key}',
                args: [e.key],
              ),
              email: '',
              lastMessageDateTime: e.value.lastTimestamp,
              lastMessage: e.value.lastMessage,
              numOfUnReadMessages: e.value.unreadCount,
            ),
          )
          .toList();
    } catch (e) {
      log('Error fetching users from Supabase: $e');
      return [];
    }
  }
}
