const { estimateFairPrice } = require('./fairPrice');

/**
 * Safe, Bilingual (English + Urdu) Home-Service AI Diagnosis Engine.
 *
 * Responsibilities:
 * 1. Detect immediate safety hazards (gas leaks, electrical fires/shocks,
 *    exposed live wires, structural collapse) BEFORE and AFTER any LLM call.
 * 2. Provide structured, cautious rule-based diagnosis across all 6 Kaarigar
 *    trades in Urdu script, Roman Urdu, English, and mixed language when no
 *    live AI API key is configured.
 * 3. Ask targeted follow-up questions when customer input is too vague.
 * 4. Clearly separate safe basic checks from tasks requiring a qualified
 *    professional, and never invent worker availability, prices, or bookings.
 */

const VALID_CATEGORIES = [
  'electrician',
  'plumber',
  'ac',
  'carpenter',
  'mechanic',
  'painter',
];

const DISCLAIMER_EN =
  'Preliminary AI guidance only — this is not a guaranteed diagnosis. An in-person inspection by a qualified Kaarigar professional is recommended.';
const DISCLAIMER_UR =
  'یہ صرف ابتدائی رہنمائی ہے، حتمی یا یقینی تشخیص نہیں۔ درست معائنے کے لیے مستند کاریگر سے موقع پر چیک کروائیں۔';

const FALLBACK_NOTICE_EN =
  'Generated using Kaarigar rule-based troubleshooting fallback (no live AI API key configured on the server).';
const FALLBACK_NOTICE_UR =
  'یہ رہنمائی آف لائن / رول بیسڈ سسٹم سے تیار کی گئی ہے (سرور پر لائیو AI کلید سیٹ نہیں ہے)۔';

const HAZARD_RULES = [
  {
    id: 'gas_leak',
    category: 'plumber',
    pattern:
      /(gas\s*leak|leaking\s*gas|smell(?:ing)?\s*(?:of\s*)?gas|sui\s*gas\s*leak|cylinder\s*leak|gas\s*ki\s*boo|gas\s*ki\s*bu|gas\s*aa\s*rahi|گیس\s*لیک|گیس\s*کی\s*بو|سلنڈر\s*لیک)/i,
    titleEn: 'EMERGENCY: Possible Gas Leak Detected',
    titleUr: 'ہنگامی انتباہ: گیس لیکج کا خطرہ',
    warningEn:
      'A gas leak can cause fire or explosion. Move everyone away from the area immediately and do NOT test with flames or flip electrical switches.',
    warningUr:
      'گیس لیکج سے آگ یا دھماکے کا شدید خطرہ ہو سکتا ہے۔ فوراً کمرے اور گھر سے باہر نکل جائیں اور کوئی بٹن، ماچس یا لائٹر نہ جلائیں۔',
    immediateStepsEn: [
      'Move everyone out to fresh air immediately.',
      'Do NOT turn electrical switches on/off, light matches, or use phones inside the gas-filled room.',
      'Only if safely reachable on your way out, shut off the main gas valve or cylinder regulator.',
      'From a safe outdoor location, call Rescue 1122 or SNGPL Gas Emergency 1199 before booking any repair.',
    ],
    immediateStepsUr: [
      'فوراً سب کو کھلی ہوا میں باہر نکالیں۔',
      'بجلی کے سوئچ آن یا آف نہ کریں اور ماچس یا لائٹر ہرگز نہ جلائیں۔',
      'صرف اگر محفوظ طریقے سے ممکن ہو تو باہر نکلتے ہوئے مین گیس والو یا سلنڈر بند کر دیں۔',
      'باہر محفوظ جگہ سے ریسکیو 1122 یا سوئی گیس ایمرجنسی 1199 پر کال کریں۔',
    ],
    emergencyNumbers: ['1122 (Rescue)', '1199 (SNGPL Gas Emergency)', '16 (Fire Brigade)'],
  },
  {
    id: 'electrical_fire_shock',
    category: 'electrician',
    pattern:
      /(electrical\s*fire|wire\s*(?:on\s*)?fire|fire\s*in\s*(?:wire|panel|board|switch|ac)|smoke\s*(?:from|coming)|burning\s*(?:wire|plastic|smell|switch|panel)|electric\s*shock|got\s*shock|current\s*lag|live\s*wire|exposed\s*(?:live\s*)?wire|short\s*circuit\s*(?:fire|smoke|spark)|spark(?:s|ing)?\s*(?:from|in)\s*(?:panel|board|breaker|main|socket|wire)|chingari|aag\s*lag|dhuan|jalne\s*ki\s*boo|آگ\s*لگ|دھواں|کرنٹ\s*لگ|بجلی\s*کا\s*جھٹکا|تار\s*جل|چنگاری)/i,
    titleEn: 'EMERGENCY: Electrical Fire, Spark, or Shock Hazard',
    titleUr: 'ہنگامی انتباہ: بجلی کے شارٹ سرکٹ، آگ یا کرنٹ کا خطرہ',
    warningEn:
      'Sparks, smoke, burning smells, exposed live wires, or electric shocks are dangerous. Keep away from the appliance/panel and do NOT open electrical boxes or handle wiring yourself.',
    warningUr:
      'چنگاریاں، دھواں، جلنے کی بو، ننگی تار یا کرنٹ لگنا شدید خطرناک ہے۔ بورڈ یا آلے سے دور رہیں اور خود تاروں یا پینل کو ہاتھ نہ لگائیں۔',
    immediateStepsEn: [
      'Stay away from the sparking outlet, panel, or appliance and keep children/pets clear.',
      'NEVER use water on an electrical fire and NEVER open the breaker panel or touch bare wires.',
      'If there is smoke or flames, evacuate immediately and call Rescue 1122 or Fire Brigade 16.',
      'Once safe, arrange an in-person inspection by a qualified electrician before using that circuit again.',
    ],
    immediateStepsUr: [
      'چنگاری، بورڈ یا خراب آلے سے فوراً دور رہیں اور بچوں کو دور رکھیں۔',
      'بجلی کی آگ پر ہرگز پانی نہ ڈالیں اور مین پینل یا ننگی تار کو ہاتھ نہ لگائیں۔',
      'اگر دھواں یا آگ ہو تو فوراً باہر نکلیں اور ریسکیو 1122 یا فائر بریگیڈ 16 پر کال کریں۔',
      'محفوظ ہونے پر مستند الیکٹریشن سے معائنہ کروائے بغیر دوبارہ بجلی استعمال نہ کریں۔',
    ],
    emergencyNumbers: ['1122 (Rescue)', '16 (Fire Brigade)'],
  },
  {
    id: 'structural_hazard',
    category: 'carpenter',
    pattern:
      /(ceiling\s*(?:collaps|fall|crack\s*wide)|roof\s*collaps|wall\s*(?:collaps|fall|cracking\s*badly)|chat\s*gir|deewar\s*gir|چھت\s*گر|دیوار\s*گر)/i,
    titleEn: 'EMERGENCY: Possible Structural Safety Hazard',
    titleUr: 'ہنگامی انتباہ: عمارت یا چھت گرنے کا خطرہ',
    warningEn:
      'Falling plaster chunks, sagging ceilings, or widening structural cracks may indicate serious structural risk. Vacate the room immediately.',
    warningUr:
      'چھت جھکنا یا دیوار میں بڑی دراڑیں خطرناک ہو سکتی ہیں۔ فوراً اس کمرے سے باہر نکل جائیں۔',
    immediateStepsEn: [
      'Leave the affected room immediately and keep everyone out.',
      'Do not attempt to prop up or hammer a sagging ceiling or cracked structural wall yourself.',
      'Call Rescue 1122 if collapse seems imminent, and have a qualified engineer/contractor inspect in person.',
    ],
    immediateStepsUr: [
      'متاثرہ کمرے سے فوراً باہر نکلیں اور کسی کو اندر نہ جانے دیں۔',
      'جھکی ہوئی چھت یا پھٹی دیوار کو خود سہارا دینے یا توڑنے کی کوشش نہ کریں۔',
      'فوری خطرے کی صورت میں ریسکیو 1122 پر کال کریں اور ماہر سے معائنہ کروائیں۔',
    ],
    emergencyNumbers: ['1122 (Rescue)'],
  },
];

