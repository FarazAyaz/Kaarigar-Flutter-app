const { MessageType, Role } = require('@prisma/client');
const prisma = require('../utils/prisma');
const AppError = require('../utils/AppError');

const QUICK_TRANSLATIONS = [
  [/^on my way$/i, 'میں راستے میں ہوں'],
  [/^i will reach in (\d+) minutes?\.?$/i, (_, m) => `میں ${m} منٹ میں پہنچ جاؤں گا۔`],
  [/^میں راستے میں ہوں/, 'On my way'],
  [/^جی میں آ رہا ہوں/, 'Yes, I am coming'],
  [/^10 منٹ میں پہنچ جاؤں گا/, 'I will reach in 10 minutes'],
  [/^15 منٹ میں پہنچ جاؤں گا/, 'I will reach in 15 minutes'],
  [/^20 منٹ میں پہنچ جاؤں گا/, 'I will reach in 20 minutes'],
  [/^میں پہنچ گیا ہوں/, 'I have arrived'],
  [/^آپ کا پتہ بھیج دیں/, 'Please share your address'],
  [/^کام مکمل ہو گیا/, 'Work is completed'],
  [/^please share your address\.?$/i, 'براہ کرم اپنا پتہ بھیج دیں۔'],
  [/^can you come today\??$/i, 'کیا آپ آج آ سکتے ہیں؟'],
  [/^what is the price\??$/i, 'اس کی قیمت کتنی ہوگی؟'],
];

function hasUrduScript(text) {
  return /[\u0600-\u06FF]/.test(text || '');
}

async function tryTranslateMessage(body, senderRole) {
  const clean = (body || '').trim();
  if (!clean) return { translatedBody: null, originalLang: null };

  const isUrdu = hasUrduScript(clean);
  const from = isUrdu ? 'ur' : 'en';
  const to = isUrdu ? 'en' : 'ur';

  try {
    // eslint-disable-next-line global-require
    const aiService = require('./ai/aiService');
    if (aiService && typeof aiService.translateText === 'function') {
      const res = await aiService.translateText({
        text: clean,
        from,
        to,
        userId: null,
      });
      if (res && res.translatedText && res.translatedText !== clean) {
        return {
          translatedBody: res.translatedText,
          originalLang: from,
        };
      }
    }
  } catch (_) {
    // Phase 4 AI hook optional — never fail message delivery
  }

  for (const [pattern, replacement] of QUICK_TRANSLATIONS) {
    if (pattern.test(clean)) {
      const out =
        typeof replacement === 'function' ? clean.replace(pattern, replacement) : replacement;
      return {
        translatedBody: out,
        originalLang: from,
      };
    }
  }

  return {
    translatedBody: null,
    originalLang: senderRole === Role.worker && isUrdu ? 'ur' : from,
  };
}

async function assertBookingParticipant(user, bookingId, { allowAdmin = false } = {}) {
  const booking = await prisma.booking.findUnique({
    where: { id: bookingId },
    include: {
      customer: { select: { id: true, name: true, phone: true } },
      worker: {
        include: {
          user: { select: { id: true, name: true, phone: true } },
        },
      },
      priceOffers: {
        orderBy: { createdAt: 'desc' },
        take: 5,
      },
    },
  });

  if (!booking) {
    throw new AppError('Booking not found.', 404);
  }

  const isCustomer = booking.customerId === user.id;
  const isWorker = booking.worker.userId === user.id;
  const isAdmin = allowAdmin && user.role === Role.admin;

  if (!isCustomer && !isWorker && !isAdmin) {
    throw new AppError('You do not have access to this booking conversation.', 403);
  }

  return booking;
}

async function sendMessage(user, bookingId, { body, file }) {
  await assertBookingParticipant(user, bookingId);

  const cleanBody = (body || '').trim();
  if (!cleanBody && !file) {
    throw new AppError('Please enter a message or attach a voice note.', 400);
  }

  let type = MessageType.text;
  let audioUrl = null;
  let messageBody = cleanBody;
  let translatedBody = null;
  let originalLang = null;

  if (file) {
    type = MessageType.voice;
    audioUrl = `/uploads/voice/${file.filename}`;

    try {
      // eslint-disable-next-line global-require
      const aiService = require('./ai/aiService');
      if (aiService && typeof aiService.transcribeAudio === 'function' && !messageBody) {
        const tx = await aiService.transcribeAudio({
          filePath: file.path,
          mimeType: file.mimetype,
          userId: user.id,
        });
        if (tx?.transcript) {
          messageBody = tx.transcript;
        }
      }
    } catch (_) {
      // Never block voice upload on transcription failure
    }
  }

  if (messageBody) {
    const tr = await tryTranslateMessage(messageBody, user.role);
    translatedBody = tr.translatedBody;
    originalLang = tr.originalLang;
  }

  const message = await prisma.message.create({
    data: {
      bookingId,
      senderId: user.id,
      type,
      body: messageBody || '',
      translatedBody,
      originalLang,
      audioUrl,
    },
    include: {
      sender: { select: { id: true, name: true, role: true } },
    },
  });

  return message;
}

async function listMessages(user, bookingId, { after } = {}) {
  const booking = await assertBookingParticipant(user, bookingId, { allowAdmin: true });

  const where = { bookingId };
  if (after) {
    const parsed = new Date(after);
    if (!Number.isNaN(parsed.getTime())) {
      where.createdAt = { gt: parsed };
    }
  }

  const messages = await prisma.message.findMany({
    where,
    orderBy: { createdAt: 'asc' },
    take: 200,
    include: {
      sender: { select: { id: true, name: true, role: true } },
      offer: true,
    },
  });

  return {
    messages,
    offers: booking.priceOffers || [],
    bookingStatus: booking.status,
    agreedPrice: booking.agreedPrice,
    priceMin: booking.priceMin,
    priceMax: booking.priceMax,
    serverTime: new Date().toISOString(),
  };
}

async function markMessagesRead(user, bookingId) {
  await assertBookingParticipant(user, bookingId);

  const result = await prisma.message.updateMany({
    where: {
      bookingId,
      senderId: { not: user.id },
      readAt: null,
    },
    data: { readAt: new Date() },
  });

  return { markedCount: result.count };
}

async function listUserThreads(user) {
  const where =
    user.role === Role.customer
      ? { customerId: user.id }
      : user.role === Role.worker
      ? { worker: { userId: user.id } }
      : {};

  const bookings = await prisma.booking.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    take: 30,
    include: {
      customer: { select: { id: true, name: true, phone: true } },
      worker: {
        include: {
          user: { select: { id: true, name: true, phone: true } },
        },
      },
      messages: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        include: { sender: { select: { id: true, name: true, role: true } } },
      },
      _count: {
        select: {
          messages: {
            where: {
              senderId: { not: user.id },
              readAt: null,
            },
          },
        },
      },
    },
  });

  return bookings.map((b) => ({
    bookingId: b.id,
    status: b.status,
    description: b.description,
    agreedPrice: b.agreedPrice,
    counterpartName:
      user.role === Role.customer ? b.worker.user.name : b.customer.name,
    counterpartPhone:
      user.role === Role.customer ? b.worker.user.phone : b.customer.phone,
    unreadCount: b._count.messages,
    lastMessage: b.messages[0] || null,
    updatedAt: b.messages[0]?.createdAt || b.createdAt,
  }));
}

module.exports = {
  sendMessage,
  listMessages,
  markMessagesRead,
  listUserThreads,
  assertBookingParticipant,
};
