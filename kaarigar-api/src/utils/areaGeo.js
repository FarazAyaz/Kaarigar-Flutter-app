/**
 * Approximate centre coordinates for Islamabad & Rawalpindi service areas.
 * Used purely for server-side Haversine distance (km) — no maps or GPS tracking.
 */
const AREA_COORDS = {
  'G-10': { lat: 33.6796, lng: 73.0145 },
  'G-11': { lat: 33.6685, lng: 72.9998 },
  'G-9': { lat: 33.6889, lng: 73.0309 },
  'F-8': { lat: 33.7107, lng: 73.0402 },
  'F-10': { lat: 33.6938, lng: 73.0124 },
  'I-8': { lat: 33.6695, lng: 73.0749 },
  'Saddar': { lat: 33.5973, lng: 73.0515 },
  'Satellite Town': { lat: 33.6352, lng: 73.0715 },
  'Bahria Town': { lat: 33.5221, lng: 73.0951 },
  'DHA': { lat: 33.5367, lng: 73.1332 },
};

function resolveAreaCoords(areaName) {
  if (!areaName || typeof areaName !== 'string') return null;
  const cleaned = areaName.trim().toLowerCase();
  for (const [key, coords] of Object.entries(AREA_COORDS)) {
    if (cleaned === key.toLowerCase() || cleaned.includes(key.toLowerCase())) {
      return { area: key, ...coords };
    }
  }
  return null;
}

function toRad(deg) {
  return (deg * Math.PI) / 180;
}

/**
 * Returns approximate Haversine distance in km between two Islamabad/Rawalpindi areas.
 * Returns null if either area is unknown; returns 0.8 km for same-area matches.
 */
function calculateAreaDistanceKm(fromArea, toArea) {
  const a = resolveAreaCoords(fromArea);
  const b = resolveAreaCoords(toArea);
  if (!a || !b) return null;
  if (a.area === b.area) return 0.8;

  const R = 6371;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const sinLat = Math.sin(dLat / 2);
  const sinLng = Math.sin(dLng / 2);
  const h =
    sinLat * sinLat +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * sinLng * sinLng;
  const km = 2 * R * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
  return Number(km.toFixed(1));
}

function estimateEtaMinutes(distanceKm) {
  if (distanceKm == null) return 15;
  return Math.max(8, Math.min(60, Math.round(distanceKm * 4 + 8)));
}

module.exports = {
  AREA_COORDS,
  resolveAreaCoords,
  calculateAreaDistanceKm,
  estimateEtaMinutes,
};
