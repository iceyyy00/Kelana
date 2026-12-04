import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/itinerary.dart';
import '../core/network/api_client.dart';
import 'auth_provider.dart';
import 'trip_creation_provider.dart';

class SavedItinerariesNotifier extends StateNotifier<List<Itinerary>> {
  final ApiClient _apiClient;
  final String? _userId;
  int _loadGeneration = 0;

  SavedItinerariesNotifier(this._apiClient, {required String? userId})
      : _userId = userId,
        super([]) {
    if (_userId != null) loadSaved();
  }

  Future<void> loadSaved() async {
    final userId = _userId;
    if (userId == null) return;

    final loadGeneration = ++_loadGeneration;
    bool isCurrentLoad() => mounted && loadGeneration == _loadGeneration;

    List<Itinerary> localItineraries = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!isCurrentLoad()) return;
      final jsonList =
          prefs.getStringList('kelana_saved_itineraries_$userId') ?? [];
      localItineraries = jsonList.map((item) {
        return Itinerary.fromJson(jsonDecode(item) as Map<String, dynamic>);
      }).toList();

      state = localItineraries;
    } catch (e) {
      print('[SavedItineraries] Error loading saved: $e');
    }

    try {
      final remoteItineraries = await _apiClient.getItineraries();
      if (!isCurrentLoad()) return;
      final mergedItineraries = [...remoteItineraries];
      final remoteIds =
          remoteItineraries.map((itinerary) => itinerary.id).toSet();
      for (final itinerary in localItineraries) {
        if (!isCurrentLoad()) return;
        if (!remoteIds.contains(itinerary.id)) {
          mergedItineraries.add(await _apiClient.saveItinerary(itinerary));
        }
      }
      if (!isCurrentLoad()) return;
      mergedItineraries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = mergedItineraries;
      await _persist(userId);
    } catch (e) {
      print('[SavedItineraries] Cloud sync unavailable; using local data: $e');
    }
  }

  Future<void> saveItinerary(Itinerary itinerary) async {
    final userId = _requireUserId();
    final updatedList = [...state];
    final existingIdx = updatedList.indexWhere((i) => i.id == itinerary.id);

    final savedCopy = itinerary.copyWith(
      userId: userId,
      status: 'saved',
      shareCode: itinerary.shareCode ??
          'KLN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );

    if (existingIdx >= 0) {
      updatedList[existingIdx] = savedCopy;
    } else {
      updatedList.insert(0, savedCopy);
    }

    state = updatedList;
    await _persist(userId);
    if (!mounted) return;
    final persistedCopy = await _apiClient.saveItinerary(savedCopy);
    if (!mounted) return;
    if (persistedCopy.shareCode != savedCopy.shareCode) {
      final persistedList = [...state];
      final persistedIndex =
          persistedList.indexWhere((i) => i.id == savedCopy.id);
      if (persistedIndex >= 0) {
        persistedList[persistedIndex] = persistedCopy;
        state = persistedList;
        await _persist(userId);
      }
    }
  }

  Future<void> removeItinerary(String id) async {
    final userId = _requireUserId();
    state = state.where((i) => i.id != id).toList();
    await _persist(userId);
    if (!mounted) return;
    try {
      await _apiClient.deleteItinerary(id);
    } catch (e) {
      print('[SavedItineraries] Cloud delete failed; kept local deletion: $e');
    }
  }

  Future<void> togglePlaceVisited(String itineraryId, String placeId) async {
    final userId = _requireUserId();
    state = state.map((itin) {
      if (itin.id == itineraryId) {
        final updatedPlaces = itin.places.map((p) {
          if (p.placeId == placeId) {
            return p.copyWith(visited: !p.visited);
          }
          return p;
        }).toList();
        return itin.copyWith(places: updatedPlaces);
      }
      return itin;
    }).toList();

    await _persist(userId);
    if (!mounted) return;
    final updated = state.where((itin) => itin.id == itineraryId);
    if (updated.isNotEmpty) {
      await _apiClient.saveItinerary(updated.first);
    }
  }

  String _requireUserId() {
    final userId = _userId;
    if (userId == null || userId.isEmpty) {
      throw StateError(
          'An authenticated user is required to save itineraries.');
    }
    return userId;
  }

  Future<void> _persist(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final stringList = state.map((i) => jsonEncode(i.toJson())).toList();
      await prefs.setStringList('kelana_saved_itineraries_$userId', stringList);
    } catch (e) {
      print('[SavedItineraries] Error persisting: $e');
    }
  }
}

final savedItinerariesProvider =
    StateNotifierProvider<SavedItinerariesNotifier, List<Itinerary>>((ref) {
  final client = ref.watch(apiClientProvider);
  final auth = ref.watch(authProvider);
  final userId = auth.isAuthenticated ? auth.user?.userId : null;
  return SavedItinerariesNotifier(client, userId: userId);
});
