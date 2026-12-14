class ConversationModel {
  final String id;
  final String? cargoId;
  final String? shipmentId;
  final String cargoOwnerId;
  final String carrierUserId;
  final DateTime createdAt;
  /// The service / shop page the chat started from (0100, set only by the
  /// server); null = a person-to-person or load chat.
  final String? serviceId;
  final String? serviceName;
  /// 'service' | 'shop'.
  final String? serviceKind;
  /// The TIR Bazarı ad the chat started from (0155, set only by the
  /// server) and its name ("Volvo FH 500 — 2018").
  final String? marketListingId;
  final String? marketTitle;

  ConversationModel({
    required this.id,
    this.cargoId,
    this.shipmentId,
    required this.cargoOwnerId,
    required this.carrierUserId,
    DateTime? createdAt,
    this.serviceId,
    this.serviceName,
    this.serviceKind,
    this.marketListingId,
    this.marketTitle,
  }) : createdAt = createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool get isPageChat => serviceId != null || (serviceName ?? '').isNotEmpty || isMarketChat;

  /// Started from a TIR Bazarı ad (0155).
  bool get isMarketChat => marketListingId != null || (marketTitle ?? '').isNotEmpty;

  /// The other participant's user id, from [me]'s point of view.
  String otherParticipant(String me) => me == cargoOwnerId ? carrierUserId : cargoOwnerId;

  factory ConversationModel.fromJson(Map<String, dynamic> j) => ConversationModel(
        id: j['id'] as String,
        cargoId: j['cargo_id'] as String?,
        shipmentId: j['shipment_id'] as String?,
        cargoOwnerId: j['cargo_owner_id'] as String,
        carrierUserId: j['carrier_user_id'] as String,
        createdAt: j['created_at'] is String ? DateTime.tryParse(j['created_at'] as String) : null,
        serviceId: j['service_id'] as String?,
        serviceName: j['service_name'] as String?,
        serviceKind: j['service_kind'] as String?,
        marketListingId: j['market_listing_id'] as String?,
        marketTitle: j['market_title'] as String?,
      );
}

class MessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String receiverId;
  final String? message;
  final String? attachmentId;
  // Attachment fields from migration 0010 (null on plain text messages,
  // and on every message before that migration runs).
  final String? attachmentPath;
  final String? attachmentType; // 'image' | 'file' | 'audio'
  final String? attachmentName;
  final int? attachmentSize;
  final int? audioDurationMs;
  final DateTime? readAt;
  final DateTime createdAt;
  /// Set when the sender deleted the message for everyone (0031).
  final DateTime? deletedAt;
  /// Deleted by the founder without a trace (0048): not shown at all.
  final bool deletedSilent;
  /// Written to me by someone I blocked (0136): never shown, never counted.
  final bool blockedDrop;

  bool get hasAttachment => attachmentPath != null && attachmentPath!.isNotEmpty;
  bool get isDeleted => deletedAt != null;

  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.receiverId,
    this.message,
    this.attachmentId,
    this.attachmentPath,
    this.attachmentType,
    this.attachmentName,
    this.attachmentSize,
    this.audioDurationMs,
    this.readAt,
    required this.createdAt,
    this.deletedAt,
    this.deletedSilent = false,
    this.blockedDrop = false,
  });

  factory MessageModel.fromJson(Map<String, dynamic> j) => MessageModel(
        id: j['id'] as String,
        conversationId: j['conversation_id'] as String,
        senderId: j['sender_id'] as String,
        receiverId: j['receiver_id'] as String,
        message: j['message'] as String?,
        attachmentId: j['attachment_id'] as String?,
        attachmentPath: j['attachment_path'] as String?,
        attachmentType: j['attachment_type'] as String?,
        attachmentName: j['attachment_name'] as String?,
        attachmentSize: (j['attachment_size'] as num?)?.toInt(),
        audioDurationMs: (j['audio_duration_ms'] as num?)?.toInt(),
        readAt: j['read_at'] != null ? DateTime.parse(j['read_at']) : null,
        createdAt: DateTime.parse(j['created_at'] as String),
        deletedAt: j['deleted_at'] is String ? DateTime.tryParse(j['deleted_at'] as String) : null,
        deletedSilent: j['deleted_silent'] == true,
        blockedDrop: j['blocked_drop'] == true,
      );
}
