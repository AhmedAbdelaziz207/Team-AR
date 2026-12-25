import 'dart:convert';
import 'dart:developer';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/chat_model.dart';
import '../model/chat_user_model.dart';

class ChatStorage {
  static const String _chatMessagesPrefix = 'chat_messages_';
  static const String _chatUsersKey = 'chat_users';
  static const String _lastSyncKey = 'last_chat_sync';
  static const String _readWatermarksKey = 'chat_read_watermarks_v1';
  static const int _maxStoredMessages = 200;

  /// Advances the local persistent read watermark for [peerId] under [currentUserId].
  Future<void> markPeerReadAt(
    String currentUserId,
    String peerId,
    DateTime readAtUtc,
  ) async {
    final uid = currentUserId.trim();
    final pid = peerId.trim();
    if (uid.isEmpty || pid.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_readWatermarksKey);
      final Map<String, dynamic> map = (raw != null && raw.isNotEmpty)
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};

      final compositeKey = '$uid::$pid';
      final normalizedNew = readAtUtc.toUtc();
      final existing =
          DateTime.tryParse(map[compositeKey]?.toString() ?? '')?.toUtc();

      if (existing != null && !normalizedNew.isAfter(existing)) {
        return;
      }

      map[compositeKey] = normalizedNew.toIso8601String();
      await prefs.setString(_readWatermarksKey, jsonEncode(map));
    } catch (e) {
      log('ChatStorage.markPeerReadAt error: $e');
    }
  }

  /// Returns persistent UTC read watermarks keyed by `peerId` for [currentUserId].
  Future<Map<String, DateTime>> getReadWatermarks(String currentUserId) async {
    final uid = currentUserId.trim();
    if (uid.isEmpty) return const {};

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_readWatermarksKey);
      if (raw == null || raw.isEmpty) return const {};

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};

      final prefix = '$uid::';
      final result = <String, DateTime>{};
      decoded.forEach((k, v) {
        final keyStr = k?.toString() ?? '';
        if (keyStr.startsWith(prefix)) {
          final peerId = keyStr.substring(prefix.length);
          final dt = DateTime.tryParse(v?.toString() ?? '')?.toUtc();
          if (peerId.isNotEmpty && dt != null) {
            result[peerId] = dt;
          }
        }
      });
      return result;
    } catch (e) {
      log('ChatStorage.getReadWatermarks error: $e');
      return const {};
    }
  }

  static DateTime _parseTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.tryParse(raw.trim()) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Saves conversation messages sorted in ascending chronological order
  /// (oldest -> newest), retaining the most recent [_maxStoredMessages] items.
  Future<void> saveMessages(
    String userId,
    List<ChatMessageModel> messages,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _chatMessagesPrefix + userId;

      var copy = List<ChatMessageModel>.from(messages);
      copy.sort(
        (a, b) => _parseTime(a.timestamp).compareTo(_parseTime(b.timestamp)),
      );

      if (copy.length > _maxStoredMessages) {
        copy = copy.sublist(copy.length - _maxStoredMessages);
      }

      final messagesJson = copy.map((msg) => msg.toJson()).toList();
      await prefs.setString(key, jsonEncode(messagesJson));
    } catch (e) {
      log('ChatStorage.saveMessages error: $e');
    }
  }

  /// Returns cached conversation messages in ascending chronological order.
  Future<List<ChatMessageModel>> getMessages(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _chatMessagesPrefix + userId;
      final messagesJson = prefs.getString(key);

      if (messagesJson == null || messagesJson.isEmpty) return [];

      final List decodedList = jsonDecode(messagesJson) as List;
      final messages = decodedList
          .whereType<Map>()
          .map((json) =>
              ChatMessageModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();

      messages.sort(
        (a, b) => _parseTime(a.timestamp).compareTo(_parseTime(b.timestamp)),
      );

      return messages;
    } catch (e) {
      log('ChatStorage.getMessages error: $e');
      return [];
    }
  }

  Future<void> saveUsers(List<ChatUserModel> users) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = users.map((user) => user.toJson()).toList();
      await prefs.setString(_chatUsersKey, jsonEncode(usersJson));
    } catch (e) {
      log('ChatStorage.saveUsers error: $e');
    }
  }

  Future<List<ChatUserModel>> getUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final usersJson = prefs.getString(_chatUsersKey);

      if (usersJson == null || usersJson.isEmpty) return [];

      final List decodedList = jsonDecode(usersJson) as List;
      return decodedList
          .whereType<Map>()
          .map((json) => ChatUserModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();
    } catch (e) {
      log('ChatStorage.getUsers error: $e');
      return [];
    }
  }

  Future<void> saveLastSyncTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().toIso8601String();
      await prefs.setString(_lastSyncKey, now);
    } catch (e) {
      log('ChatStorage.saveLastSyncTime error: $e');
    }
  }

  Future<DateTime?> getLastSyncTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final timeString = prefs.getString(_lastSyncKey);
      if (timeString == null || timeString.isEmpty) return null;
      return DateTime.tryParse(timeString);
    } catch (e) {
      log('ChatStorage.getLastSyncTime error: $e');
      return null;
    }
  }

  Future<void> addMessage(String userId, ChatMessageModel message) async {
    try {
      final messages = await getMessages(userId);
      messages.add(message);
      await saveMessages(userId, messages);
    } catch (e) {
      log('ChatStorage.addMessage error: $e');
    }
  }
}
