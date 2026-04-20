import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String? id;
  final String senderId;
  final String receiverId;
  final String content;
  final Timestamp timestamp;
  final bool isRead;
  final String messageType;
  final String conversationId;
  final List<String> participants;

  MessageModel({
    this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.timestamp,
    this.isRead = false,
    this.messageType = 'text',
    this.conversationId = '',
    this.participants = const [],
  });

  factory MessageModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final p = data['participants'];
    List<String> participantsList = [];
    if (p is List) {
      participantsList = p.map((e) => e.toString()).toList();
    }
    return MessageModel(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      receiverId: data['receiverId'] as String? ?? '',
      content: data['content'] as String? ?? '',
      timestamp: data['timestamp'] is Timestamp
          ? data['timestamp'] as Timestamp
          : Timestamp.now(),
      isRead: data['isRead'] as bool? ?? false,
      messageType: data['messageType'] as String? ?? 'text',
      conversationId: data['conversationId'] as String? ?? '',
      participants: participantsList,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'receiverId': receiverId,
      'content': content,
      'timestamp': timestamp,
      'isRead': isRead,
      'messageType': messageType,
      'conversationId': conversationId,
      'participants': participants,
    };
  }
}
