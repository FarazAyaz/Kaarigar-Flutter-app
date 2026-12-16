/**
 * Simple bilingual request-locale helper for user-facing backend API messages.
 * Preserves all enum values, database fields, error codes, and English defaults.
 */

function getRequestLocale(req) {
  const explicit =
    req?.body?.locale ||
    req?.query?.locale ||
    req?.headers?.['accept-language'] ||
    'en';
  return String(explicit).toLowerCase().startsWith('ur') ? 'ur' : 'en';
}

const COMMON_ERROR_TRANSLATIONS_UR = [
  ['Invalid email or password', 'ای میل یا پاس ورڈ غلط ہے۔'],
  ['Email already registered', 'یہ ای میل پہلے سے رجسٹرڈ ہے۔'],
  ['Authentication required', 'لاگ ان ہونا ضروری ہے۔ براہ کرم ٹوکن فراہم کریں۔'],
  ['Token expired', 'سیشن ختم ہو گیا ہے۔ براہ کرم دوبارہ لاگ ان کریں۔'],
  ['Invalid authentication token', 'توثیقی ٹوکن درست نہیں ہے۔'],
  ['Forbidden', 'آپ کو اس عمل کی اجازت نہیں ہے۔'],
  ['Access denied', 'آپ کو اس عمل کی اجازت نہیں ہے۔'],
  ['Validation failed', 'درج کردہ معلومات مکمل یا درست نہیں ہیں۔'],
  ['Worker profile not found', 'کاریگر کی پروفائل نہیں ملی۔'],
  ['Booking not found', 'بکنگ نہیں ملی۔'],
  ['Verification request not found', 'تصدیقی درخواست نہیں ملی۔'],
  ['Review not found', 'ریویو نہیں ملا۔'],
  ['Complaint not found', 'شکایت نہیں ملی۔'],
  ['Only completed bookings can be reviewed', 'صرف مکمل شدہ بکنگ پر ہی ریویو دیا جا سکتا ہے۔'],
  ['Please describe your problem', 'براہ کرم اپنا مسئلہ بیان کریں، تصویر شامل کریں یا وائس نوٹ ریکارڈ کریں۔'],
  ['Please attach an audio file', 'براہ کرم آڈیو فائل منسلک کریں۔'],
  ['Worker is currently busy', 'یہ کاریگر اس وقت دوسرے کام میں مصروف ہے۔'],
  ['Too many authentication attempts', 'بہت زیادہ کوششیں ہوئیں۔ براہ کرم 15 منٹ بعد دوبارہ کوشش کریں۔'],
];

function localizeErrorMessage(message, locale) {
  if (locale !== 'ur' || typeof message !== 'string' || !message.trim()) {
    return message;
  }
  const lower = message.toLowerCase();
  for (const [needle, urText] of COMMON_ERROR_TRANSLATIONS_UR) {
    if (lower.includes(needle.toLowerCase())) {
      return urText;
    }
  }
  return message;
}

module.exports = {
  getRequestLocale,
  localizeErrorMessage,
};
