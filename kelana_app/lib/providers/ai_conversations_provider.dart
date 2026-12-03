import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/parsed_intent.dart';
import 'api_client_provider.dart';
import 'auth_provider.dart';

class AiConversation {
  final String id;
  final String title;
  final String lastMessage;
  final DateTime updatedAt;
  final String status;

  const AiConversation({
    required this.id,
    required this.title,
    required this.lastMessage,
    required this.updatedAt,
    this.status = 'active',
  });

  factory AiConversation.fromJson(Map<String, dynamic> data) {
    final updatedAt = DateTime.tryParse(data['updatedAt'] as String? ?? '');
    return AiConversation(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? 'Percakapan baru',
      lastMessage: data['lastMessage'] as String? ?? '',
      updatedAt: updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      status: data['status'] as String? ?? 'active',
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
  final ApiClient _apiClient;

  AiConversationStore(this._apiClient);

  Stream<List<AiConversation>> watchConversations(String userId) {
    return Stream<List<AiConversation>>.multi((controller) async {
      var isCancelled = false;
      controller.onCancel = () => isCancelled = true;
      while (!isCancelled) {
        try {
          final response = await _apiClient.listChatSessions();
          final data = response['data'] as List<dynamic>;
          controller.add(data
              .map((item) => AiConversation.fromJson(
                  Map<String, dynamic>.from(item as Map)))
              .toList(growable: false));
        } catch (error, stackTrace) {
          controller.addError(error, stackTrace);
          return;
        }
        await Future<void>.delayed(const Duration(seconds: 15));
      }
    });
  }

  Future<AiConversationData> loadConversation(
    String userId,
    String conversationId,
  ) async {
    final response = await _apiClient.getChatSession(conversationId);
    final session = Map<String, dynamic>.from(response['session'] as Map);
    final messages = response['messages'] as List<dynamic>;
    final history = messages.map((message) {
      final data = Map<String, dynamic>.from(message as Map);
      return <String, String>{
        'role': data['role'] as String? ?? 'model',
        'text': data['text'] as String? ?? '',
      };
    }).toList(growable: false);
    final intentData = session['lastIntent'];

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
    String? messageId,
    int? sequence,
  }) async {
    await _apiClient.createChatSession(
      id: conversationId,
      title: title ?? 'Percakapan baru',
    );
    await _apiClient.appendChatMessage(
      sessionId: conversationId,
      messageId: messageId ??
          '${conversationId}_${sequence ?? DateTime.now().millisecondsSinceEpoch}_$role',
      role: role,
      text: text,
      sequence: sequence ?? DateTime.now().millisecondsSinceEpoch,
      title: title,
      parsedIntent: parsedIntent?.toJson(),
    );
  }

  Future<void> updateIntent({
    required String userId,
    required String conversationId,
    required ParsedIntent intent,
  }) {
    return _apiClient.updateChatSessionIntent(
      conversationId,
      intent.toJson(),
    );
  }

  Future<void> setStatus({
    required String userId,
    required String conversationId,
    required String status,
  }) {
    return _apiClient.setChatSessionStatus(conversationId, status);
  }
}

final aiConversationStoreProvider = Provider<AiConversationStore>((ref) {
  return AiConversationStore(ref.watch(apiClientProvider));
});

final aiConversationsProvider =
    StreamProvider.autoDispose<List<AiConversation>>((ref) {
  final userId = ref.watch(
    authProvider.select((state) => state.user?.userId),
  );
  if (userId == null) return Stream.value(const []);
  return ref.watch(aiConversationStoreProvider).watchConversations(userId);
});