// Any DIY check mentioning these unsafe actions is automatically filtered out
const UNSAFE_DIY_PATTERNS = [
  /open\s*(?:the\s*)?(?:electrical|breaker|distribution|db)\s*(?:panel|box)/i,
  /touch\s*(?:live|bare|exposed)\s*wire/i,
  /dismantle\s*(?:the\s*)?(?:compressor|geyser|gas|panel|breaker)/i,
  /refill\s*(?:refrigerant|gas)\s*yourself/i,
];

const DIAGNOSTIC_PROFILES = [
  {
    id: 'ac_cooling',
    category: 'ac',
    pattern:
      /(\bac\b|air\s*condition\w*|split\s*ac|inverter\s*ac|cooling|thanda|garam\s*hawa|compressor|اے\s*سی|ایئر\s*کنڈیشنر|ٹھنڈا|کولنگ)/i,
    specificPattern:
      /(not\s*cooling|cooling\s*nahi|thanda\s*nahi|garam\s*hawa|leak|drip|pani\s*tapak|not\s*turning\s*on|on\s*nahi|noise|awaz|ice|baraf|error\s*code|ٹھنڈا\s*نہیں|پانی\s*ٹپک|آن\s*نہیں)/i,
    titleEn: 'Possible AC Cooling or Airflow Issue',
    titleUr: 'اے سی کی کولنگ یا ہوا کا ممکنہ مسئلہ',
    summaryEn:
      'Your AC may have a dirty indoor filter, blocked drain line, low refrigerant gas, or an outdoor unit/capacitor issue. An in-person technician check is recommended to confirm the exact cause.',
    summaryUr:
      'ممکن ہے آپ کے اے سی کے فلٹر گندے ہوں، ڈرین پائپ بند ہو، گیس کم ہو یا آؤٹ ڈور یونٹ میں خرابی ہو۔ اصل وجہ جاننے کے لیے اے سی ٹیکنیشن سے موقع پر معائنہ کروانا بہتر ہے۔',
    causesEn: [
      'Dust-clogged indoor air filters restricting cool airflow',
      'Remote set to Fan/Dry mode or temperature set too high',
      'Low refrigerant gas or small coil leak (requires technician gauges)',
      'Blocked indoor drain pipe (if water is dripping) or outdoor capacitor/compressor fault',
    ],
    causesUr: [
      'انڈور یونٹ کے فلٹر پر مٹی جمنے سے ہوا رک جانا',
      'ریموٹ کا Fan یا Dry موڈ پر ہونا یا درجہ حرارت زیادہ سیٹ ہونا',
      'اے سی کی گیس کم ہونا یا کوائل میں لیکج (ٹیکنیشن چیک ضروری ہے)',
      'پانی کے پائپ کا بند ہونا یا آؤٹ ڈور یونٹ / کیپیسٹر کی خرابی',
    ],
    safeChecksEn: [
      'Verify the remote is set to Cool mode (snowflake icon) at 24–26°C.',
      'Turn the AC OFF from the switch, gently remove only the washable mesh dust filter, rinse with plain water, let it dry completely, and reinsert.',
      'Check that nothing is blocking airflow around the outdoor unit (do not open its casing).',
    ],
    safeChecksUr: [
      'چیک کریں کہ ریموٹ Cool موڈ پر ہو اور درجہ حرارت 24 سے 26 ڈگری پر سیٹ ہو۔',
      'اے سی کو سوئچ سے بند کر کے صرف اوپر والی جالی (فلٹر) نکال کر سادہ پانی سے دھوئیں اور مکمل خشک ہونے پر واپس لگائیں۔',
      'دیکھ لیں کہ باہر والے یونٹ کے سامنے کوئی رکاوٹ نہ ہو (باکس مت کھولیں)۔',
    ],
    proTasksEn: [
      'Checking refrigerant pressure, repairing leaks, or refilling gas',
      'Opening indoor/outdoor electrical boards, PCB repair, or capacitor/compressor replacement',
      'High-pressure coil servicing or unblocking internal drain lines',
    ],
    proTasksUr: [
      'گیس پریشر چیک کرنا، لیکج بند کرنا یا گیس ریفل کرنا',
      'پی سی بی کارڈ، کیپیسٹر، کمپریسر یا اندرونی وائرنگ کی مرمت',
      'سروس واش یا بند اندرونی ڈرین پائپ کھولنا',
    ],
    followUp: {
      questionEn: 'Is your AC blowing warm air, leaking water indoors, or not turning on at all?',
      questionUr: 'کیا اے سی گرم ہوا دے رہا ہے، اندر پانی ٹپک رہا ہے، یا بالکل آن نہیں ہو رہا؟',
      quickAnswersEn: ['Not cooling / warm air', 'Water dripping inside', 'Not turning on'],
      quickAnswersUr: ['ٹھنڈا نہیں کر رہا', 'اندر پانی ٹپک رہا ہے', 'بالکل آن نہیں ہو رہا'],
    },
    urgency: 'now',
  },
  {
    id: 'plumber_leak',
    category: 'plumber',
    pattern:
      /(plumb\w*|pipe|leak\w*|\btap\b|nalka|faucet|sink|washroom|toilet|geyser|water\s*motor|tank|drain|paani|pani|پلمبر|پائپ|نل|پانی|لیک|گیزر|ٹینکی|موٹر)/i,
    specificPattern:
      /(leak|drip|tapak|burst|geyser|motor|pressure|kam\s*aa\s*raha|drain|blocked|band\s*hai|sink|toilet|tap|nalka|لیک|ٹپک|گیزر|موٹر|بند)/i,
    titleEn: 'Possible Plumbing Leak, Valve, or Water Supply Fault',
    titleUr: 'پانی کے پائپ، نلکے یا پلمبنگ کا ممکنہ مسئلہ',
    summaryEn:
      'Water leaks or pressure drops commonly stem from worn tap washers, loose pipe joints, blocked lines, or a geyser/motor valve issue. Turning off the local shut-off valve helps prevent water damage until a plumber inspects it.',
    summaryUr:
      'پانی لیک ہونے یا پریشر کم ہونے کی ممکنہ وجہ خراب واشر، ڈھیلا جوڑ، بند پائپ یا گیزر/موٹر والو ہو سکتا ہے۔ پلمبر کے آنے تک قریبی والو بند کر کے نقصان سے بچا جا سکتا ہے۔',
    causesEn: [
      'Worn rubber washer or cartridge inside a leaking tap or mixer',
      'Loose under-sink union joint or hairline crack in a PVC/PPR pipe',
      'Clogged trap/drain line or sediment buildup in aerators',
      'Water motor air-lock, worn seal, or geyser valve/thermostat issue',
    ],
    causesUr: [
      'نلکے یا مکسر کے اندر ربڑ واشر کا گھس جانا',
      'سنک کے نیچے جوڑ ڈھیلا ہونا یا پائپ میں باریک دراڑ',
      'نالی یا ٹریپ میں کچرا پھنس جانا',
      'پانی کی موٹر یا گیزر والو / تھرموسٹیٹ میں خرابی',
    ],
    safeChecksEn: [
      'Close the nearest under-sink or main water shut-off valve to stop active dripping.',
      'Place a bucket or towel underneath to protect cabinets and keep water away from electrical outlets.',
      'Check if water pressure is low at only one tap (dirty strainer) or across the whole house.',
    ],
    safeChecksUr: [
      'پانی روکنے کے لیے سنک کے نیچے یا مین پانی کا والو بند کر دیں۔',
      'نیچے بالٹی یا کپڑا رکھ دیں اور پانی کو بجلی کے سوئچوں سے دور رکھیں۔',
      'دیکھ لیں کہ پانی صرف ایک نلکے میں کم ہے یا پورے گھر میں۔',
    ],
    proTasksEn: [
      'Replacing concealed/cracked pipes, soldering, or PPR heat-welding joints',
      'Repairing gas/electric geyser burners, thermostats, or water motor wiring',
      'Clearing deep drain blockages with professional augers',
    ],
    proTasksUr: [
      'دیوار کے اندر پائپ بدلنا یا پی پی آر جوڑ لگانا',
      'گیزر برنر، تھرموسٹیٹ یا واٹر موٹر کی مرمت',
      'گہری بند نالی یا مین لائن کھولنا',
    ],
    followUp: {
      questionEn: 'Where is the water issue — a leaking tap/pipe, blocked drain, geyser, or water motor?',
      questionUr: 'مسئلہ کہاں ہے؟ نلکا/پائپ لیک ہے، نالی بند ہے، گیزر یا پانی کی موٹر میں خرابی ہے؟',
      quickAnswersEn: ['Leaking tap or pipe', 'Blocked sink/drain', 'Geyser or water motor'],
      quickAnswersUr: ['نلکا یا پائپ لیک ہے', 'نالی یا سنک بند ہے', 'گیزر یا موٹر کا مسئلہ'],
    },
    urgency: 'now',
  },
  {
    id: 'electrician_fault',
    category: 'electrician',
    pattern:
      /(electri\w*|bijli|breaker|trip\w*|switch|socket|\bfan\b|pankha|\bups\b|inverter|light|bulb|wiring|voltage|الیکٹریشن|بجلی|بریکر|پنکھا|یو\s*پی\s*ایس|سوئچ|لائٹ)/i,
    specificPattern:
      /(trip|breaker|fan|pankha|slow|noise|ups|battery|socket|switch|flicker|dim|no\s*power|band\s*hai|بریکر|پنکھا|یو\s*پی\s*ایس|ٹپ)/i,
    titleEn: 'Possible Electrical Circuit, Fan, or UPS Issue',
    titleUr: 'بجلی کے سرکٹ، پنکھے یا یو پی ایس کا ممکنہ مسئلہ',
    summaryEn:
      'Frequent breaker tripping, dead sockets, slow ceiling fans, or UPS issues usually point to an overloaded circuit, faulty appliance/capacitor, or loose internal wiring. A qualified electrician should inspect any wiring or panel fault.',
    summaryUr:
      'بار بار بریکر گرنا، پنکھا آہستہ چلنا یا یو پی ایس کا مسئلہ عموماً زیادہ لوڈ، خراب آلے/کیپیسٹر یا اندرونی وائرنگ کی خرابی سے ہوتا ہے۔ وائرنگ یا پینل کے کام کے لیے مستند الیکٹریشن ضروری ہے۔',
    causesEn: [
      'Too many heavy appliances (iron, AC, heater) running on the same circuit',
      'Faulty appliance causing the circuit breaker to trip for safety',
      'Weak ceiling fan capacitor (slow speed or humming sound)',
      'Loose socket connection, worn breaker, or UPS battery/charging fault',
    ],
    causesUr: [
      'ایک ہی سرکٹ پر زیادہ بھاری آلات (استری، اے سی، ہیٹر) کا لوڈ',
      'کسی خراب آلے کی وجہ سے حفاظتی بریکر کا گر جانا',
      'چھت کے پنکھے کا کیپیسٹر کمزور ہو جانا',
      'ڈھیلا سوئچ کنکشن یا یو پی ایس بیٹری / چارجنگ کا مسئلہ',
    ],
    safeChecksEn: [
      'Unplug heavy appliances (iron, electric kettle, heater) from the affected room to reduce load.',
      'Check if neighbours also lost power (grid outage) vs. only one room in your home.',
      'Do NOT open switchboards, distribution panels, or touch exposed wiring.',
    ],
    safeChecksUr: [
      'متاثرہ کمرے سے بھاری آلات (استری، ہیٹر وغیرہ) کے پلگ نکال دیں۔',
      'چیک کر لیں کہ لائٹ صرف ایک کمرے کی گئی ہے یا پورے محلے کی۔',
      'سوئچ بورڈ یا مین بریکر باکس ہرگز نہ کھولیں اور ننگی تار کو ہاتھ نہ لگائیں۔',
    ],
    proTasksEn: [
      'Opening the distribution box, testing breakers, or tracing short circuits',
      'Replacing wall sockets, switches, ceiling fan capacitors, or internal wiring',
      'Servicing UPS/inverter connections and battery terminals',
    ],
    proTasksUr: [
      'ڈسٹری بیوشن باکس کھولنا، بریکر بدلنا یا شارٹ سرکٹ چیک کرنا',
      'سوئچ بورڈ، پنکھے کا کیپیسٹر یا اندرونی وائرنگ کی مرمت',
      'یو پی ایس اور بیٹری کنکشن کی جانچ اور مرمت',
    ],
    followUp: {
      questionEn: 'What is happening — is the breaker tripping repeatedly, a fan/light not working, or a UPS issue?',
      questionUr: 'کیا ہو رہا ہے؟ کیا بریکر بار بار گر رہا ہے، پنکھا/لائٹ بند ہے، یا یو پی ایس کا مسئلہ ہے؟',
      quickAnswersEn: ['Breaker keeps tripping', 'Ceiling fan slow or noisy', 'UPS / socket not working'],
      quickAnswersUr: ['بریکر بار بار گر رہا ہے', 'پنکھا آہستہ یا آواز دے رہا ہے', 'یو پی ایس یا سوئچ خراب ہے'],
    },
    urgency: 'now',
  },
  {
    id: 'carpenter_wood',
    category: 'carpenter',
    pattern:
      /(carpent\w*|wood\w*|door|darwaza|hinge|lock|cabinet|cupboard|wardrobe|almari|furniture|chair|table|\bbed\b|drawer|lakri|کارپینٹر|بڑھئی|لکڑی|دروازہ|الماری|فرنیچر|تالا)/i,
    specificPattern:
      /(jam|stuck|band\s*nahi|loose|hinge|lock|broken|toot|drawer|shelf|door|cabinet|تالا|قبضہ|ٹوٹ|جام)/i,
    titleEn: 'Possible Door, Lock, or Woodwork Hardware Issue',
    titleUr: 'دروازے، تالے یا فرنیچر کا ممکنہ مسئلہ',
    summaryEn:
      'Sticking doors, misaligned cabinet hinges, or jammed locks are often caused by humidity swelling, loose screws, or worn latches. A carpenter can align and reinforce hardware cleanly without damaging the wood.',
    summaryUr:
      'دروازہ اٹکنا، الماری کا پلہ ڈھیلا ہونا یا تالا جام ہونا عموماً نمی، ڈھیلے پیچ یا خراب قبضوں کی وجہ سے ہوتا ہے۔ کارپینٹر لکڑی کو نقصان پہنچائے بغیر درست مرمت کر سکتا ہے۔',
    causesEn: [
      'Wood swelling from seasonal moisture causing doors or drawers to rub',
      'Loose hinge screws or stripped screw holes in door frames/cabinets',
      'Worn internal lock cylinder or misaligned strike plate',
      'Damaged drawer channels or cracked furniture joints',
    ],
    causesUr: [
      'موسم کی نمی سے لکڑی پھول جانا جس سے دروازہ اٹکتا ہے',
      'قبضوں کے پیچ ڈھیلے ہونا یا لکڑی میں جگہ کھل جانا',
      'تالے کا اندرونی پرزہ گھس جانا یا کنڈی کا سیدھ میں نہ ہونا',
      'دراز کے چینل یا فرنیچر کے جوڑ کا ٹوٹ جانا',
    ],
    safeChecksEn: [
      'Check for any small object, rug edge, or loose hinge pin blocking the door or drawer.',
      'Avoid forcing a jammed lock key, which can snap the key inside the cylinder.',
      'Remove heavy items from a sagging shelf or loose wall cabinet to prevent it from falling.',
    ],
    safeChecksUr: [
      'چیک کر لیں کہ دروازے یا دراز کے نیچے کوئی چیز یا قالین تو نہیں اٹکا ہوا۔',
      'جام تالے میں چابی زبردستی نہ گھمائیں ورنہ چابی ٹوٹ سکتی ہے۔',
      'ڈھیلی الماری یا شیلف سے بھاری سامان ہٹا لیں تاکہ وہ گر نہ جائے۔',
    ],
    proTasksEn: [
      'Planing swollen wooden doors and re-aligning frames',
      'Replacing mortise locks, heavy hinges, or drawer runner channels',
      'Structural furniture joint repair, lamination, or custom woodwork',
    ],
    proTasksUr: [
      'پھولے ہوئے دروازے کی رندائی اور فریم سیٹ کرنا',
      'تالا، قبضے یا دراز کے چینل تبدیل کرنا',
      'فرنیچر کے ٹوٹے جوڑ یا نئی لکڑی کا کام',
    ],
    followUp: {
      questionEn: 'Is the issue with a door/lock, kitchen cabinet/wardrobe, or broken furniture?',
      questionUr: 'مسئلہ کس چیز میں ہے؟ دروازہ/تالا، الماری/کچن کیبنٹ، یا کوئی فرنیچر ٹوٹا ہے؟',
      quickAnswersEn: ['Door or lock jammed', 'Cabinet / wardrobe hinge', 'Broken bed, chair, or table'],
      quickAnswersUr: ['دروازہ یا تالا جام ہے', 'الماری یا کیبنٹ کا قبضہ', 'بیڈ، کرسی یا میز ٹوٹی ہے'],
    },
    urgency: 'today',
  },
  {
    id: 'mechanic_vehicle',
    category: 'mechanic',
    pattern:
      /(mechan\w*|\bcar\b|bike|motorcycle|gaari|gadi|engine|brake|clutch|tyre|tire|puncture|battery|radiator|starter|\boil\b|مکینک|گاڑی|بائیک|انجن|بریک|بیٹری|پنکچر)/i,
    specificPattern:
      /(start\s*nahi|won.?t\s*start|dead\s*battery|brake|overheat|garam|puncture|flat|noise|smoke|clutch|oil|اسٹارٹ\s*نہیں|بریک|پنکچر|بیٹری)/i,
    titleEn: 'Possible Car or Motorcycle Mechanical / Battery Issue',
    titleUr: 'گاڑی یا بائیک کا ممکنہ مکینیکل یا بیٹری مسئلہ',
    summaryEn:
      'Starting trouble, brake noises, or engine stalling commonly point to a weak battery, fuel/ignition fault, or worn brake pads. Do not drive if brakes feel weak or the engine is overheating.',
    summaryUr:
      'گاڑی یا بائیک اسٹارٹ نہ ہونا، بریک سے آواز آنا یا انجن گرم ہونا عموماً کمزور بیٹری، پلگ/فیول یا بریک پیڈ کی خرابی سے ہوتا ہے۔ بریک کمزور ہوں یا انجن گرم ہو تو گاڑی نہ چلائیں۔',
    causesEn: [
      'Weak or discharged 12V battery or corroded battery terminals',
      'Fuel supply, spark plug, or starter motor fault',
      'Worn brake pads/shoes or low brake fluid (safety-critical)',
      'Low coolant/radiator leak causing engine overheating, or tyre puncture',
    ],
    causesUr: [
      'بیٹری کمزور یا ڈاؤن ہو جانا یا ٹرمینل پر زنگ لگنا',
      'اسپارک پلگ، فیول سپلائی یا اسٹارٹر موٹر کی خرابی',
      'بریک پیڈ گھس جانا یا بریک آئل کم ہونا (حفاظتی خطرہ)',
      'ریڈی ایٹر میں پانی کم ہونا یا ٹائر پنکچر ہو جانا',
    ],
    safeChecksEn: [
      'Ensure the vehicle is parked safely on flat ground with handbrake engaged and hazard lights on.',
      'Check dashboard warning lights (battery, temperature, brake) and fuel level.',
      'NEVER open a hot radiator cap — wait until the engine is completely cool.',
    ],
    safeChecksUr: [
      'گاڑی کو ہموار اور محفوظ جگہ پر کھڑا کر کے ہینڈ بریک اور ہیزرڈ لائٹس آن کر لیں۔',
      'ڈیش بورڈ کی وارننگ لائٹس (بیٹری، ٹمپریچر، بریک) اور پیٹرول چیک کر لیں۔',
      'گرم انجن پر ریڈی ایٹر کا ڈھکن ہرگز نہ کھولیں، بھاپ سے جلنے کا خطرہ ہوتا ہے۔',
    ],
    proTasksEn: [
      'Safe jump-start, alternator/battery load testing, and electrical diagnostics',
      'Brake pad/rotor inspection, hydraulic bleeding, and suspension work',
      'Engine tune-up, cooling system pressure test, and roadside mechanical repair',
    ],
    proTasksUr: [
      'بیٹری / آلٹرنیٹر چیک اور محفوظ جمپ اسٹارٹ',
      'بریک سروس، کلچ اور سسپنشن کی مرمت',
      'انجن ٹیوننگ، کولنگ سسٹم اور مکینیکل مرمت',
    ],
    followUp: {
      questionEn: 'Is this for a car or motorcycle, and what is the main symptom (won’t start, brakes, overheating, or puncture)?',
      questionUr: 'یہ گاڑی ہے یا بائیک؟ اور مسئلہ کیا ہے (اسٹارٹ نہیں ہو رہی، بریک، گرم ہونا یا پنکچر)؟',
      quickAnswersEn: ['Won’t start / battery', 'Brake noise or weak brakes', 'Overheating or flat tyre'],
      quickAnswersUr: ['اسٹارٹ نہیں ہو رہی / بیٹری', 'بریک کا مسئلہ', 'انجن گرم یا پنکچر'],
    },
    urgency: 'now',
  },
  {
    id: 'painter_wall',
    category: 'painter',
    pattern:
      /(paint\w*|wall|ceiling|deewar|diwar|plaster|seepage|damp\w*|peel\w*|distemper|emulsion|polish|whitewash|rang|پینٹر|رنگ|پینٹ|دیوار|پلاسٹر|نمی|سیپیج)/i,
    specificPattern:
      /(seepage|damp|peel|crack|plaster|papri|nami|repaint|polish|room|exterior|نمی|سیپیج|پپڑی|دراڑ|پلاسٹر)/i,
    titleEn: 'Possible Wall Paint, Plaster, or Dampness Issue',
    titleUr: 'دیوار کے پینٹ، پلاسٹر یا نمی (سیپیج) کا ممکنہ مسئلہ',
    summaryEn:
      'Peeling paint, bubbling plaster, or damp wall patches are often caused by trapped moisture/seepage or old paint adhesion failure. Fixing any underlying water leak first ensures new paint lasts.',
    summaryUr:
      'پینٹ اکھڑنا، پپڑی بننا یا دیوار پر نمی کے دھبے عموماً اندرونی سیپیج یا پرانے پلاسٹر کی کمزوری سے ہوتے ہیں۔ نیا رنگ کروانے سے پہلے پانی کی لیکج ٹھیک کروانا ضروری ہے۔',
    causesEn: [
      'Hidden plumbing seepage or rainwater entering from exterior walls/roof',
      'Moisture trapped behind paint causing bubbling, flaking, or powdery plaster',
      'Missing primer/putty coat on previous paintwork',
      'Normal aging, scuffs, or hairline shrinkage cracks in surface plaster',
    ],
    causesUr: [
      'قریبی پائپ سے سیپیج یا بارش کے پانی کا دیوار میں جذب ہونا',
      'نمی کی وجہ سے پینٹ پھولنا یا پلاسٹر کی پپڑی اترنا',
      'پہلے پرائمر یا پٹی صحیح نہ لگنے سے رنگ اکھڑنا',
      'وقت کے ساتھ رنگ پرانا ہونا یا پلاسٹر میں باریک دراڑیں',
    ],
    safeChecksEn: [
      'Check if the wall feels damp or is next to a bathroom, kitchen, or exterior roof drain (a plumber may be needed first if wet).',
      'Keep rooms well ventilated and move furniture away from flaking plaster dust.',
      'Avoid scraping large patches near electrical sockets or switches.',
    ],
    safeChecksUr: [
      'چیک کریں کہ دیوار گیلی تو نہیں یا باتھ روم/کچن کے ساتھ تو نہیں (گیلی ہو تو پہلے پلمبر چیک کروائیں)۔',
      'کمرے میں ہوا کا گزر رکھیں اور فرنیچر دیوار سے تھوڑا ہٹا دیں۔',
      'بجلی کے سوئچوں کے قریب سے دیوار کھرچنے سے گریز کریں۔',
    ],
    proTasksEn: [
      'Scraping loose plaster, applying waterproof damp-seal/chemical treatment, and re-plastering',
      'Full wall putty, primer, and multi-coat emulsion or weather-shield painting',
      'High ceiling work or exterior scaffolding painting',
    ],
    proTasksUr: [
      'خراب پلاسٹر اتار کر واٹر پروف کیمیکل ٹریٹمنٹ اور نیا پلاسٹر کرنا',
      'پٹی، پرائمر اور ایملشن یا ویدر شیلڈ پینٹ کرنا',
      'اونچی چھت یا بیرونی دیوار کا پینٹ',
    ],
    followUp: {
      questionEn: 'Is the wall damp/peeling (seepage), cracked plaster, or just due for fresh repainting?',
      questionUr: 'کیا دیوار پر نمی/پپڑی ہے، پلاسٹر میں دراڑ ہے، یا صرف نیا پینٹ کروانا ہے؟',
      quickAnswersEn: ['Dampness / peeling paint', 'Cracked or loose plaster', 'Fresh room repainting'],
      quickAnswersUr: ['نمی اور پینٹ اکھڑ رہا ہے', 'پلاسٹر میں دراڑ ہے', 'کمرے کا نیا پینٹ'],
    },
    urgency: 'scheduled',
  },
];

