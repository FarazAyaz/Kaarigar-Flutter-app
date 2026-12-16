const { Role } = require('@prisma/client');
const workerService = require('../worker.service');

/**
 * Grounded database helpers for the Voice Agent.
 *
 * Why these live in a tiny shared file:
 * - Both customer flows, worker flows, and confirmed actions format workers
 *   and bookings the exact same way.
 * - All worker availability, prices, and booking statuses come directly from
 *   PostgreSQL — never invented by an LLM.
 */

function mapWorkerSummary(w) {
  return {
    id: w.id,
    name: w.user?.name || w.name || 'Verified Kaarigar',
    category: w.category,
    city: w.city || 'Islamabad',
    area: w.area,
    rate: w.rate ?? w.startingPrice ?? 0,
    avgRating: w.avgRating ?? 0,
    reviewCount: w.reviewCount ?? 0,
    isAvailable: Boolean(w.isAvailable),
    isVerified: Boolean(w.isVerified),
    jobsCompleted: w.jobsCompleted ?? 0,
    experienceYears: w.experienceYears ?? 0,
    skills: Array.isArray(w.skills) ? w.skills.slice(0, 4) : [],
    workingHours: w.workingHours || '',
  };
}

function mapBookingSummary(b, role) {
  return {
    id: b.id,
    category: b.category,
    status: b.status,
    description: b.description,
    address: b.address,
    scheduledDate: b.scheduledDate ? new Date(b.scheduledDate).toISOString() : null,
    agreedPrice: b.agreedPrice ?? b.priceMin ?? b.worker?.rate ?? 0,
    workerName: b.worker?.user?.name || 'Kaarigar',
    customerName: b.customer?.name || 'Customer',
    etaMinutes: b.etaMinutes ?? null,
    // Security rule: workers must ask the customer for the 4-digit start code
    // in person, so never leak startCode to worker accounts.
    startCode: role === Role.worker ? null : (b.startCode ?? null),
  };
}

function filterByCityIfRequested(workers, city) {
  if (!city) return workers;
  const cityLower = city.trim().toLowerCase();
  return workers.filter((w) => (w.city || '').toLowerCase() === cityLower);
}

/**
 * Finds real verified workers from PostgreSQL using progressive fallback:
 * 1) Available in exact city/area -> 2) Any verified in city/area ->
 * 3) Available anywhere in Islamabad/Rawalpindi -> 4) Any verified in category.
 */
async function fetchRealWorkers({ category, city = null, area = null, strictLocation = false } = {}) {
  if (!category && !area && !city) {
    const top = await workerService.listWorkers({
      verified: true,
      sort: 'rating',
      limit: 5,
    });
    return top.workers.map(mapWorkerSummary);
  }

  if (area || city) {
    const exact = await workerService.listWorkers({
      ...(category ? { category } : {}),
      ...(area ? { area } : {}),
      verified: true,
      availableNow: true,
      sort: 'rating',
      limit: 8,
    });
    const exactFiltered = filterByCityIfRequested(exact.workers, city);
    if (exactFiltered.length > 0) {
      return exactFiltered.slice(0, 5).map(mapWorkerSummary);
    }

    const inArea = await workerService.listWorkers({
      ...(category ? { category } : {}),
      ...(area ? { area } : {}),
      verified: true,
      sort: 'rating',
      limit: 8,
    });
    const areaFiltered = filterByCityIfRequested(inArea.workers, city);
    if (areaFiltered.length > 0 || strictLocation) {
      return areaFiltered.slice(0, 5).map(mapWorkerSummary);
    }
  }

  const availAny = await workerService.listWorkers({
    ...(category ? { category } : {}),
    verified: true,
    availableNow: true,
    sort: 'rating',
    limit: 5,
  });
  if (availAny.workers.length > 0) {
    return availAny.workers.map(mapWorkerSummary);
  }

  const verifiedAny = await workerService.listWorkers({
    ...(category ? { category } : {}),
    verified: true,
    sort: 'rating',
    limit: 5,
  });
  return verifiedAny.workers.map(mapWorkerSummary);
}

module.exports = {
  mapWorkerSummary,
  mapBookingSummary,
  fetchRealWorkers,
};
