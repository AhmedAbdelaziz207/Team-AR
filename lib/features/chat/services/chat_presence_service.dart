import 'dart:async';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/services/supabase_chat_service.dart';

@immutable
class PeerPresenceStatus {
  final bool isOnline;
  final DateTime? lastSeenAt;

  const PeerPresenceStatus({
    required this.isOnline,
    this.lastSeenAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeerPresenceStatus &&
          isOnline == other.isOnline &&
          lastSeenAt == other.lastSeenAt;

  @override
  int get hashCode => Object.hash(isOnline, lastSeenAt);
}

/// Manages live WhatsApp-style online presence, last-seen timestamps, and
/// automatic incoming message delivery marking across the app lifecycle.
class ChatPresenceService {
  ChatPresenceService._();
  static final ChatPresenceService instance = ChatPresenceService._();

  static const String _presenceChannelName = 'team_ar_presence_v1';

  SupabaseClient get _client => Supabase.instance.client;

  final StreamController<Set<String>> _onlineUsersController =
      StreamController<Set<String>>.broadcast();

  Set<String> _onlineUserIds = <String>{};
  final Map<String, DateTime> _localLastSeenCache = <String, DateTime>{};
  bool _hasPresenceSynced = false;

  String? _currentUserId;
  RealtimeChannel? _presenceChannel;
  RealtimeChannel? _deliveryChannel;
  Timer? _heartbeatTimer;

  Stream<Set<String>> get onlineUsersStream => _onlineUsersController.stream;
  Set<String> get currentOnlineUserIds => Set.unmodifiable(_onlineUserIds);
  bool isUserOnline(String userId) =>
      userId.isNotEmpty && _onlineUserIds.contains(userId);

  /// Formats WhatsApp-style Arabic presence text for the chat header.
  static String formatStatusLabel(
    PeerPresenceStatus status, {
    DateTime? now,
  }) {
    if (status.isOnline) {
      return safeTr('chat.onlineNow', fallback: 'متصل الآن');
    }
    final seen = status.lastSeenAt?.toLocal();
    if (seen == null) {
      return safeTr('chat.offline', fallback: 'غير متصل');
    }

    final ref = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ref.year, ref.month, ref.day);
    final seenDay = DateTime(seen.year, seen.month, seen.day);
    final diffDays = today.difference(seenDay).inDays;
    final timeStr = _formatTime12h(seen);

    if (diffDays == 0) {
      return safeTr(
        'chat.lastSeenToday',
        fallback: 'آخر ظهور اليوم الساعة $timeStr',
        args: [timeStr],
      );
    }
    if (diffDays == 1) {
      return safeTr(
        'chat.lastSeenYesterday',
        fallback: 'آخر ظهور أمس الساعة $timeStr',
        args: [timeStr],
      );
    }
    return safeTr(
      'chat.lastSeenDate',
      fallback: 'آخر ظهور ${seen.day}/${seen.month} الساعة $timeStr',
      args: ['${seen.day}', '${seen.month}', timeStr],
    );
  }

  static String _formatTime12h(DateTime dt) {
    final hour12 = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final period = dt.hour >= 12
        ? safeTr('common.pm', fallback: 'م')
        : safeTr('common.am', fallback: 'ص');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  Future<String?> _resolveCurrentUserId() async {
    String? id = await SharedPreferencesHelper.getString(AppConstants.userId);
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    if ((id == null || id.isEmpty) && token != null && token.isNotEmpty) {
      id = JwtHelper.extractUserId(token);
      if (id != null && id.isNotEmpty) {
        await SharedPreferencesHelper.setString(AppConstants.userId, id);
      }
    }
    if (id != null && id.isNotEmpty) return id;
    final role = await SharedPreferencesHelper.getString(AppConstants.userRole);
    final normRole = role?.toLowerCase().trim() ?? '';
    if (normRole == 'admin' || normRole == 'adimn') return 'admin';
    return null;
  }

  /// Marks this user online, syncs pending deliveries, and listens for new messages.
  Future<void> onAppResumed() async {
    final userId = await _resolveCurrentUserId();
    if (userId == null || userId.isEmpty) return;

    if (_currentUserId != null && _currentUserId != userId) {
      await _teardownChannels();
    }
    _currentUserId = userId;

    await _ensurePresenceChannel(userId);
    _ensureDeliveryChannel(userId);
    _startHeartbeat(userId);

    unawaited(_upsertPresenceRow(userId, isOnline: true));
    unawaited(SupabaseChatService().markMessagesAsDelivered(userId));
  }

  /// Marks this user offline with current timestamp when app goes to background.
  Future<void> onAppBackgrounded() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;

    if (_deliveryChannel != null) {
      try {
        await _client.removeChannel(_deliveryChannel!);
      } catch (_) {}
      _deliveryChannel = null;
    }

    if (_presenceChannel != null) {
      try {
        await _presenceChannel!.untrack();
      } catch (_) {}
    }

    final userId = _currentUserId;
    if (userId != null && userId.isNotEmpty) {
      _onlineUserIds.remove(userId);
      _localLastSeenCache[userId] = DateTime.now();
      _emitOnlineSet();
      await _upsertPresenceRow(userId, isOnline: false);
    }
  }

  /// Fully goes offline and closes Realtime presence channels (use on logout/delete).
  Future<void> goOfflineAndDisconnect() async {
    await onAppBackgrounded();
    await _teardownChannels();
    _currentUserId = null;
    _hasPresenceSynced = false;
    _onlineUserIds = <String>{};
    _emitOnlineSet();
  }

  Future<void> _ensurePresenceChannel(String userId) async {
    if (_presenceChannel != null) {
      try {
        await _presenceChannel!.track({
          'user_id': userId,
          'online_at': DateTime.now().toUtc().toIso8601String(),
        });
      } catch (_) {}
      return;
    }

    try {
      final channel = _client.channel(
        _presenceChannelName,
        opts: RealtimeChannelConfig(key: userId, enabled: true),
      );
      channel
        ..onPresenceSync((_) {
          _syncFromChannel(channel);
        })
        ..onPresenceJoin((_) {
          _syncFromChannel(channel);
        })
        ..onPresenceLeave((RealtimePresenceLeavePayload payload) {
          final now = DateTime.now();
          if (payload.key.isNotEmpty) {
            _localLastSeenCache[payload.key] = now;
          }
          for (final p in payload.leftPresences) {
            final uid = p.payload['user_id']?.toString();
            if (uid != null && uid.isNotEmpty) {
              _localLastSeenCache[uid] = now;
            }
          }
          _syncFromChannel(channel);
        })
        ..subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(
              channel.track({
                'user_id': userId,
                'online_at': DateTime.now().toUtc().toIso8601String(),
              }),
            );
          }
        });
      _presenceChannel = channel;
    } catch (e) {
      log('ChatPresenceService._ensurePresenceChannel error: $e');
    }
  }

  void _syncFromChannel(RealtimeChannel channel) {
    final states = channel.presenceState();
    final Set<String> next = <String>{};
    for (final s in states) {
      if (s.key.isNotEmpty) next.add(s.key);
      for (final p in s.presences) {
        final uid = p.payload['user_id']?.toString();
        if (uid != null && uid.isNotEmpty) next.add(uid);
      }
    }
    _hasPresenceSynced = true;
    _onlineUserIds = next;
    _emitOnlineSet();
  }

  void _emitOnlineSet() {
    if (!_onlineUsersController.isClosed) {
      _onlineUsersController.add(Set.unmodifiable(_onlineUserIds));
    }
  }

  void _ensureDeliveryChannel(String userId) {
    if (_deliveryChannel != null) return;
    try {
      _deliveryChannel = _client.channel(
        'delivery_${userId}_${DateTime.now().microsecondsSinceEpoch}',
      )
        ..onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chats',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'receiver_id',
            value: userId,
          ),
          callback: (payload) {
            final senderId = payload.newRecord['sender_id']?.toString();
            unawaited(
              SupabaseChatService()
                  .markMessagesAsDelivered(userId, fromSenderId: senderId),
            );
          },
        )
        ..subscribe();
    } catch (e) {
      log('ChatPresenceService._ensureDeliveryChannel error: $e');
    }
  }

  void _startHeartbeat(String userId) {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => unawaited(_upsertPresenceRow(userId, isOnline: true)),
    );
  }

  Future<void> _upsertPresenceRow(
    String userId, {
    required bool isOnline,
  }) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _client.from('user_presence').upsert({
        'user_id': userId,
        'is_online': isOnline,
        'last_seen_at': nowIso,
        'updated_at': nowIso,
      });
    } catch (_) {
      // Optional table pre-migration; live Realtime Presence continues working.
    }
  }

  Future<void> _teardownChannels() async {
    if (_presenceChannel != null) {
      try {
        await _client.removeChannel(_presenceChannel!);
      } catch (_) {}
      _presenceChannel = null;
    }
    if (_deliveryChannel != null) {
      try {
        await _client.removeChannel(_deliveryChannel!);
      } catch (_) {}
      _deliveryChannel = null;
    }
  }

  /// Watches a specific chat peer's online state & last-seen timestamp live.
  Stream<PeerPresenceStatus> watchPeerPresence(
    String peerId, {
    DateTime? fallbackLastActivity,
  }) {
    late final StreamController<PeerPresenceStatus> controller;
    StreamSubscription<Set<String>>? onlineSub;
    RealtimeChannel? dbChannel;
    bool disposed = false;

    bool dbOnline = false;
    DateTime? dbUpdatedAt;
    DateTime? dbLastSeenAt;

    void emitCurrent() {
      if (disposed || controller.isClosed) return;
      final bool realtimeOnline = _onlineUserIds.contains(peerId);
      final bool dbFreshOnline = dbOnline &&
          dbUpdatedAt != null &&
          DateTime.now().toUtc().difference(dbUpdatedAt!).inSeconds < 75;

      // Trust live Presence channel once synced; use fresh DB row as secondary fallback.
      final bool isOnline =
          realtimeOnline || (!_hasPresenceSynced && dbFreshOnline);

      final DateTime? lastSeen = isOnline
          ? null
          : (_localLastSeenCache[peerId] ?? dbLastSeenAt ?? fallbackLastActivity);

      controller.add(PeerPresenceStatus(isOnline: isOnline, lastSeenAt: lastSeen));
    }

    Future<void> fetchDbRow() async {
      try {
        final row = await _client
            .from('user_presence')
            .select('is_online, last_seen_at, updated_at')
            .eq('user_id', peerId)
            .maybeSingle();
        if (row != null && !disposed) {
          dbOnline = row['is_online'] == true;
          dbLastSeenAt = DateTime.tryParse(row['last_seen_at']?.toString() ?? '')
              ?.toLocal();
          dbUpdatedAt =
              DateTime.tryParse(row['updated_at']?.toString() ?? '')?.toUtc();
          emitCurrent();
        }
      } catch (_) {}
    }

    controller = StreamController<PeerPresenceStatus>(
      onListen: () {
        if (peerId.isEmpty) {
          controller.add(const PeerPresenceStatus(isOnline: false));
          return;
        }

        emitCurrent();
        unawaited(fetchDbRow());

        onlineSub = onlineUsersStream.listen((_) => emitCurrent());

        try {
          dbChannel = _client.channel(
            'peer_presence_${peerId}_${DateTime.now().microsecondsSinceEpoch}',
          )
            ..onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'user_presence',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'user_id',
                value: peerId,
              ),
              callback: (payload) {
                if (disposed) return;
                final rec = payload.newRecord;
                if (rec.isNotEmpty) {
                  dbOnline = rec['is_online'] == true;
                  dbLastSeenAt =
                      DateTime.tryParse(rec['last_seen_at']?.toString() ?? '')
                          ?.toLocal();
                  dbUpdatedAt =
                      DateTime.tryParse(rec['updated_at']?.toString() ?? '')
                          ?.toUtc();
                  emitCurrent();
                }
              },
            )
            ..subscribe();
        } catch (_) {}
      },
      onCancel: () async {
        disposed = true;
        await onlineSub?.cancel();
        if (dbChannel != null) {
          try {
            await _client.removeChannel(dbChannel!);
          } catch (_) {}
        }
      },
    );

    return controller.stream;
  }
}
