import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kelana_app/core/network/api_client.dart';
import 'package:kelana_app/models/itinerary.dart';
import 'package:kelana_app/models/parsed_intent.dart';
import 'package:kelana_app/providers/saved_itineraries_provider.dart';
import 'package:kelana_app/providers/trip_creation_provider.dart';

void main() {
  late ApiClient apiClient;

  setUp(() {
    apiClient = ApiClient(customBaseUrl: 'http://127.0.0.1:1/');
  });

  group('ApiClient.parseIntent guardrail', () {
    test('returns a local response for a short greeting', () async {
      final intent = await apiClient.parseIntent('  HALO  ');

      expect(intent.location, isEmpty);
      expect(intent.userNotes, contains('Halo!'));
      expect(intent.userNotes, contains('kota atau destinasi'));
      expect(intent.budget, 0);
      expect(intent.categories, isEmpty);
    });

    test('returns a local response for a query shorter than five characters',
        () async {
      final intent = await apiClient.parseIntent('Jog');

      expect(intent.location, isEmpty);
      expect(intent.userNotes, contains('Halo!'));
    });
  });

  group('ApiClient.handleLocalChitChat', () {
    test('matches normalized chit-chat phrases', () {
      expect(
        apiClient.handleLocalChitChat('  TERIMA KASIH '),
        startsWith('Sama-sama!'),
      );
      expect(
        apiClient.handleLocalChitChat('p'),
        contains('rencana perjalananmu'),
      );
    });

    test(
        'ParsedIntent retains chat response without inventing omitted defaults',
        () {
      final intent = ParsedIntent.fromJson({
        'location': '',
        'chat_response': 'Mau ke kota mana?',
      });

      expect(intent.chatResponse, 'Mau ke kota mana?');
      expect(intent.budget, 0);
      expect(intent.budgetLevel, 'unspecified');
      expect(intent.categories, isEmpty);
    });

    test('returns null for itinerary requests', () {
      expect(
        apiClient.handleLocalChitChat('Buat itinerary ke Bandung'),
        isNull,
      );
    });
  });

  group('ApiClient.friendlyErrorMessage', () {
    test('maps server validation, timeout, and network failures', () {
      final requestOptions = RequestOptions(path: '/api/itineraries');

      expect(
        apiClient.friendlyErrorMessage(
          DioException(
            requestOptions: requestOptions,
            response: Response(
              requestOptions: requestOptions,
              statusCode: 422,
            ),
            type: DioExceptionType.badResponse,
          ),
          fallback: 'fallback',
        ),
        contains('Detail perjalanan'),
      );
      expect(
        apiClient.friendlyErrorMessage(
          DioException(
            requestOptions: requestOptions,
            type: DioExceptionType.connectionTimeout,
          ),
          fallback: 'fallback',
        ),
        contains('Koneksi terlalu lama'),
      );
      expect(
        apiClient.friendlyErrorMessage(
          DioException(
            requestOptions: requestOptions,
            type: DioExceptionType.connectionError,
          ),
          fallback: 'fallback',
        ),
        contains('Tidak dapat terhubung'),
      );
    });
  });

  test('TripCreationNotifier responds to greetings without parsing intent',
      () async {
    final notifier = TripCreationNotifier(apiClient);

    final result = await notifier.submitPrompt('hai');

    expect(result, isTrue);
    expect(notifier.state.rawQuery, 'hai');
    expect(notifier.state.conversationHistory, hasLength(2));
    expect(notifier.state.conversationHistory.last['text'],
        contains('kota atau destinasi'));
    expect(notifier.state.parsedIntent, isNull);
    expect(notifier.state.isLoading, isFalse);
    notifier.dispose();
  });

  test('budget warning is added to assistant conversation history', () {
    final notifier = TripCreationNotifier(apiClient);

    notifier.notifyBudgetInsufficient(
      estimatedMax: 200000,
      userBudget: 1000,
      selectedCount: 3,
      location: 'Bali',
    );

    final warning = notifier.state.conversationHistory.single;
    expect(warning['role'], 'model');
    expect(warning['text'], contains('Rp 1.000'));
    expect(warning['text'], contains('3 destinasi di Bali'));
    expect(warning['text'], contains('Rp 200.000'));
    expect(warning['text'], contains('angka nol'));
    expect(warning['text'], contains('Ubah budget jadi Rp 500.000'));
    expect(warning['text'], contains('kurangi jumlah destinasi'));
    notifier.dispose();
  });

  test('provider carries completed conversation turns into the next request',
      () async {
    final fakeClient = _FakeApiClient();
    final notifier = TripCreationNotifier(fakeClient);

    await notifier.submitPrompt('halo');
    await notifier.submitPrompt('budget 100 juta');

    expect(fakeClient.receivedHistory, hasLength(2));
    expect(fakeClient.receivedHistory[0], {
      'role': 'user',
      'text': 'halo',
    });
    expect(fakeClient.receivedHistory[1]['role'], 'model');
    expect(
      fakeClient.receivedHistory[1]['text'],
      startsWith('Budget Rp 100.000.000 tercatat.'),
    );
    expect(notifier.state.parsedIntent?.budget, 100000000);
    notifier.dispose();
  });

  test('provider rejects duplicate prompts and ignores results after reset',
      () async {
    final response = Completer<ParsedIntent>();
    final fakeClient = _PendingApiClient(response.future);
    final notifier = TripCreationNotifier(fakeClient);

    final pendingRequest = notifier.submitPrompt('Mau ke Bali');
    expect(await notifier.submitPrompt('Mau ke Tokyo'), isFalse);
    expect(fakeClient.callCount, 1);

    notifier.reset();
    response.complete(
      ParsedIntent(
        location: 'Bali',
        budget: 5000000,
        budgetLevel: 'moderate',
        categories: const [],
        dateTime: '3 hari',
        peopleCount: 1,
        userNotes: 'Perjalanan ke Bali',
        chatResponse: 'Baik, rencana ke Bali.',
      ),
    );

    expect(await pendingRequest, isFalse);
    expect(notifier.state.rawQuery, isEmpty);
    expect(notifier.state.conversationHistory, isEmpty);
    expect(notifier.state.parsedIntent, isNull);
    notifier.dispose();
  });

  test('saved itinerary cache is isolated between authenticated users',
      () async {
    final userAItinerary = Itinerary(
      id: 'user-a-trip',
      userId: 'user-A',
      title: 'Private trip',
      summary: 'User A local cache',
      createdAt: '2026-10-05T09:00:00.000Z',
      location: 'Bali',
      places: const [],
    );
    final oldSharedCacheItinerary = Itinerary(
      id: 'legacy-trip',
      userId: 'user-A',
      title: 'Legacy private trip',
      summary: 'Old shared cache',
      createdAt: '2026-10-04T09:00:00.000Z',
      location: 'Bali',
      places: const [],
    );
    SharedPreferences.setMockInitialValues({
      'kelana_saved_itineraries_user-A': [
        jsonEncode(userAItinerary.toJson()),
      ],
      'kelana_saved_itineraries': [
        jsonEncode(oldSharedCacheItinerary.toJson()),
      ],
    });

    final apiClient = _SavedItineraryApiClient();
    final userBNotifier = SavedItinerariesNotifier(apiClient, userId: 'user-B');
    await userBNotifier.loadSaved();

    expect(userBNotifier.state, isEmpty);
    expect(apiClient.savedIds, isEmpty);
    userBNotifier.dispose();

    final userANotifier = SavedItinerariesNotifier(apiClient, userId: 'user-A');
    await userANotifier.loadSaved();

    expect(userANotifier.state.map((itinerary) => itinerary.id),
        contains('user-a-trip'));
    userANotifier.dispose();
  });
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient() : super(customBaseUrl: 'http://127.0.0.1:1/');

  List<Map<String, String>> receivedHistory = const [];

  @override
  Future<ParsedIntent> parseIntent(
    String query, {
    Map<String, dynamic>? preferences,
    List<Map<String, String>> history = const [],
  }) async {
    receivedHistory = history;
    return ParsedIntent(
      location: '',
      budget: 100000000,
      budgetLevel: 'luxury',
      categories: const [],
      dateTime: 'Belum ditentukan',
      peopleCount: 1,
      userNotes: 'Masih perlu memilih kota.',
      chatResponse: 'Budget Rp 100.000.000 tercatat. Mau ke kota mana?',
    );
  }
}

class _PendingApiClient extends ApiClient {
  _PendingApiClient(this.response)
      : super(customBaseUrl: 'http://127.0.0.1:1/');

  final Future<ParsedIntent> response;
  int callCount = 0;

  @override
  Future<ParsedIntent> parseIntent(
    String query, {
    Map<String, dynamic>? preferences,
    List<Map<String, String>> history = const [],
  }) {
    callCount++;
    return response;
  }
}

class _SavedItineraryApiClient extends ApiClient {
  _SavedItineraryApiClient() : super(customBaseUrl: 'http://127.0.0.1:1/');

  final List<String> savedIds = [];

  @override
  Future<List<Itinerary>> getItineraries() async => [];

  @override
  Future<Itinerary> saveItinerary(Itinerary itinerary) async {
    savedIds.add(itinerary.id);
    return itinerary;
  }
}