function detectSafetyHazard(text = '') {
  const clean = String(text || '').trim();
  if (!clean) {
    return {
      isDangerous: false,
      level: 'none',
      titleEn: null,
      titleUr: null,
      warningEn: null,
      warningUr: null,
      immediateStepsEn: [],
      immediateStepsUr: [],
      emergencyNumbers: [],
    };
  }

  for (const rule of HAZARD_RULES) {
    if (rule.pattern.test(clean)) {
      return {
        isDangerous: true,
        level: 'emergency',
        hazardType: rule.id,
        suggestedCategory: rule.category,
        titleEn: rule.titleEn,
        titleUr: rule.titleUr,
        warningEn: rule.warningEn,
        warningUr: rule.warningUr,
        immediateStepsEn: rule.immediateStepsEn,
        immediateStepsUr: rule.immediateStepsUr,
        emergencyNumbers: rule.emergencyNumbers,
      };
    }
  }

  return {
    isDangerous: false,
    level: 'none',
    titleEn: null,
    titleUr: null,
    warningEn: null,
    warningUr: null,
    immediateStepsEn: [],
    immediateStepsUr: [],
    emergencyNumbers: [],
  };
}

function sanitizeSafeChecks(checks = []) {
  return (Array.isArray(checks) ? checks : [])
    .map((item) => String(item || '').trim())
    .filter((item) => item.length > 0 && !UNSAFE_DIY_PATTERNS.some((p) => p.test(item)));
}

