import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/chat/logic/chat_cubit.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/services/chat_presence_service.dart';
import 'package:team_ar/features/chat/services/supabase_chat_service.dart';

void main() {
  group('ChatPresenceService.formatStatusLabel', () {
    final refNow = DateTime(2026, 12, 8, 21, 30);

    test('returns متصل الآن when user is online', () {
      const status = PeerPresenceStatus(isOnline: true);
      expect(
        ChatPresenceService.formatStatusLabel(status, now: refNow),
        equals('متصل الآن'),
      );
    });

    test('formats last seen for today, yesterday, older date, and null', () {
      final todaySeen = PeerPresenceStatus(
        isOnline: false,
        lastSeenAt: DateTime(2026, 12, 8, 19, 5),
      );
      expect(
        ChatPresenceService.formatStatusLabel(todaySeen, now: refNow),
        equals('آخر ظهور اليوم الساعة 7:05 م'),
      );

      final yesterdaySeen = PeerPresenceStatus(
        isOnline: false,
        lastSeenAt: DateTime(2026, 12, 7, 9, 30),
      );
      expect(
        ChatPresenceService.formatStatusLabel(yesterdaySeen, now: refNow),
        equals('آخر ظهور أمس الساعة 9:30 ص'),
      );

      final olderSeen = PeerPresenceStatus(
        isOnline: false,
        lastSeenAt: DateTime(2026, 12, 3, 14, 15),
      );
      expect(
        ChatPresenceService.formatStatusLabel(olderSeen, now: refNow),
        equals('آخر ظهور 3/12 الساعة 2:15 م'),
      );

      const unknown = PeerPresenceStatus(isOnline: false, lastSeenAt: null);
      expect(
        ChatPresenceService.formatStatusLabel(unknown, now: refNow),
        equals('غير متصل'),
      );
    });
  });

  group('ChatMessageModel receipts serialization', () {
    test('round-trips isDelivered, deliveredAt, readAt, and status cleanly', () {
      final original = ChatMessageModel(
        cloudId: 'msg_101',
        senderId: 'coach_1',
        receiverId: 'trainee_1',
        message: 'عاش يا بطل',
        timestamp: '2026-12-08T18:00:00.000Z',
        isRead: true,
        isDelivered: true,
        deliveredAt: '2026-12-08T18:00:05.000Z',
        readAt: '2026-12-08T18:01:00.000Z',
        status: 'read',
      );

      final parsed = ChatMessageModel.fromJson(original.toJson());
      expect(parsed.cloudId, equals('msg_101'));
      expect(parsed.isDelivered, isTrue);
      expect(parsed.isRead, isTrue);
      expect(parsed.deliveredAt, equals('2026-12-08T18:00:05.000Z'));
      expect(parsed.readAt, equals('2026-12-08T18:01:00.000Z'));
      expect(parsed.status, equals('read'));

      final updated = parsed.copyWith(status: 'delivered', isRead: false);
      expect(updated.status, equals('delivered'));
      expect(updated.isRead, isFalse);
      expect(updated.isDelivered, isTrue);
    });
  });

  group('ChatCubit.enrichContactsWithSummaries', () {
    test('authoritative Supabase unreadCount=0 clears stale legacy badge', () {
      final contacts = [
        ChatUserModel(
          id: 'u_1',
          userName: 'أحمد',
          numOfUnReadMessages: 5, // Stale ASP.NET badge
          lastMessageDateTime: '2026-12-08T10:00:00Z',
        ),
        ChatUserModel(
          id: 'u_2',
          userName: 'محمود',
          numOfUnReadMessages: 2, // No Supabase summary yet, recently read
          lastMessageDateTime: '2026-12-08T09:00:00Z',
        ),
      ];

      final Map<String, ChatSummaryInfo> summaries = {
        'u_1': (
          lastMessage: 'تمام يا كابتن',
          lastTimestamp: '2026-12-08T20:00:00Z',
          unreadCount: 0,
        ),
      };

      final enriched = ChatCubit.enrichContactsWithSummaries(
        contacts,
        summaries,
        recentlyReadPeerIds: {'u_2'},
      );

      expect(enriched[0].numOfUnReadMessages, equals(0));
      expect(enriched[0].lastMessage, equals('تمام يا كابتن'));
      expect(enriched[1].numOfUnReadMessages, equals(0));
    });
  });
}
