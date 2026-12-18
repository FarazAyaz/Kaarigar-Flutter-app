const test = require('node:test');
const assert = require('node:assert/strict');
const { createBookingSchema } = require('../src/validators/booking.validator');

const VALID_WORKER_ID = '11111111-1111-4111-8111-111111111111';

test('createBookingSchema accepts string aiDiagnosis (from Flutter BookingFormScreen) and nullable optional fields', () => {
  const futureDate = new Date(Date.now() + 60 * 60 * 1000).toISOString();

  const parsed = createBookingSchema.safeParse({
    workerId: VALID_WORKER_ID,
    description: 'Ceiling fan capacitor needs replacement in bedroom',
    address: 'House 14, Street 6, G-10/2, Islamabad',
    urgency: 'scheduled',
    scheduledDate: futureDate,
    priceMin: 800,
    priceMax: 1500,
    aiDiagnosis: 'Possible Ceiling Fan Capacitor Issue',
    photoUrls: ['/uploads/photos/diag-photo-1.jpg'],
    voiceNoteUrl: null,
    voiceTranscript: null,
  });

  assert.equal(parsed.success, true, JSON.stringify(parsed.error?.issues));
  assert.equal(parsed.data.aiDiagnosis, 'Possible Ceiling Fan Capacitor Issue');
});

test('createBookingSchema still accepts object aiDiagnosis and rejects genuinely past scheduled dates', () => {
  const futureDate = new Date(Date.now() + 60 * 60 * 1000).toISOString();
  const objParsed = createBookingSchema.safeParse({
    workerId: VALID_WORKER_ID,
    description: 'Switchboard tripping repeatedly in lounge',
    address: 'F-8/3, Islamabad',
    urgency: 'scheduled',
    scheduledDate: futureDate,
    aiDiagnosis: { category: 'electrician', issueTitle: 'Tripping breaker' },
  });
  assert.equal(objParsed.success, true);

  const pastDate = new Date(Date.now() - 10 * 60 * 1000).toISOString();
  const pastParsed = createBookingSchema.safeParse({
    workerId: VALID_WORKER_ID,
    description: 'Switchboard tripping repeatedly in lounge',
    address: 'F-8/3, Islamabad',
    urgency: 'scheduled',
    scheduledDate: pastDate,
  });
  assert.equal(pastParsed.success, false);
});
