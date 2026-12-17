const workerService = require('../worker.service');

const URDU_SCRIPT_RE = /[\u0600-\u06FF]/;

const SERVICE_META = {
  electrician: { en: 'Electrician', ur: 'الیکٹریشن' },
  plumber: { en: 'Plumber', ur: 'پلمبر' },
  ac: { en: 'AC Technician', ur: 'اے سی ٹیکنیشن' },
  carpenter: { en: 'Carpenter', ur: 'کارپینٹر' },
  mechanic: { en: 'Mechanic', ur: 'مکینک' },
  painter: { en: 'Painter', ur: 'پینٹر' },
};

function isUrduRequest(locale, text) {
  if (URDU_SCRIPT_RE.test(text || '')) return true;
  return typeof locale === 'string' && locale.toLowerCase().startsWith('ur');
}

function detectServiceCategory(text) {
  const lower = (text || '').toLowerCase();
  if (/(electrician|bijli|wiring|breaker|switch|socket|ups|الیکٹریشن|بجلی)/i.test(lower)) {
    return 'electrician';
  }
  if (/(plumber|plumbing|pipe|leak|tap|geyser|nal|پلمبر|نل|پائپ)/i.test(lower)) {
    return 'plumber';
  }
  if (/(ac\b|a\.c\.|air\s*condition|cooling|inverter\s*ac|اے سی|ایئر کنڈیشنر)/i.test(lower)) {
    return 'ac';
  }
  if (/(carpenter|wood|door|furniture|cabinet|hinge|کارپینٹر|لکڑی|دروازہ)/i.test(lower)) {
    return 'carpenter';
  }
  if (/(mechanic|car\b|bike|engine|brake|motorcycle|مکینک|گاڑی|بائیک)/i.test(lower)) {
    return 'mechanic';
  }
  if (/(painter|paint|wall|whitewash|plaster|پینٹر|پینٹ|رنگ)/i.test(lower)) {
    return 'painter';
  }
  return null;
}

function defaultSuggestions(urdu) {
  if (urdu) {
    return [
      'مجھے الیکٹریشن چاہیے۔',
      'میں کاریگر کیسے بک کروں؟',
      'کاریگر کون سی سروسز فراہم کرتا ہے؟',
      'تصدیق شدہ کاریگر کیسے تلاش کروں؟',
    ];
  }
  return [
    'I need an electrician.',
    'How can I book a worker?',
    'What services does Kaarigar offer?',
    'How can I find a verified worker?',
  ];
}

function sanitizePublicWorker(w) {
  return {
    id: w.id,
    name: w.user?.name || 'Kaarigar Pro',
    category: w.category,
    area: w.area || '',
    rate: w.rate || 0,
    avgRating: w.avgRating || 0,
    reviewCount: w.reviewCount || 0,
    isVerified: Boolean(w.isVerified),
    isAvailable: Boolean(w.isAvailable),
  };
}

/**
 * Public, text-based guest assistant ("Kaarigar Buddy").
 *
 * Security rules:
 * - Never accesses private bookings, chats, complaints, emails, or CNICs.
 * - Uses only public verified worker listings from workerService.listWorkers.
 * - Requires Sign In / Create Account for any protected customer action.
 * - Honestly marks responses as `source: 'rule_based'` (no external LLM keys required).
 */