function isUrduPreferred(locale = 'en', text = '') {
  if (typeof locale === 'string' && locale.toLowerCase().startsWith('ur')) {
    return true;
  }
  return /[\u0600-\u06FF]/.test(text || '');
}

/**
 * Guarantees that even if a live LLM returns weak safety info, emergency hazards
 * are NEVER downplayed and unsafe DIY instructions are NEVER shown.
 */
function applySafetyOverride(diagnosis, combinedText) {
  const hazard = detectSafetyHazard(combinedText);
  const safeChecksEn = hazard.isDangerous
    ? []
    : sanitizeSafeChecks(diagnosis.safeBasicChecksEn);
  const safeChecksUr = hazard.isDangerous
    ? []
    : sanitizeSafeChecks(diagnosis.safeBasicChecksUr);

  const isUr = diagnosis.locale && String(diagnosis.locale).toLowerCase().startsWith('ur');
  const safetyAlert = hazard.isDangerous
    ? hazard
    : diagnosis.safetyAlert || hazard;

  return {
    ...diagnosis,
    category: hazard.isDangerous
      ? hazard.suggestedCategory || diagnosis.category
      : diagnosis.category,
    urgencySuggestion: hazard.isDangerous ? 'now' : diagnosis.urgencySuggestion,
    issueTitle: hazard.isDangerous
      ? (isUr ? hazard.titleUr : hazard.titleEn)
      : diagnosis.issueTitle,
    issueTitleEn: hazard.isDangerous ? hazard.titleEn : diagnosis.issueTitleEn,
    issueTitleUr: hazard.isDangerous ? hazard.titleUr : diagnosis.issueTitleUr,
    explanation: hazard.isDangerous
      ? (isUr ? hazard.warningUr : hazard.warningEn)
      : diagnosis.explanation,
    summaryEn: hazard.isDangerous ? hazard.warningEn : diagnosis.summaryEn,
    summaryUr: hazard.isDangerous ? hazard.warningUr : diagnosis.summaryUr,
    urduBrief: hazard.isDangerous ? hazard.warningUr : diagnosis.urduBrief,
    safeBasicChecksEn: safeChecksEn,
    safeBasicChecksUr: safeChecksUr,
    requiresProfessionalInspection: true,
    safetyAlert,
    disclaimerEn: DISCLAIMER_EN,
    disclaimerUr: DISCLAIMER_UR,
  };
}

