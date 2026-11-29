// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kelana_app/main.dart';
import 'package:kelana_app/core/network/api_client.dart';
import 'package:kelana_app/models/itinerary.dart';
import 'package:kelana_app/models/place.dart';
import 'package:kelana_app/providers/trip_creation_provider.dart';

void main() {
  test('Itinerary persists the route source and handles legacy routes', () {
    final itinerary = Itinerary.fromJson({
      'id': 'route-status',
      'title': 'OSRM route',
      'summary': '',
      'createdAt': '2026-10-05T09:00:00.000Z',
      'location': 'Semarang',
      'places': [],
      'routeStatus': 'road',
      'polylinePoints': [
        {'lat': -6.9, 'lng': 110.4},
        {'lat': -6.91, 'lng': 110.41},
      ],
    });

    expect(itinerary.routeStatus, 'road');
    expect(itinerary.toJson()['routeStatus'], 'road');

    final legacyItinerary = Itinerary.fromJson({
      'id': 'legacy-route',
      'title': 'Legacy route',
      'summary': '',
      'createdAt': '2026-10-05T09:00:00.000Z',
      'location': 'Semarang',
      'places': [],
      'polylinePoints': [
        {'lat': -6.9, 'lng': 110.4},
        {'lat': -6.91, 'lng': 110.41},
      ],
    });

    expect(legacyItinerary.routeStatus, 'estimated');
  });

  test('opening a saved itinerary restores active trip state', () {
    final itinerary = Itinerary(
      id: 'saved-1',
      title: 'Semarang day trip',
      summary: 'A saved route',
      createdAt: '2026-10-05T09:00:00.000Z',
      location: 'Semarang',
      places: [
        Place.fromJson({'placeId': 'bad', 'name': 'C 2301'}),
        Place.fromJson({'placeId': 'good', 'name': 'Lawang Sewu'}),
      ],
    );
    final notifier = TripCreationNotifier(ApiClient());

    notifier.openItinerary(itinerary);

    expect(notifier.state.builtItinerary?.id, itinerary.id);
    expect(
      notifier.state.builtItinerary?.places.map((place) => place.placeId),
      ['good'],
    );
    expect(notifier.state.recommendedPlaces.map((place) => place.placeId),
        ['good']);
    expect(
        notifier.state.selectedPlaces.map((place) => place.placeId), ['good']);
    notifier.dispose();
  });

  testWidgets('KelanaApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: KelanaApp(),
      ),
    );
    expect(find.byType(KelanaApp), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
  });
}
