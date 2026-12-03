import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/parsed_intent.dart';
import 'auth_provider.dart';

class AiConversation {
  final String id;
  final String title;
  final String lastMessage;
  final DateTime updatedAt;

  const AiConversation({
    required this.id,
    required this.title,
    required this.lastMessage,
    required this.updatedAt,
  });

  factory AiConversation.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final updatedAt = data['updatedAt'];
    return AiConversation(
      id: document.id,
      title: data['title'] as String? ?? 'Percakapan baru',
      lastMessage: data['lastMessage'] as String? ?? '',
      updatedAt: updatedAt is Timestamp
          ? updatedAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class AiConversationData {
  final List<Map<String, String>> messages;
  final ParsedIntent? parsedIntent;

  const AiConversationData({
    required this.messages,
    required this.parsedIntent,
  });
}

class AiConversationStore {
  final FirebaseFirestore _firestore;

  AiConversationStore(this._firestore);

  CollectionReference<Map<String, dynamic>> _conversations(String userId) =>
      _firestore.collection('users').doc(userId).collection('conversations');

  Stream<List<AiConversation>> watchConversations(String userId) {
    return _conversations(userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(AiConversation.fromDocument)
            .toList(growable: false));
  }

  Future<AiConversationData> loadConversation(
    String userId,
    String conversationId,
  ) async {
    final conversation = await _conversations(userId).doc(conversationId).get();
    if (!conversation.exists) {
      throw StateError('Percakapan tidak ditemukan.');
    }

    final messages = await conversation.reference
        .collection('messages')
        .orderBy('createdAt')
        .get();
    final history = messages.docs.map((message) {
      final data = message.data();
      return <String, String>{
        'role': data['role'] as String? ?? 'model',
        'text': data['text'] as String? ?? '',
      };
    }).toList(growable: false);
    final intentData = conversation.data()?['parsedIntent'];

    return AiConversationData(
      messages: history,
      parsedIntent: intentData is Map<String, dynamic>
          ? ParsedIntent.fromJson(intentData)
          : null,
    );
  }

  Future<void> appendMessage({
    required String userId,
    required String conversationId,
    required String role,
    required String text,
    String? title,
    ParsedIntent? parsedIntent,
  }) async {
    final conversation = _conversations(userId).doc(conversationId);
    final message = conversation.collection('messages').doc();
    final metadata = <String, dynamic>{
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (title != null) metadata['title'] = title;
    if (parsedIntent != null) {
      metadata['parsedIntent'] = parsedIntent.toJson();
    }

    final batch = _firestore.batch()
      ..set(conversation, metadata, SetOptions(merge: true))
      ..set(message, {
        'role': role,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
  }

  Future<void> updateIntent({
    required String userId,
    required String conversationId,
    required ParsedIntent intent,
  }) {
    return _conversations(userId)
        .doc(conversationId)
        .set({'parsedIntent': intent.toJson()}, SetOptions(merge: true));
  }
}

final aiConversationStoreProvider = Provider<AiConversationStore>((ref) {
  return AiConversationStore(FirebaseFirestore.instance);
});

final aiConversationsProvider =
    StreamProvider.autoDispose<List<AiConversation>>((ref) {
  final userId = ref.watch(
    authProvider.select((state) => state.user?.userId),
  );
  if (userId == null) return Stream.value(const []);
  return ref.watch(aiConversationStoreProvider).watchConversations(userId);
});
