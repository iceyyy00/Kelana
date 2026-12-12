import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_client.dart';
import '../models/parsed_intent.dart';
import '../models/place.dart';
import '../models/itinerary.dart';
import 'api_client_provider.dart';
import 'ai_conversations_provider.dart';

export 'api_client_provider.dart' show apiClientProvider;

class TripCreationState {
  final bool isLoading;
  final String? loadingMessage;
  final String? errorMessage;
  final String rawQuery;
  final List<Map<String, String>> conversationHistory;
  final String? activeConversationId;
  final String? sessionId;
  final String? sessionTitle;
  final String sessionStatus;
  final DateTime? sessionUpdatedAt;
  final ParsedIntent? parsedIntent;
  final List<Place> recommendedPlaces;
  final List<Place> selectedPlaces;
  final Itinerary? builtItinerary;

  TripCreationState({
    this.isLoading = false,
    this.loadingMessage,
    this.errorMessage,
    this.rawQuery = '',
    this.conversationHistory = const [],
    this.activeConversationId,
    this.sessionId,
    this.sessionTitle,
    this.sessionStatus = 'ongoing',
    this.sessionUpdatedAt,
    this.parsedIntent,
    this.recommendedPlaces = const [],
    this.selectedPlaces = const [],
    this.builtItinerary,
  });

  TripCreationState copyWith({
    bool? isLoading,
    String? loadingMessage,
    String? errorMessage,
    String? rawQuery,
    List<Map<String, String>>? conversationHistory,
    String? activeConversationId,
    bool clearActiveConversation = false,
    String? sessionId,
    String? sessionTitle,
    String? sessionStatus,
    DateTime? sessionUpdatedAt,
    ParsedIntent? parsedIntent,
    bool clearParsedIntent = false,
    List<Place>? recommendedPlaces,
    List<Place>? selectedPlaces,
    Itinerary? builtItinerary,
  }) {
    return TripCreationState(
      isLoading: isLoading ?? this.isLoading,
      loadingMessage: loadingMessage,
      errorMessage: errorMessage,
      rawQuery: rawQuery ?? this.rawQuery,
      conversationHistory: conversationHistory ?? this.conversationHistory,
      activeConversationId: clearActiveConversation
          ? null
          : activeConversationId ?? this.activeConversationId,
      sessionId: sessionId ?? this.sessionId,
      sessionTitle: sessionTitle ?? this.sessionTitle,
      sessionStatus: sessionStatus ?? this.sessionStatus,
      sessionUpdatedAt: sessionUpdatedAt ?? this.sessionUpdatedAt,
      parsedIntent:
          clearParsedIntent ? null : parsedIntent ?? this.parsedIntent,
      recommendedPlaces: recommendedPlaces ?? this.recommendedPlaces,
      selectedPlaces: selectedPlaces ?? this.selectedPlaces,
      builtItinerary: builtItinerary ?? this.builtItinerary,
    );
  }
}

String? _titleForIntent(ParsedIntent intent) {
  final title = intent.conversationTitle?.trim();
  if (title != null && title.isNotEmpty) {
    return _limitTitle(title);
  }

  final summary = intent.userNotes.trim();
  if (summary.isNotEmpty) {
    return _limitTitle(summary);
  }

  final location = intent.location.trim();
  if (location.isNotEmpty) {
    return _limitTitle('Rencana perjalanan ke $location');
  }
  return null;
}

String _limitTitle(String title) =>
    String.fromCharCodes(title.runes.take(60)).trim();

class TripCreationNotifier extends StateNotifier<TripCreationState> {
  final ApiClient _apiClient;
  final AiConversationStore? _conversationStore;
  final String? Function()? _currentUserId;
  static const _uuid = Uuid();
  static const _sessionsKey = 'kelana_trip_sessions_v1';
  static const _activeSessionKey = 'kelana_active_trip_session_v1';

  TripCreationNotifier(
    this._apiClient, {
    AiConversationStore? conversationStore,
    String? Function()? currentUserId,
  })  : _conversationStore = conversationStore,
        _currentUserId = currentUserId,
        super(TripCreationState());