async function handleGuestBuddyMessage({ message, locale = 'en' }) {
  const cleanText = (message || '').trim();
  const lower = cleanText.toLowerCase();
  const urdu = isUrduRequest(locale, cleanText);

  // 1. Protected actions that strictly require authentication
  const isAskingHowToBook =
    /(how\s+(can|do)\s+i\s+book|booking\s+process|book\s+kaise|کیسے\s*بک)/i.test(lower);
  const isAskingHowToContact =
    /(how\s+(can|do)\s+i\s+contact|contact\s+kaise|کیسے\s*رابطہ)/i.test(lower);

  if (
    /(my\s+booking|booking\s+status|meri\s+booking|cancel\s+my\s+booking|track\s+my\s+booking|میری\s*بکنگ|بکنگ\s*کا\s*اسٹیٹس)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'آپ کی ذاتی بکنگز اور اسٹیٹس محفوظ معلومات ہیں۔ اپنی بکنگز دیکھنے یا ٹریک کرنے کے لیے براہ کرم سائن ان کریں یا نیا اکاؤنٹ بنائیں۔'
        : 'Your booking history and status are private to your account. Please sign in or create an account to view or manage your bookings.',
      requiresAuth: true,
      authReason: 'bookings',
      suggestedCategory: null,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  if (
    !isAskingHowToContact &&
    /(my\s+(chat|messages|inbox|conversations)|open\s+chat|view\s+messages|میرے\s*پیغامات|نجی\s*چیٹ)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'کاریگروں کے ساتھ نجی گفتگو صرف سائن ان صارفین کے لیے دستیاب ہے۔ اپنے پیغامات دیکھنے کے لیے براہ کرم سائن ان کریں یا اکاؤنٹ بنائیں۔'
        : 'Private conversations with technicians are only available to signed-in users. Please sign in or create an account to access your messages.',
      requiresAuth: true,
      authReason: 'chat',
      suggestedCategory: null,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  if (
    /(my\s+(account|profile|complaints|email|phone)|account\s+details|میرا\s*اکاؤنٹ|میری\s*شکایات)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'آپ کے اکاؤنٹ کی تفصیلات اور شکایات نجی ہیں۔ ان تک رسائی کے لیے براہ کرم اپنے کاریگر اکاؤنٹ میں سائن ان کریں۔'
        : 'Your account details and complaints are private. Please sign in or create a Kaarigar account to access them.',
      requiresAuth: true,
      authReason: 'account',
      suggestedCategory: null,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  if (
    !isAskingHowToBook &&
    /(book\s+(a|an|me|this|now)|create\s+(a\s+)?booking|confirm\s+booking|بکنگ\s*کر\s*دیں|بک\s*کر\s*دو)/i.test(
      lower
    )
  ) {
    const category = detectServiceCategory(cleanText);
    return {
      replyText: urdu
        ? 'بکنگ بنانے کے لیے کسٹمر اکاؤنٹ سے سائن ان ہونا ضروری ہے تاکہ کاریگر آپ کا پتہ اور وقت تصدیق کر سکے۔ آپ نیچے سے سائن ان یا نیا اکاؤنٹ بنا سکتے ہیں، یا پہلے دستیاب کاریگر دیکھ سکتے ہیں۔'
        : 'To create a booking, please sign in or create a customer account so your request and schedule can be confirmed safely. You can also browse verified workers first and tap Book Now on any profile.',
      requiresAuth: true,
      authReason: 'booking',
      suggestedCategory: category,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  // 2. Informational Kaarigar FAQ topics
  if (isAskingHowToBook) {
    return {
      replyText: urdu
        ? 'کاریگر بک کرنا بہت آسان ہے:\n1. ہوم یا سرچ سے اپنی مطلوبہ سروس منتخب کریں۔\n2. تصدیق شدہ کاریگر کی پروفائل، ریٹنگ اور نرخ دیکھیں۔\n3. "بک کریں" پر ٹیپ کریں — اگر آپ سائن ان نہیں ہیں تو آپ سے سائن ان یا اکاؤنٹ بنانے کو کہا جائے گا، اور پھر آپ خودکار طور پر اسی کاریگر کی بکنگ اسکرین پر واپس آ جائیں گے۔'
        : 'Booking a technician on Kaarigar is simple:\n1. Pick a service category or search on Home.\n2. Open a verified worker profile to check skills, ratings, and starting PKR rate.\n3. Tap Book Now — if you are browsing as a guest, you will be prompted to Sign In or Create Account and then returned straight to that worker\'s booking form.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['مجھے الیکٹریشن چاہیے۔', 'کاریگر کی تصدیق کیسے ہوتی ہے؟', 'کاریگر کون سی سروسز فراہم کرتا ہے؟']
        : ['I need an electrician.', 'How does worker verification work?', 'What services does Kaarigar offer?'],
      source: 'rule_based',
    };
  }

  if (
    /(what\s+services|which\s+services|services\s+does\s+kaarigar|available\s+services|کون\s*سی\s*سروسز|سروسز)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'کاریگر اسلام آباد اور راولپنڈی میں 6 بنیادی ہوم سروسز فراہم کرتا ہے:\n• الیکٹریشن (Electrician)\n• پلمبر (Plumber)\n• اے سی ٹیکنیشن (AC Technician)\n• کارپینٹر (Carpenter)\n• مکینک (Mechanic)\n• پینٹر (Painter)\n\nآپ ان میں سے کسی بھی سروس کے تصدیق شدہ کاریگر بغیر لاگ ان کے دیکھ سکتے ہیں۔'
        : 'Kaarigar offers 6 core home services across Islamabad & Rawalpindi:\n• Electrician\n• Plumber\n• AC Technician\n• Carpenter\n• Mechanic\n• Painter\n\nYou can browse public profiles, ratings, and starting rates for all 6 trades right from the Home screen.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['مجھے الیکٹریشن چاہیے۔', 'میں کاریگر کیسے بک کروں؟', 'تصدیق شدہ کاریگر کیسے تلاش کروں؟']
        : ['I need an electrician.', 'How can I book a worker?', 'How can I find a verified worker?'],
      source: 'rule_based',
    };
  }

  if (
    /(how\s+does\s+worker\s+verification|verification\s+work|verified\s+mean|تصدیق\s*کیسے\s*ہوتی|ویریفکیشن)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'کاریگر پر تصدیق (Verification) کا عمل یوں ہوتا ہے:\n• کاریگر اپنی پروفائل، مہارت کی تفصیل اور شناختی کارڈ (CNIC) دستاویز جمع کراتے ہیں۔\n• کاریگر ایڈمن ٹیم ان دستاویزات اور پروفائل کا دستی جائزہ لیتی ہے۔\n• منظوری کے بعد کاریگر کی پروفائل پر "Verified" بیج ظاہر ہوتا ہے اور وہ بکنگ قبول کر سکتے ہیں۔'
        : 'Here is how worker verification works on Kaarigar:\n• Workers submit their trade profile, skill details, and CNIC document for review.\n• The Kaarigar Admin team manually reviews each submission before approval.\n• Once approved, the technician receives the Verified badge and becomes eligible for customer bookings.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['تصدیق شدہ کاریگر کیسے تلاش کروں؟', 'میں کاریگر کیسے بک کروں؟', 'کاریگر کیسے کام کرتا ہے؟']
        : ['How can I find a verified worker?', 'How can I book a worker?', 'How does Kaarigar work?'],
      source: 'rule_based',
    };
  }

  if (
    /(find\s+a\s+verified|verified\s+worker|تصدیق\s*شدہ\s*کاریگر)/i.test(lower)
  ) {
    return {
      replyText: urdu
        ? 'تصدیق شدہ کاریگر تلاش کرنے کے لیے:\n1. ہوم اسکرین پر "آپ کے قریب دستیاب" سیکشن دیکھیں، یا سرچ ٹیب کھولیں۔\n2. "صرف تصدیق شدہ" (Verified only) فلٹر آن کریں اور علاقہ یا ریٹنگ منتخب کریں۔\n3. پروفائل پر سبز/ٹیل Verified بیج اور صارفین کے حقیقی ریویوز چیک کریں۔'
        : 'To find a verified worker:\n1. Check "Available near you" on Home or open the Search tab.\n2. Turn on the "Verified only" filter and refine by area, rating, or rate.\n3. Look for the Verified badge and read real customer reviews on each worker\'s profile.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['کاریگر کی تصدیق کیسے ہوتی ہے؟', 'مجھے الیکٹریشن چاہیے۔', 'میں کاریگر کیسے بک کروں؟']
        : ['How does worker verification work?', 'I need an electrician.', 'How can I book a worker?'],
      source: 'rule_based',
    };
  }

  if (isAskingHowToContact) {
    return {
      replyText: urdu
        ? 'کاریگر سے رابطہ کرنے کے دو طریقے ہیں:\n1. آپ کسی بھی کاریگر کی پروفائل کھول کر ان کی عوامی تفصیلات دیکھ سکتے ہیں۔\n2. سائن ان کر کے بکنگ کرنے کے بعد آپ ایپ کے اندر نجی چیٹ کے ذریعے پیغامات اور قیمت پر بات چیت کر سکتے ہیں۔'
        : 'You can contact a worker in two ways:\n1. Open any worker\'s public profile to view their details.\n2. After signing in and submitting a booking, you can message your technician directly inside the in-app booking chat.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['میں کاریگر کیسے بک کروں؟', 'مجھے الیکٹریشن چاہیے۔', 'کاریگر کیسے کام کرتا ہے؟']
        : ['How can I book a worker?', 'I need an electrician.', 'How does Kaarigar work?'],
      source: 'rule_based',
    };
  }

  if (
    /(what\s+is\s+kaarigar|how\s+does\s+kaarigar\s+work|about\s+kaarigar|create\s+(an\s+)?account|register|sign\s*up|کاریگر\s*کیسے\s*کام|کاریگر\s*کیا\s*ہے|اکاؤنٹ\s*کیسے)/i.test(
      lower
    )
  ) {
    return {
      replyText: urdu
        ? 'کاریگر اسلام آباد اور راولپنڈی کا ہوم سروسز پلیٹ فارم ہے جو آپ کو تصدیق شدہ الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک اور پینٹر سے جوڑتا ہے۔\n\nآپ گیسٹ کے طور پر تمام سروسز اور کاریگر دیکھ سکتے ہیں۔ بکنگ، ٹریکنگ، چیٹ اور ریویوز کے لیے پروفائل یا ہوم سے مفت کسٹمر اکاؤنٹ بنائیں۔'
        : 'Kaarigar is a home-services marketplace for Islamabad & Rawalpindi connecting households with verified Electricians, Plumbers, AC Technicians, Carpenters, Mechanics, and Painters.\n\nAs a guest, you can browse services, filter verified pros, and read reviews. Create a free Customer account from Home or Profile whenever you are ready to book, track jobs, chat, or leave reviews.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: urdu
        ? ['کاریگر کون سی سروسز فراہم کرتا ہے؟', 'میں کاریگر کیسے بک کروں؟', 'مجھے الیکٹریشن چاہیے۔']
        : ['What services does Kaarigar offer?', 'How can I book a worker?', 'I need an electrician.'],
      source: 'rule_based',
    };
  }

  // 3. Specific service search (returns real public verified workers from DB)
  const category = detectServiceCategory(cleanText);
  if (category) {
    const label = SERVICE_META[category];
    const result = await workerService.listWorkers({
      category,
      verified: true,
      sort: 'rating',
      page: 1,
      limit: 3,
    });
    const publicWorkers = (result.workers || []).map(sanitizePublicWorker);

    if (publicWorkers.length > 0) {
      return {
        replyText: urdu
          ? `کاریگر پر ${label.ur} کی سروس دستیاب ہے۔ نیچے ${result.pagination.total} تصدیق شدہ ماہرین میں سے چند نمایاں کاریگر موجود ہیں۔ آپ کسی بھی پروفائل پر ٹیپ کر کے تفصیلات دیکھ سکتے ہیں یا تمام ${label.ur} براؤز کر سکتے ہیں۔`
          : `We have ${result.pagination.total} verified ${label.en.toLowerCase()} listing(s) on Kaarigar. Here are top-rated verified pros you can inspect right now, or tap below to browse all ${label.en}s.`,
        requiresAuth: false,
        authReason: null,
        suggestedCategory: category,
        workers: publicWorkers,
        quickReplies: urdu
          ? ['میں کاریگر کیسے بک کروں؟', 'کاریگر کی تصدیق کیسے ہوتی ہے؟', 'کاریگر کون سی سروسز فراہم کرتا ہے؟']
          : ['How can I book a worker?', 'How does worker verification work?', 'What services does Kaarigar offer?'],
        source: 'rule_based',
      };
    }

    return {
      replyText: urdu
        ? `اس وقت ${label.ur} کی کیٹیگری میں کوئی تصدیق شدہ کاریگر موجود نہیں ہے۔ آپ تمام سروسز اور کاریگر سرچ ٹیب سے دیکھ سکتے ہیں۔`
        : `There are currently no verified ${label.en.toLowerCase()} profiles listed. You can still check the Search tab or explore other service categories on Home.`,
      requiresAuth: false,
      authReason: null,
      suggestedCategory: category,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  // 4. Greeting
  if (/^(salam|assalam|hello|hi|hey|aoa|سلام|السلام)/i.test(lower)) {
    return {
      replyText: urdu
        ? 'وعلیکم السلام! میں کاریگر بڈی ہوں۔ آپ سروسز، تصدیق شدہ کاریگر تلاش کرنے یا بکنگ کے طریقے کے بارے میں پوچھ سکتے ہیں۔'
        : 'Wa-Alaikum-Assalam! I am Kaarigar Buddy. Ask me about our 6 home services, finding verified workers, or how booking works on Kaarigar.',
      requiresAuth: false,
      authReason: null,
      suggestedCategory: null,
      workers: [],
      quickReplies: defaultSuggestions(urdu),
      source: 'rule_based',
    };
  }

  // 5. Polite fallback for unsupported/off-topic questions
  return {
    replyText: urdu
      ? 'معذرت، میں صرف کاریگر ایپ کی ہوم سروسز، تصدیق شدہ کاریگروں اور بکنگ کے طریقے کے بارے میں رہنمائی کر سکتا ہوں۔ آپ نیچے دیے گئے سوالات میں سے کوئی منتخب کریں یا ہوم اسکرین سے سروسز براؤز کریں۔'
      : 'Sorry, I can only help with Kaarigar home services, finding verified workers, and how the app works. Try one of the suggested questions below or browse our 6 service categories from Home.',
    requiresAuth: false,
    authReason: null,
    suggestedCategory: null,
    workers: [],
    quickReplies: defaultSuggestions(urdu),
    source: 'rule_based',
  };
}

module.exports = {
  handleGuestBuddyMessage,
};
