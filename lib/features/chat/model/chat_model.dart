import 'package:json_annotation/json_annotation.dart';

part 'chat_model.g.dart';

@JsonSerializable()
class ChatMessageModel {
  int? id;
  String? senderId;
  String? senderName;
  String? receiverId;
  String? receiverName;
  bool? isRead;
  int? messageType;
  String? message;
  String? timestamp;

  @JsonKey(includeFromJson: false, includeToJson: false)
  String? cloudId;

  @JsonKey(includeFromJson: false, includeToJson: false)
  String? clientTempId;

  /// `'sending'`, `'sent'`, `'delivered'`, `'read'`, or `'failed'`.
  @JsonKey(includeFromJson: false, includeToJson: false)
  String? status;

  @JsonKey(includeFromJson: false, includeToJson: false)
  bool? isDelivered;

  @JsonKey(includeFromJson: false, includeToJson: false)
  String? deliveredAt;

  @JsonKey(includeFromJson: false, includeToJson: false)
  String? readAt;

  ChatMessageModel({
    this.id,
    this.senderId,
    this.senderName,
    this.receiverId,
    this.receiverName,
    this.isRead,
    this.messageType,
    this.message,
    this.timestamp,
    this.cloudId,
    this.clientTempId,
    this.status,
    this.isDelivered,
    this.deliveredAt,
    this.readAt,
  });

  ChatMessageModel copyWith({
    int? id,
    String? senderId,
    String? senderName,
    String? receiverId,
    String? receiverName,
    bool? isRead,
    int? messageType,
    String? message,
    String? timestamp,
    String? cloudId,
    String? clientTempId,
    String? status,
    bool? isDelivered,
    String? deliveredAt,
    String? readAt,
  }) =>
      ChatMessageModel(
        id: id ?? this.id,
        senderId: senderId ?? this.senderId,
        senderName: senderName ?? this.senderName,
        receiverId: receiverId ?? this.receiverId,
        receiverName: receiverName ?? this.receiverName,
        isRead: isRead ?? this.isRead,
        messageType: messageType ?? this.messageType,
        message: message ?? this.message,
        timestamp: timestamp ?? this.timestamp,
        cloudId: cloudId ?? this.cloudId,
        clientTempId: clientTempId ?? this.clientTempId,
        status: status ?? this.status,
        isDelivered: isDelivered ?? this.isDelivered,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        readAt: readAt ?? this.readAt,
      );

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final model = _$ChatMessageModelFromJson(json);
    model.cloudId = json['cloudId']?.toString();
    model.clientTempId = json['clientTempId']?.toString();
    model.status = json['status']?.toString();
    model.isDelivered = json['isDelivered'] as bool?;
    model.deliveredAt = json['deliveredAt']?.toString();
    model.readAt = json['readAt']?.toString();
    return model;
  }

  Map<String, dynamic> toJson() {
    final map = _$ChatMessageModelToJson(this);
    if (cloudId != null) map['cloudId'] = cloudId;
    if (clientTempId != null) map['clientTempId'] = clientTempId;
    if (status != null) map['status'] = status;
    if (isDelivered != null) map['isDelivered'] = isDelivered;
    if (deliveredAt != null) map['deliveredAt'] = deliveredAt;
    if (readAt != null) map['readAt'] = readAt;
    return map;
  }
}
