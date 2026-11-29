import axios from 'axios';
import { config } from '../config/env.js';

const ROUTE_CACHE_TTL_MS = 15 * 60 * 1000;
const MAX_CACHED_ROUTES = 200;
const routeCache = new Map();

function isValidCoordinate(lat, lng) {
  return Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat >= -90 && lat <= 90 &&
    lng >= -180 && lng <= 180 &&
    !(lat === 0 && lng === 0);
}

function getCoordinates(places) {
  return places.map(place => ({
    lat: Number(place.lat),
    lng: Number(place.lng),
  }));
}

function isValidRoutePoint(point) {
  return isValidCoordinate(point.lat, point.lng);
}

function haversineDistanceKm(lat1, lon1, lat2, lon2) {
  const radiusKm = 6371;
  const deltaLat = (lat2 - lat1) * (Math.PI / 180);
  const deltaLng = (lon2 - lon1) * (Math.PI / 180);
  const a =
    Math.sin(deltaLat / 2) * Math.sin(deltaLat / 2) +
    Math.cos(lat1 * (Math.PI / 180)) *
      Math.cos(lat2 * (Math.PI / 180)) *
      Math.sin(deltaLng / 2) *
      Math.sin(deltaLng / 2);
  return radiusKm * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function copyRoute(route) {
  return {
    ...route,
    travelLegs: route.travelLegs.map(leg => ({ ...leg })),
    polylinePoints: route.polylinePoints.map(point => ({ ...point })),
  };
}

function getCachedRoute(key, now) {
  const cached = routeCache.get(key);
  if (!cached) return null;
  if (cached.expiresAt <= now) {
    routeCache.delete(key);
    return null;
  }

  routeCache.delete(key);
  routeCache.set(key, cached);
  return copyRoute(cached.route);
}

function cacheRoute(key, route, now) {
  if (routeCache.size >= MAX_CACHED_ROUTES) {
    routeCache.delete(routeCache.keys().next().value);
  }
  routeCache.set(key, {
    route: copyRoute(route),
    expiresAt: now + ROUTE_CACHE_TTL_MS,
  });
}

function getRouteCacheKey(baseUrl, places, coordinates) {
  const waypoints = coordinates.map((point, index) => [
    places[index].placeId,
    places[index].name,
    point.lat,
    point.lng,
  ]);
  return JSON.stringify([baseUrl, waypoints]);
}

function getEstimatedRoute(orderedPlaces) {
  const coordinates = getCoordinates(orderedPlaces);
  if (coordinates.some(point => !isValidRoutePoint(point))) {
    return {
      travelLegs: [],
      totalEstimatedTravelMinutes: 0,
      polylinePoints: [],
      routeStatus: 'unavailable',
    };
  }

  const travelLegs = [];
  let totalEstimatedTravelMinutes = 0;

  for (let index = 0; index < orderedPlaces.length - 1; index++) {
    const from = orderedPlaces[index];
    const to = orderedPlaces[index + 1];
    const distanceKm = haversineDistanceKm(
      coordinates[index].lat,
      coordinates[index].lng,
      coordinates[index + 1].lat,
      coordinates[index + 1].lng,
    );
    const durationMinutes = Math.max(
      8,
      Math.round((distanceKm / 20) * 60) + 4,
    );
    totalEstimatedTravelMinutes += durationMinutes;
    travelLegs.push({
      fromPlaceId: from.placeId,
      toPlaceId: to.placeId,
      fromName: from.name,
      toName: to.name,
      distanceKm: Number(distanceKm.toFixed(1)),
      durationMinutes,
      durationText: `${durationMinutes} menit`,
    });
  }

  return {
    travelLegs,
    totalEstimatedTravelMinutes,
    polylinePoints: coordinates,
    routeStatus: 'estimated',
  };
}

function getOsrmRoute(response, orderedPlaces) {
  const route = response?.data?.routes?.[0];
  if (
    response?.data?.code !== 'Ok' ||
    !route ||
    !Array.isArray(route.legs) ||
    route.legs.length !== orderedPlaces.length - 1 ||
    !Array.isArray(route.geometry?.coordinates)
  ) {
    throw new Error(`OSRM returned an invalid route (${response?.data?.code || 'unknown'})`);
  }

  const polylinePoints = route.geometry.coordinates.map(coordinate => ({
    lat: Number(coordinate?.[1]),
    lng: Number(coordinate?.[0]),
  }));
  if (
    polylinePoints.length < 2 ||
    polylinePoints.some(point => !isValidRoutePoint(point))
  ) {
    throw new Error('OSRM route geometry contains invalid coordinates');
  }

  let totalEstimatedTravelMinutes = 0;
  const travelLegs = route.legs.map((leg, index) => {
    const distanceKm = Number(leg.distance) / 1000;
    const durationSeconds = Number(leg.duration);
    if (
      !Number.isFinite(distanceKm) ||
      distanceKm < 0 ||
      !Number.isFinite(durationSeconds) ||
      durationSeconds < 0
    ) {
      throw new Error('OSRM route leg contains invalid distance or duration');
    }

    const durationMinutes = Math.round(durationSeconds / 60);
    totalEstimatedTravelMinutes += durationMinutes;
    return {
      fromPlaceId: orderedPlaces[index].placeId,
      toPlaceId: orderedPlaces[index + 1].placeId,
      fromName: orderedPlaces[index].name,
      toName: orderedPlaces[index + 1].name,
      distanceKm: Number(distanceKm.toFixed(1)),
      durationMinutes,
      durationText: `${durationMinutes} menit`,
    };
  });

  return {
    travelLegs,
    totalEstimatedTravelMinutes,
    polylinePoints,
    routeStatus: 'road',
  };
}

export async function calculateRouteAndTravelTimes(
  orderedPlaces,
  {
    httpClient = axios,
    baseUrl = config.osrmBaseUrl,
    mode = config.mockMode,
    now = Date.now,
  } = {},
) {
  if (!Array.isArray(orderedPlaces) || orderedPlaces.length <= 1) {
    return {
      travelLegs: [],
      totalEstimatedTravelMinutes: 0,
      polylinePoints: (orderedPlaces || [])
        .map(place => ({ lat: Number(place.lat), lng: Number(place.lng) }))
        .filter(isValidRoutePoint),
      routeStatus: 'unavailable',
    };
  }

  const coordinates = getCoordinates(orderedPlaces);
  if (coordinates.some(point => !isValidRoutePoint(point))) {
    return getEstimatedRoute(orderedPlaces);
  }

  if (mode === 'always') return getEstimatedRoute(orderedPlaces);

  const normalizedBaseUrl = baseUrl.replace(/\/+$/, '');
  const cacheKey = getRouteCacheKey(normalizedBaseUrl, orderedPlaces, coordinates);
  const cachedRoute = getCachedRoute(cacheKey, now());
  if (cachedRoute) return cachedRoute;

  const coordinatePath = coordinates
    .map(point => `${point.lng},${point.lat}`)
    .join(';');

  try {
    const response = await httpClient.get(
      `${normalizedBaseUrl}/route/v1/driving/${coordinatePath}`,
      {
        params: {
          overview: 'full',
          geometries: 'geojson',
          steps: false,
          alternatives: false,
        },
        timeout: 8000,
      },
    );
    const route = getOsrmRoute(response, orderedPlaces);
    cacheRoute(cacheKey, route, now());
    return copyRoute(route);
  } catch (error) {
    console.error('[DirectionsService] OSRM route failed; using estimate:', error.message);
    return getEstimatedRoute(orderedPlaces);
  }
}
