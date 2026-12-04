enum ChatMessageType {
  text,
  voice,
  offer,
  system;

  static ChatMessageType fromApi(String? value) {
    switch (value?.toLowerCase()) {
      case 'voice':
        return ChatMessageType.voice;
      case 'offer':
        return ChatMessageType.offer;
      case 'system':
        return ChatMessageType.system;
      default:
        return ChatMessageType.text;
    }
  }
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.bookingId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.type,
    this.body,
    this.translatedBody,
    this.originalLang,
    this.audioUrl,
    this.offerId,
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String senderId;
  final String senderName;
  final String senderRole;
  final ChatMessageType type;
  final String? body;
  final String? translatedBody;
  final String? originalLang;
  final String? audioUrl;
  final String? offerId;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isRead => readAt != null;

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final sender = json['sender'] as Map<String, dynamic>?;
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      bookingId: json['bookingId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? sender?['id']?.toString() ?? '',
      senderName: sender?['name']?.toString() ?? 'User',
      senderRole: sender?['role']?.toString() ?? 'customer',
      type: ChatMessageType.fromApi(json['type']?.toString()),
      body: json['body'] as String?,
      translatedBody: json['translatedBody'] as String?,
      originalLang: json['originalLang'] as String?,
      audioUrl: (json['audioUrl'] ?? json['mediaUrl']) as String?,
      offerId: json['offerId'] as String?,
      readAt: json['readAt'] != null
          ? DateTime.tryParse(json['readAt'].toString())?.toLocal()
          : null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }
}

class PriceOfferModel {
  const PriceOfferModel({
    required this.id,
    required this.bookingId,
    required this.proposedByRole,
    required this.amount,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String bookingId;
  final String proposedByRole; // customer | worker
  final int amount;
  final String status; // pending | accepted | rejected | countered
  final DateTime createdAt;

  bool get isPending => status == 'pending';

  factory PriceOfferModel.fromJson(Map<String, dynamic> json) {
    return PriceOfferModel(
      id: json['id']?.toString() ?? '',
      bookingId: json['bookingId']?.toString() ?? '',
      proposedByRole: json['proposedByRole']?.toString() ?? 'worker',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'pending',
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }
}

class ChatThreadSummary {
  const ChatThreadSummary({
    required this.bookingId,
    required this.status,
    required this.description,
    required this.counterpartName,
    this.counterpartPhone,
    this.agreedPrice,
    required this.unreadCount,
    this.lastMessage,
    required this.updatedAt,
  });

  final String bookingId;
  final String status;
  final String description;
  final String counterpartName;
  final String? counterpartPhone;
  final int? agreedPrice;
  final int unreadCount;
  final ChatMessageModel? lastMessage;
  final DateTime updatedAt;

  factory ChatThreadSummary.fromJson(Map<String, dynamic> json) {
    return ChatThreadSummary(
      bookingId: json['bookingId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      description: json['description']?.toString() ?? '',
      counterpartName: json['counterpartName']?.toString() ?? 'Kaarigar',
      counterpartPhone: json['counterpartPhone'] as String?,
      agreedPrice: (json['agreedPrice'] as num?)?.toInt(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      lastMessage: json['lastMessage'] is Map<String, dynamic>
          ? ChatMessageModel.fromJson(
              json['lastMessage'] as Map<String, dynamic>,
            )
          : null,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }
}

class ChatPollResponse {
  const ChatPollResponse({
    required this.messages,
    required this.offers,
    required this.bookingStatus,
    this.agreedPrice,
    this.priceMin,
    this.priceMax,
    required this.serverTime,
  });

  final List<ChatMessageModel> messages;
  final List<PriceOfferModel> offers;
  final String bookingStatus;
  final int? agreedPrice;
  final int? priceMin;
  final int? priceMax;
  final String serverTime;
}
