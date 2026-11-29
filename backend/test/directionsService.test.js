import assert from 'node:assert/strict';
import test from 'node:test';
import { calculateRouteAndTravelTimes } from '../src/services/directionsService.js';
import { buildManualItinerary } from '../src/services/manualItineraryService.js';

const places = [
  {
    placeId: 'route-cache-start',
    name: 'Route Cache Start',
    lat: -6.21,
    lng: 106.81,
  },
  {
    placeId: 'route-cache-end',
    name: 'Route Cache End',
    lat: -6.24,
    lng: 106.87,
  },
];

test('uses OSRM geometry and caches successful route responses', async () => {
  const requests = [];
  let currentTime = 1000;
  const httpClient = {
    async get(url, options) {
      requests.push({ url, options });
      return {
        data: {
          code: 'Ok',
          routes: [
            {
              legs: [
                { distance: 5250, duration: 900 },
              ],
              geometry: {
                coordinates: [
                  [106.81, -6.21],
                  [106.84, -6.23],
                  [106.87, -6.24],
                ],
              },
            },
          ],
        },
      };
    },
  };
  const options = {
    httpClient,
    baseUrl: 'https://osrm-cache-test.invalid/',
    mode: 'never',
    now: () => currentTime,
  };

  const firstResult = await calculateRouteAndTravelTimes(places, options);
  firstResult.polylinePoints[0].lat = 0;
  const cachedResult = await calculateRouteAndTravelTimes(places, options);

  assert.equal(firstResult.routeStatus, 'road');
  assert.equal(firstResult.travelLegs[0].distanceKm, 5.3);
  assert.equal(firstResult.travelLegs[0].durationMinutes, 15);
  assert.equal(firstResult.totalEstimatedTravelMinutes, 15);
  assert.deepEqual(cachedResult.polylinePoints[0], { lat: -6.21, lng: 106.81 });
  assert.equal(requests.length, 1);
  assert.match(requests[0].url, /106\.81,-6\.21;106\.87,-6\.24$/);
  assert.deepEqual(requests[0].options.params, {
    overview: 'full',
    geometries: 'geojson',
    steps: false,
    alternatives: false,
  });

  currentTime += 15 * 60 * 1000 + 1;
  await calculateRouteAndTravelTimes(places, options);
  assert.equal(requests.length, 2);
});

test('falls back to a clearly marked estimate when OSRM has no route', async () => {
  const result = await calculateRouteAndTravelTimes(
    [
      { ...places[0], placeId: 'fallback-start' },
      { ...places[1], placeId: 'fallback-end' },
    ],
    {
      baseUrl: 'https://osrm-no-route-test.invalid',
      mode: 'never',
      httpClient: {
        async get() {
          return { data: { code: 'NoRoute', routes: [] } };
        },
      },
    },
  );

  assert.equal(result.routeStatus, 'estimated');
  assert.equal(result.travelLegs.length, 1);
  assert.deepEqual(result.polylinePoints, [
    { lat: -6.21, lng: 106.81 },
    { lat: -6.24, lng: 106.87 },
  ]);
});

test('does not request routes for invalid coordinates', async () => {
  let requestCount = 0;
  const result = await calculateRouteAndTravelTimes(
    [
      { placeId: 'invalid-start', name: 'Invalid Start', lat: 0, lng: 0 },
      { placeId: 'invalid-end', name: 'Invalid End', lat: -6.24, lng: 106.87 },
    ],
    {
      mode: 'never',
      httpClient: {
        async get() {
          requestCount++;
          throw new Error('Should not make a request');
        },
      },
    },
  );

  assert.equal(requestCount, 0);
  assert.equal(result.routeStatus, 'unavailable');
  assert.deepEqual(result.polylinePoints, []);
});

test('preserves the route source when constructing an itinerary', async () => {
  const result = await buildManualItinerary(
    [
      { ...places[0], placeId: 'itinerary-start', category: 'attraction' },
      { ...places[1], placeId: 'itinerary-end', category: 'attraction' },
    ],
    { location: 'Jakarta', categories: [], budget: 0 },
    {
      calculateRoute: async orderedPlaces => ({
        travelLegs: [
          {
            fromPlaceId: orderedPlaces[0].placeId,
            toPlaceId: orderedPlaces[1].placeId,
            durationMinutes: 15,
          },
        ],
        totalEstimatedTravelMinutes: 15,
        polylinePoints: [
          { lat: -6.21, lng: 106.81 },
          { lat: -6.23, lng: 106.84 },
          { lat: -6.24, lng: 106.87 },
        ],
        routeStatus: 'road',
      }),
    },
  );

  assert.equal(result.routeStatus, 'road');
  assert.equal(result.polylinePoints.length, 3);
  assert.match(result.summary, /OSRM/);
});
