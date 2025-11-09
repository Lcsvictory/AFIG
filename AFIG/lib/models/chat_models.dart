// 채팅 관련 데이터 모델

// 채팅방 모델
class ChatRoom {
  final int id;
  final String title;
  final String partnerId;
  final String partnerName;
  final bool partnerIsAnonymous;
  final String? lastMessage;
  final DateTime? lastMessageTime;
  final bool hasUnread;
  final bool isPartnerLeft;
  final DateTime updatedAt;

  ChatRoom({
    required this.id,
    required this.title,
    required this.partnerId,
    required this.partnerName,
    required this.partnerIsAnonymous,
    this.lastMessage,
    this.lastMessageTime,
    required this.hasUnread,
    required this.isPartnerLeft,
    required this.updatedAt,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    return ChatRoom(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      partnerId: json['partner_id'] ?? '',
      partnerName: json['partner_name'] ?? '알 수 없음',
      partnerIsAnonymous: json['partner_is_anonymous'] ?? false,
      lastMessage: json['last_message'],
      lastMessageTime: json['last_message_time'] != null
          ? DateTime.parse(json['last_message_time'])
          : null,
      hasUnread: json['has_unread'] ?? false,
      isPartnerLeft: json['is_partner_left'] ?? false,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : DateTime.now(),
    );
  }

  // 시간 표시 포맷
  String getTimeDisplay() {
    if (lastMessageTime == null) return '';
    
    final now = DateTime.now();
    final difference = now.difference(lastMessageTime!);
    
    if (difference.inDays == 0) {
      // 오늘
      final hour = lastMessageTime!.hour;
      final minute = lastMessageTime!.minute.toString().padLeft(2, '0');
      final period = hour < 12 ? '오전' : '오후';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$period $displayHour:$minute';
    } else if (difference.inDays == 1) {
      // 어제
      return '어제';
    } else {
      // 그 이전
      return '${lastMessageTime!.month.toString().padLeft(2, '0')}/${lastMessageTime!.day.toString().padLeft(2, '0')}';
    }
  }

  // 메시지 미리보기 (최대 30자)
  String getMessagePreview() {
    if (lastMessage == null || lastMessage!.isEmpty) return '';
    if (lastMessage!.length <= 30) return lastMessage!;
    return '${lastMessage!.substring(0, 30)}...';
  }
}

// 채팅 메시지 모델
class ChatMessage {
  final int id;
  final String senderId;
  final String content;
  final bool isRead;
  final DateTime createdAt;
  final bool isMine;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.isRead,
    required this.createdAt,
    required this.isMine,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] ?? 0,
      senderId: json['sender_id'] ?? '',
      content: json['content'] ?? '',
      isRead: json['is_read'] ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      isMine: json['is_mine'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_id': senderId,
      'content': content,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
      'is_mine': isMine,
    };
  }

  // 시간 표시 포맷
  String getTimeDisplay() {
    final hour = createdAt.hour;
    final minute = createdAt.minute.toString().padLeft(2, '0');
    final period = hour < 12 ? '오전' : '오후';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$period $displayHour:$minute';
  }

  // 날짜 표시 (날짜가 다를 때 구분선용)
  String getDateDisplay() {
    final now = DateTime.now();
    final messageDate = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    
    if (messageDate == today) {
      return '오늘';
    } else if (messageDate == yesterday) {
      return '어제';
    } else {
      return '${createdAt.year}년 ${createdAt.month}월 ${createdAt.day}일';
    }
  }
}
