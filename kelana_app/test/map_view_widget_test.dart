import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kelana_app/models/itinerary.dart';
import 'package:kelana_app/models/place.dart';
import 'package:kelana_app/widgets/map_view_widget.dart';

void main() {
  testWidgets('renders a one-stop map when its route point overlaps the stop',
      (tester) async {
    const latitude = -7.8053;
    const longitude = 110.3642;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapViewWidget(
            places: [
              Place.fromJson({
                'placeId': 'jog_keraton',
                'name': 'Keraton Yogyakarta',
                'lat': latitude,
                'lng': longitude,
              }),
            ],
            polylinePoints: [
              LatLngPoint(lat: latitude, lng: longitude),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
        find.text('1 titik kunjungan · Rute belum tersedia'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });
}