function buildRuleBasedDiagnosis({
  text = '',
  answers = [],
  categoryHint = null,
  photoCount = 0,
  audioTranscript = '',
  locale = 'en',
}) {
  const answerList = Array.isArray(answers)
    ? answers.map((a) => String(a || '').trim()).filter(Boolean)
    : [];
  const combined = [text, audioTranscript, ...answerList]
    .filter(Boolean)
    .join('. ')
    .trim();
  const preferUrdu = isUrduPreferred(locale, combined);
  const hazard = detectSafetyHazard(combined);

  // Pick matching diagnostic profile (preferring explicit symptom match, then categoryHint)
  let profile = null;
  if (categoryHint && VALID_CATEGORIES.includes(categoryHint)) {
    profile = DIAGNOSTIC_PROFILES.find((p) => p.category === categoryHint) || null;
  }
  if (!profile) {
    profile = DIAGNOSTIC_PROFILES.find((p) => p.pattern.test(combined)) || null;
  }
  if (!profile && hazard.isDangerous) {
    profile =
      DIAGNOSTIC_PROFILES.find((p) => p.category === hazard.suggestedCategory) ||
      DIAGNOSTIC_PROFILES[2];
  }

  const hadKnownCategory = Boolean(profile);
  const resolvedProfile = profile || DIAGNOSTIC_PROFILES[2]; // default safe fallback: electrician
  const hasSpecificSymptom =
    resolvedProfile.specificPattern.test(combined) ||
    answerList.length > 0 ||
    combined.length >= 45;

  // Ask follow-up question when problem is vague or category was not clear
  const needsFollowUp = !hazard.isDangerous && (!hadKnownCategory || !hasSpecificSymptom);
  const followUpQuestions = [];
  if (needsFollowUp) {
    if (!hadKnownCategory) {
      followUpQuestions.push({
        questionEn:
          'Which part of your home or vehicle is having the issue (AC, Plumbing, Electrical, Woodwork, Car/Bike, or Paint/Wall)?',
        questionUr:
          'مسئلہ کس چیز میں ہے؟ (اے سی، پلمبنگ/پانی، بجلی، لکڑی/دروازہ، گاڑی/بائیک، یا دیوار/پینٹ)',
        quickAnswersEn: [
          'AC not cooling',
          'Water pipe leaking',
          'Electricity tripping',
          'Door or furniture broken',
          'Car or bike issue',
          'Wall paint / dampness',
        ],
        quickAnswersUr: [
          'اے سی ٹھنڈا نہیں کر رہا',
          'پانی کا پائپ لیک ہے',
          'بجلی بار بار ٹرپ ہو رہی ہے',
          'دروازہ یا فرنیچر ٹوٹا ہے',
          'گاڑی یا بائیک خراب ہے',
          'دیوار پر نمی / پینٹ اکھڑ رہا ہے',
        ],
      });
    } else {
      followUpQuestions.push(resolvedProfile.followUp);
    }
  }

  // Keep legacy priceMin/priceMax in JSON only for existing BookingForm & Phase 4 test compatibility
  const legacyEst = estimateFairPrice(resolvedProfile.category, combined);

  let confidence = hadKnownCategory ? 0.68 : 0.45;
  if (hasSpecificSymptom) confidence += 0.14;
  if (photoCount > 0) confidence += 0.06;
  if (hazard.isDangerous) confidence = 0.92;
  confidence = Number(Math.min(0.92, confidence).toFixed(2));

  const baseResult = {
    // Legacy-compatible fields
    issueTitle: preferUrdu ? resolvedProfile.titleUr : resolvedProfile.titleEn,
    explanation: preferUrdu
      ? resolvedProfile.summaryUr
      : resolvedProfile.summaryEn,
    urduBrief: resolvedProfile.summaryUr,
    confidence,
    category: resolvedProfile.category,
    urgencySuggestion: resolvedProfile.urgency,
    priceMin: legacyEst.priceMin,
    priceMax: legacyEst.priceMax,
    currency: 'PKR',
    source: 'fallback',
    // Rich AI Diagnosis fields
    issueTitleEn: resolvedProfile.titleEn,
    issueTitleUr: resolvedProfile.titleUr,
    summaryEn: resolvedProfile.summaryEn,
    summaryUr: resolvedProfile.summaryUr,
    possibleCausesEn: resolvedProfile.causesEn,
    possibleCausesUr: resolvedProfile.causesUr,
    safeBasicChecksEn: resolvedProfile.safeChecksEn,
    safeBasicChecksUr: resolvedProfile.safeChecksUr,
    professionalTasksEn: resolvedProfile.proTasksEn,
    professionalTasksUr: resolvedProfile.proTasksUr,
    requiresProfessionalInspection: true,
    needsFollowUp,
    followUpQuestions,
    safetyAlert: hazard,
    disclaimerEn: DISCLAIMER_EN,
    disclaimerUr: DISCLAIMER_UR,
    usedFallback: true,
    fallbackNoticeEn: FALLBACK_NOTICE_EN,
    fallbackNoticeUr: FALLBACK_NOTICE_UR,
    locale: preferUrdu ? 'ur' : 'en',
  };

  return applySafetyOverride(baseResult, combined);
}

module.exports = {
  detectSafetyHazard,
  applySafetyOverride,
  buildRuleBasedDiagnosis,
  DISCLAIMER_EN,
  DISCLAIMER_UR,
  FALLBACK_NOTICE_EN,
  FALLBACK_NOTICE_UR,
};