  /// Step 1: Submit raw query to Gemini via Backend Proxy
  Future<bool> submitPrompt(String query) async {
    if (query.trim().isEmpty) return false;

    final previousIntent = state.parsedIntent;
    final history = state.conversationHistory;
    final isNewConversation = state.activeConversationId == null;
    final conversationId = state.activeConversationId ?? _uuid.v4();
    final userMessage = query.trim();
    state = state.copyWith(
      isLoading: true,
      loadingMessage: 'Kelana sedang memahami pesan Anda...',
      errorMessage: null,
      rawQuery: userMessage,
      activeConversationId: conversationId,
      conversationHistory: _appendMessage(history, 'user', userMessage),
      clearParsedIntent: true,
    );
    var persistenceError = await _persistMessage(
      conversationId: conversationId,
      role: 'user',
      text: userMessage,
      title: isNewConversation ? 'Percakapan baru' : null,
      parsedIntent: previousIntent,
      messageId: '${conversationId}_${history.length}_user',
      sequence: history.length,
    );

    try {
      final intent = await _apiClient.parseIntent(
        userMessage,
        preferences: previousIntent?.toJson(),
        history: history.length <= 20
            ? history
            : history.sublist(history.length - 20),
      );
      final response =
          (intent.chatResponse != null && intent.chatResponse!.isNotEmpty)
              ? intent.chatResponse!
              : intent.userNotes;
      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        parsedIntent: intent,
        conversationHistory:
            _appendMessage(state.conversationHistory, 'model', response),
        errorMessage: persistenceError,
      );
      persistenceError = await _persistMessage(
            conversationId: conversationId,
            role: 'model',
            text: response,
            title: _titleForIntent(intent),
            parsedIntent: intent,
            messageId:
                '${conversationId}_${state.conversationHistory.length - 1}_model',
            sequence: state.conversationHistory.length - 1,
          ) ??
          persistenceError;
      if (persistenceError != null) {
        state = state.copyWith(errorMessage: persistenceError);
      }
      return true;
    } catch (e) {
      const response =
          'Maaf, terjadi gangguan saat memahami permintaan Anda. Silakan coba lagi.';
      final analysisError = 'Gagal menganalisis permintaan: ${e.toString()}';
      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        errorMessage: persistenceError == null
            ? analysisError
            : '$analysisError\n$persistenceError',
        conversationHistory:
            _appendMessage(state.conversationHistory, 'model', response),
      );
      final responsePersistenceError = await _persistMessage(
        conversationId: conversationId,
        role: 'model',
        text: response,
        messageId:
            '${conversationId}_${state.conversationHistory.length - 1}_model',
        sequence: state.conversationHistory.length - 1,
      );
      if (responsePersistenceError != null &&
          responsePersistenceError != persistenceError) {
        state = state.copyWith(
          errorMessage: '${state.errorMessage}\n$responsePersistenceError',
        );
      }
      return false;
    }
  }

  List<Map<String, String>> _appendMessage(
    List<Map<String, String>> history,
    String role,
    String text,
  ) {
    return [
      ...history,
      {'role': role, 'text': text},
    ];
  }

  Future<String?> _persistMessage({
    required String conversationId,
    required String role,
    required String text,
    String? title,
    ParsedIntent? parsedIntent,
    String? messageId,
    int? sequence,
  }) async {
    final userId = _currentUserId?.call();
    final store = _conversationStore;
    if (store == null || userId == null) return null;

    try {
      await store.appendMessage(
        userId: userId,
        conversationId: conversationId,
        role: role,
        text: text,
        title: title,
        parsedIntent: parsedIntent,
        messageId: messageId,
        sequence: sequence,
      );
      return null;
    } catch (e) {
      debugPrint('[AiConversations] Failed to save conversation: $e');
      return 'Percakapan gagal disimpan ke akun Anda. Periksa koneksi lalu coba lagi.';
    }
  }

  Future<void> _persistClosedSession(TripCreationState closedState) async {
    try {
      if (closedState.sessionId == null) return;
      final prefs = await SharedPreferences.getInstance();
      final sessionsJson = prefs.getString(_sessionsKey);
      final sessions = sessionsJson == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(
              jsonDecode(sessionsJson) as Map<String, dynamic>,
            );
      final lastMessage = closedState.conversationHistory.isEmpty
          ? ''
          : closedState.conversationHistory.last['text'] ?? '';
      sessions[closedState.sessionId!] = {
        'id': closedState.sessionId,
        'title': closedState.sessionTitle,
        'preview': lastMessage,
        'status': 'closed',
        'updatedAt':
            (closedState.sessionUpdatedAt ?? DateTime.now()).toIso8601String(),
        'history': closedState.conversationHistory,
        'parsedIntent': closedState.parsedIntent?.toJson(),
        'rawQuery': closedState.rawQuery,
      };
      await prefs.setString(_sessionsKey, jsonEncode(sessions));
    } catch (_) {
      // State remains usable when platform storage is unavailable.
    }
  }

  Future<void> _persistSession() async {
    try {
      if (state.sessionId == null) return;
      final prefs = await SharedPreferences.getInstance();
      final sessionsJson = prefs.getString(_sessionsKey);
      final sessions = sessionsJson == null
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(
              jsonDecode(sessionsJson) as Map<String, dynamic>,
            );

      final lastMessage = state.conversationHistory.isEmpty
          ? ''
          : state.conversationHistory.last['text'] ?? '';
      sessions[state.sessionId!] = {
        'id': state.sessionId,
        'title': state.sessionTitle,
        'preview': lastMessage,
        'status': state.sessionStatus,
        'updatedAt':
            (state.sessionUpdatedAt ?? DateTime.now()).toIso8601String(),
        'history': state.conversationHistory,
        'parsedIntent': state.parsedIntent?.toJson(),
        'rawQuery': state.rawQuery,
      };
      await prefs.setString(_sessionsKey, jsonEncode(sessions));
      await prefs.setString(_activeSessionKey, state.sessionId!);
    } catch (_) {
      // State remains usable when platform storage is unavailable.
    }
  }

  Future<Map<String, dynamic>> loadSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final sessionsJson = prefs.getString(_sessionsKey);
    if (sessionsJson == null) return {};
    return Map<String, dynamic>.from(
      jsonDecode(sessionsJson) as Map<String, dynamic>,
    );
  }

  Future<void> loadSession(String sessionId) async {
    final sessions = await loadSessions();
    final session =
        Map<String, dynamic>.from(sessions[sessionId] as Map<String, dynamic>);
    final history = (session['history'] as List<dynamic>? ?? const [])
        .map((message) => Map<String, String>.from(message as Map))
        .toList();
    final intentJson = session['parsedIntent'] as Map<String, dynamic>?;

    state = TripCreationState(
      conversationHistory: history,
      rawQuery: session['rawQuery'] as String? ?? '',
      sessionId: sessionId,
      sessionStatus: 'ongoing',
      sessionTitle: session['title'] as String?,
      sessionUpdatedAt:
          DateTime.tryParse(session['updatedAt'] as String? ?? ''),
      parsedIntent:
          intentJson == null ? null : ParsedIntent.fromJson(intentJson),
    );
    await _persistSession();
  }

  Future<void> closeSession() async {
    if (state.sessionId == null) return;
    state = state.copyWith(sessionStatus: 'closed');
    await _persistSession();
  }

  Future<void> deleteSession(String sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    final sessions = await loadSessions();
    sessions.remove(sessionId);
    await prefs.setString(_sessionsKey, jsonEncode(sessions));
    if (state.sessionId == sessionId) {
      state = TripCreationState();
      await prefs.remove(_activeSessionKey);
    }
  }

  Future<void> restoreActiveSession() async {
    final prefs = await SharedPreferences.getInstance();
    final sessionId = prefs.getString(_activeSessionKey);
    if (sessionId != null) await loadSession(sessionId);
  }

  /// Update parsed intent fields manually from confirmation card
  void updateParsedIntent(ParsedIntent newIntent) {
    state = state.copyWith(parsedIntent: newIntent);
    final userId = _currentUserId?.call();
    final conversationId = state.activeConversationId;
    final store = _conversationStore;
    if (store != null && userId != null && conversationId != null) {
      store
          .updateIntent(
        userId: userId,
        conversationId: conversationId,
        intent: newIntent,
      )
          .catchError((Object error) {
        debugPrint(
            '[AiConversations] Failed to save conversation intent: $error');
        state = state.copyWith(
          errorMessage: 'Perubahan rencana gagal disimpan ke percakapan Anda.',
        );
      });
    }
  }

  Future<void> openConversation(String conversationId) async {
    final userId = _currentUserId?.call();
    final store = _conversationStore;
    if (store == null || userId == null) {
      throw StateError('Masuk ke akun untuk membuka percakapan tersimpan.');
    }

    final conversation = await store.loadConversation(userId, conversationId);
    final lastUserMessage = conversation.messages.lastWhere(
      (message) => message['role'] == 'user',
      orElse: () => const {'text': ''},
    );
    state = TripCreationState(
      rawQuery: lastUserMessage['text'] ?? '',
      conversationHistory: conversation.messages,
      activeConversationId: conversationId,
      parsedIntent: conversation.parsedIntent,
    );
  }

  void loadItinerary(Itinerary itinerary) {
    state = state.copyWith(
      parsedIntent: itinerary.parsedIntent,
      recommendedPlaces: itinerary.places,
      selectedPlaces: itinerary.places,
      builtItinerary: itinerary,
    );
  }

  /// Step 2: Search places from Places API / Datasets based on confirmed intent
  Future<bool> fetchPlacesForIntent() async {
    final intent = state.parsedIntent;
    if (intent == null || intent.location.trim().isEmpty) {
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      loadingMessage: 'Mencari destinasi terbaik di ${intent.location}...',
      errorMessage: null,
    );

    try {
      final places = await _apiClient.searchPlaces(intent);
      // Pre-select top 4 places by default
      final defaultSelected = places.take(4).toList();

      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        recommendedPlaces: places,
        selectedPlaces: defaultSelected,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        errorMessage: 'Gagal mengambil rekomendasi tempat: ${e.toString()}',
      );
      return false;
    }
  }

  /// Toggle selection of place in recommendation list
  void togglePlaceSelection(Place place) {
    final current = [...state.selectedPlaces];
    final existsIndex = current.indexWhere((p) => p.placeId == place.placeId);

    if (existsIndex >= 0) {
      if (current.length > 1) {
        current.removeAt(existsIndex);
      }
    } else {
      current.add(place);
    }
    state = state.copyWith(selectedPlaces: current);
  }

  /// Step 3: Build a scheduled itinerary with Directions API
  Future<bool> buildItinerary() async {
    if (state.selectedPlaces.isEmpty) {
      state = state.copyWith(errorMessage: 'Pilih minimal 1 tempat destinasi.');
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      loadingMessage: 'Menyusun urutan rute dan estimasi waktu perjalanan...',
      errorMessage: null,
    );

    try {
      final itinerary = await _apiClient.buildItinerary(
        state.selectedPlaces,
        intent: state.parsedIntent,
      );

      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        builtItinerary: itinerary,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        loadingMessage: null,
        errorMessage: 'Gagal membuat itinerary: ${e.toString()}',
      );
      return false;
    }
  }

  /// Reorder stops (drag & drop) in itinerary view
  void reorderStops(int oldIndex, int newIndex) {
    final itin = state.builtItinerary;
    if (itin == null) return;

    final places = [...itin.places];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = places.removeAt(oldIndex);
    places.insert(newIndex, item);

    // Re-assign order numbers
    final updated = places.asMap().entries.map((entry) {
      return entry.value.copyWith(order: entry.key + 1);
    }).toList();

    state = state.copyWith(
      builtItinerary: itin.copyWith(places: updated),
    );
  }

  /// Toggle visited status of a place
  void toggleVisited(String placeId) {
    final itin = state.builtItinerary;
    if (itin == null) return;

    final updated = itin.places.map((p) {
      if (p.placeId == placeId) {
        return p.copyWith(visited: !p.visited);
      }
      return p;
    }).toList();

    state = state.copyWith(
      builtItinerary: itin.copyWith(places: updated),
    );
  }

  /// Remove a place from current built itinerary
  void removePlaceFromItinerary(String placeId) {
    final itin = state.builtItinerary;
    if (itin == null || itin.places.length <= 1) return;

    final updated = itin.places.where((p) => p.placeId != placeId).toList();
    final reordered = updated.asMap().entries.map((entry) {
      return entry.value.copyWith(order: entry.key + 1);
    }).toList();

    state = state.copyWith(
      builtItinerary: itin.copyWith(places: reordered),
    );
  }

  void openItinerary(Itinerary itinerary) {
    final usablePlaces =
        itinerary.places.where((place) => place.hasUsableName).toList();
    final itineraryWithUsablePlaces = itinerary.copyWith(places: usablePlaces);
    state = state.copyWith(
      builtItinerary: itineraryWithUsablePlaces,
      recommendedPlaces: usablePlaces,
      selectedPlaces: usablePlaces,
      parsedIntent: itineraryWithUsablePlaces.parsedIntent,
    );
  }

  void reset() {
    if (state.sessionId != null) {
      final closedState = state.copyWith(sessionStatus: 'closed');
      _persistClosedSession(closedState);
    }
    state = TripCreationState();
    SharedPreferences.getInstance().then((prefs) {
      prefs.remove(_activeSessionKey);
    }).catchError((_) {});
  }

  void newChat() {
    reset();
  }
}

final tripCreationProvider =
    StateNotifierProvider<TripCreationNotifier, TripCreationState>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final conversationStore = ref.watch(aiConversationStoreProvider);
  return TripCreationNotifier(
    apiClient,
    conversationStore: conversationStore,
    currentUserId: () => FirebaseAuth.instance.currentUser?.uid,
  );
});
