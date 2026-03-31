import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/message_model.dart';

class MessagingService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final CollectionReference<Map<String, dynamic>> _messagesCollection =
      _firestore.collection('messages');

  /// Identifiant stable pour une paire d’utilisateurs (Firebase Auth UID).
  static String conversationIdFor(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return '${sorted[0]}__${sorted[1]}';
  }

  static List<String> participantsFor(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return List<String>.from(sorted);
  }

  static Future<void> sendMessage({
    required String senderId,
    required String receiverId,
    required String content,
    String messageType = 'text',
  }) async {
    final cid = conversationIdFor(senderId, receiverId);
    final participants = participantsFor(senderId, receiverId);
    final message = MessageModel(
      senderId: senderId,
      receiverId: receiverId,
      content: content,
      timestamp: Timestamp.now(),
      isRead: false,
      messageType: messageType,
      conversationId: cid,
      participants: participants,
    );
    await _messagesCollection.add(message.toMap());
  }

  /// Messages entre deux utilisateurs (les plus récents en premier).
  static Stream<List<MessageModel>> getMessages(String userId1, String userId2) {
    final cid = conversationIdFor(userId1, userId2);
    return _messagesCollection
        .where('conversationId', isEqualTo: cid)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => MessageModel.fromDocument(doc))
              .toList(),
        );
  }

  /// Liste des conversations : derniers messages impliquant l’utilisateur.
  static Stream<List<Map<String, dynamic>>> getUserConversations(String userId) {
    return _messagesCollection
        .where('participants', arrayContains: userId)
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final byOther = <String, Map<String, dynamic>>{};
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final senderId = data['senderId'] as String? ?? '';
        final receiverId = data['receiverId'] as String? ?? '';
        final otherUserId = senderId == userId ? receiverId : senderId;
        if (otherUserId.isEmpty) continue;

        byOther.putIfAbsent(otherUserId, () {
          final isUnread = receiverId == userId && (data['isRead'] != true);
          return {
            'userId': otherUserId,
            'lastMessage': data['content'],
            'lastMessageTime': data['timestamp'],
            'isRead': !isUnread,
          };
        });
      }
      return byOther.values.toList();
    });
  }

  static Future<void> markMessageAsRead(String messageId) async {
    await _messagesCollection.doc(messageId).update({'isRead': true});
  }

  /// Marque tous les messages reçus dans cette conversation comme lus.
  static Future<void> markConversationAsRead({
    required String readerUid,
    required String otherUid,
  }) async {
    final cid = conversationIdFor(readerUid, otherUid);
    final snap = await _messagesCollection
        .where('conversationId', isEqualTo: cid)
        .where('receiverId', isEqualTo: readerUid)
        .get();

    final batch = _firestore.batch();
    var n = 0;
    for (final doc in snap.docs) {
      final read = doc.data()['isRead'] as bool? ?? false;
      if (read) continue;
      batch.update(doc.reference, {'isRead': true});
      n++;
      if (n >= 450) break;
    }
    if (n > 0) await batch.commit();
  }

  static Stream<int> getUnreadMessageCount(String userId) {
    return _messagesCollection
        .where('receiverId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }
}
