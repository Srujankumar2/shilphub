import 'package:shilphub/core/constants/app_enums.dart';

/// Mirrors `conversations`, `conversation_members`, and `messages` tables.
class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.peerId,
    required this.peerName,
    required this.peerRole,
    required this.lastMessage,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.subject,
  });

  final String id;
  final String peerId;
  final String peerName;
  final UserRole peerRole;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unreadCount;
  final String? subject;
}

class MessageModel {
  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.sentAt,
    this.isRead = false,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime sentAt;
  final bool isRead;
}
