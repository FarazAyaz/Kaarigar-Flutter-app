require('dotenv').config();
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const bcrypt = require('bcrypt');
const {
  PrismaClient,
  Role,
  Category,
  VerificationStatus,
  BookingStatus,
  Urgency,
  FlagType,
  FlagSeverity,
  FlagStatus,
} = require('@prisma/client');

const prisma = new PrismaClient();
const SALT_ROUNDS = 12;

// Tiny PNG generator for deterministic local seed assets under uploads/seed/
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c ^= buf[i];
    for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
  }
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const typeBuf = Buffer.from(type, 'ascii');
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBuf, data])), 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

function createSolidPng(width, height, [r, g, b]) {
  const sig = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) {
    const rowStart = y * (width * 4 + 1);
    raw[rowStart] = 0;
    for (let x = 0; x < width; x++) {
      const p = rowStart + 1 + x * 4;
      const shade = Math.round(((x + y) / (width + height)) * 28);
      raw[p] = Math.max(0, Math.min(255, r - shade));
      raw[p + 1] = Math.max(0, Math.min(255, g - shade));
      raw[p + 2] = Math.max(0, Math.min(255, b - shade));
      raw[p + 3] = 255;
    }
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([
    sig,
    pngChunk('IHDR', ihdr),
    pngChunk('IDAT', idat),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

function ensureSeedImages() {
  const seedDir = path.resolve(__dirname, '../uploads/seed');
  fs.mkdirSync(seedDir, { recursive: true });
  const files = {
    'work-electric.png': [254, 240, 199],
    'work-plumber.png': [224, 242, 254],
    'work-ac.png': [252, 231, 243],
    'work-carpenter.png': [255, 237, 213],
    'work-mechanic.png': [226, 232, 240],
    'work-painter.png': [234, 234, 245],
  };
  for (const [name, rgb] of Object.entries(files)) {
    const target = path.join(seedDir, name);
    if (!fs.existsSync(target)) {
      fs.writeFileSync(target, createSolidPng(160, 120, rgb));
    }
  }
}

const DEMO_CUSTOMERS = [
  { name: 'Areeba Khan', email: 'areeba.khan@demo.kaarigar.pk', phone: '+923215551001' },
  { name: 'Bilal Ahmed', email: 'bilal.ahmed@demo.kaarigar.pk', phone: '+923335551002' },
  { name: 'Zainab Tariq', email: 'zainab.tariq@demo.kaarigar.pk', phone: '+923455551003' },
  { name: 'Sara Ahmed', email: 'sara.ahmed@demo.kaarigar.pk', phone: '+923005551004' },
  { name: 'Hamza Siddiqui', email: 'hamza.siddiqui@demo.kaarigar.pk', phone: '+923125551005' },
];

const DEMO_WORKERS = [
  // Electrician (2)
  {
    name: 'Imran Malik',
    email: 'imran.electrician@demo.kaarigar.pk',
    phone: '+923005552001',
    profile: {
      category: Category.electrician,
      skills: ['UPS Installation', 'House Wiring', 'Circuit Breaker Repair'],
      rate: 1000,
      area: 'G-10',
      bio: 'Certified residential electrician with 12 years of experience across Islamabad sectors.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 12,
      jobsCompleted: 34,
      onTimePercent: 98,
      trustScore: 94,
      workPhotoUrls: ['/uploads/seed/work-electric.png'],
      aiReviewSummary:
        'Customers praise his punctuality, neat DB wiring, and clear upfront pricing across G-10.',
    },
    verification: {
      identityDetails: 'CNIC: 61101-1234567-1 | Name: Imran Malik',
      skillDetails: 'NAVTTC Certified Electrician, 12 years residential & UPS systems experience',
      status: VerificationStatus.approved,
      adminRemark: 'Identity and trade certificate verified.',
    },
  },
  {
    name: 'Salman Raza',
    email: 'salman.electrician@demo.kaarigar.pk',
    phone: '+923005552005',
    profile: {
      category: Category.electrician,
      skills: ['AC Wiring', 'LED Lighting', 'Distribution Board'],
      rate: 1300,
      area: 'Satellite Town',
      bio: 'Quick troubleshooting for wiring faults, inverter AC lines, and panel upgrades.',
      isVerified: false,
      isAvailable: false,
      experienceYears: 5,
      jobsCompleted: 0,
      onTimePercent: null,
      trustScore: 55,
      workPhotoUrls: ['/uploads/seed/work-electric.png'],
    },
    verification: {
      identityDetails: 'CNIC: 37405-5678901-9 | Name: Salman Raza',
      skillDetails: '5 years domestic electrical maintenance in Satellite Town',
      status: VerificationStatus.pending,
      adminRemark: null,
    },
  },
  // Plumber (2)
  {
    name: 'Tariq Mahmood',
    email: 'tariq.plumber@demo.kaarigar.pk',
    phone: '+923005552002',
    profile: {
      category: Category.plumber,
      skills: ['Pipe Leak Repair', 'Geyser Installation', 'Water Motor Repair'],
      rate: 900,
      area: 'F-8',
      bio: 'Specialist in concealed piping, gas/electric geysers, and pressure pump repairs.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 10,
      jobsCompleted: 27,
      onTimePercent: 96,
      trustScore: 91,
      workPhotoUrls: ['/uploads/seed/work-plumber.png'],
      aiReviewSummary:
        'Fast leak detection, brings genuine fittings, and leaves kitchens and bathrooms clean.',
    },
    verification: {
      identityDetails: 'CNIC: 61101-2345678-3 | Name: Tariq Mahmood',
      skillDetails: '10 years sanitary and plumbing installation across F-6, F-7, F-8',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and work references.',
    },
  },
  {
    name: 'Waqas Hussain',
    email: 'waqas.plumber@demo.kaarigar.pk',
    phone: '+923005552006',
    profile: {
      category: Category.plumber,
      skills: ['Bathroom Renovation', 'Sanitary Fitting', 'Drain Unclogging'],
      rate: 1400,
      area: 'DHA',
      bio: 'Reliable plumbing technician serving DHA phases with modern sanitary fittings.',
      isVerified: false,
      isAvailable: false,
      experienceYears: 6,
      jobsCompleted: 0,
      onTimePercent: null,
      trustScore: 52,
      workPhotoUrls: ['/uploads/seed/work-plumber.png'],
    },
    verification: {
      identityDetails: 'CNIC: 61101-6789012-1 | Name: Waqas Hussain',
      skillDetails: '6 years modern sanitary ware and PPR piping in DHA Islamabad',
      status: VerificationStatus.pending,
      adminRemark: null,
    },
  },
  // AC Technician (2)
  {
    name: 'Bilal AC Expert',
    email: 'bilal.ac@demo.kaarigar.pk',
    phone: '+923005552009',
    profile: {
      category: Category.ac,
      skills: ['Inverter AC Gas Refill', 'Split AC Service', 'AC Water Leak Fix'],
      rate: 1500,
      area: 'G-10',
      bio: 'Specialist in inverter split AC servicing, R410A/R32 gas charging, and drainage leaks.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 8,
      jobsCompleted: 41,
      onTimePercent: 97,
      trustScore: 95,
      workPhotoUrls: ['/uploads/seed/work-ac.png'],
      aiReviewSummary:
        'Known for thorough inverter AC gas refills and fixing indoor water leaks cleanly.',
    },
    verification: {
      identityDetails: 'CNIC: 61101-9123456-1 | Name: Bilal AC Expert',
      skillDetails: '8 years HVAC and inverter AC service across G-10, G-11, F-10',
      status: VerificationStatus.approved,
      adminRemark: 'Verified HVAC diploma and CNIC.',
    },
  },
  {
    name: 'Kashif Mehmood',
    email: 'kashif.ac@demo.kaarigar.pk',
    phone: '+923005552010',
    profile: {
      category: Category.ac,
      skills: ['AC Installation', 'Compressor Repair', 'PCB Card Repair'],
      rate: 1800,
      area: 'I-8',
      bio: 'Split AC installation, outdoor bracket mounting, and inverter PCB repair.',
      isVerified: true,
      isAvailable: false, // Busy / Offline sample
      experienceYears: 9,
      jobsCompleted: 22,
      onTimePercent: 93,
      trustScore: 87,
      workPhotoUrls: ['/uploads/seed/work-ac.png'],
    },
    verification: {
      identityDetails: 'CNIC: 61101-9234567-3 | Name: Kashif Mehmood',
      skillDetails: '9 years residential AC installation and PCB diagnostics in I-8',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and trade history.',
    },
  },
  // Carpenter (2)
  {
    name: 'Kamran Siddiqui',
    email: 'kamran.carpenter@demo.kaarigar.pk',
    phone: '+923005552003',
    profile: {
      category: Category.carpenter,
      skills: ['Custom Cabinets', 'Door Fitting', 'Furniture Repair'],
      rate: 1200,
      area: 'Saddar',
      bio: 'Experienced woodworker handling kitchen cabinets, solid wood doors, and locks.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 12,
      jobsCompleted: 29,
      onTimePercent: 94,
      trustScore: 89,
      workPhotoUrls: ['/uploads/seed/work-carpenter.png'],
      aiReviewSummary:
        'Reliable cabinet hinge alignment and solid wood door repairs at honest rates.',
    },
    verification: {
      identityDetails: 'CNIC: 37405-3456789-5 | Name: Kamran Siddiqui',
      skillDetails: '12 years custom furniture and home carpentry in Rawalpindi Saddar',
      status: VerificationStatus.approved,
      adminRemark: 'Workshop address and CNIC verified.',
    },
  },
  {
    name: 'Usman Farooq',
    email: 'usman.carpenter@demo.kaarigar.pk',
    phone: '+923005552007',
    profile: {
      category: Category.carpenter,
      skills: ['Wardrobe Fitting', 'Door Locks', 'Kitchen Hinges'],
      rate: 1450,
      area: 'G-11',
      bio: 'Clean woodwork, door alignment, and modular cabinet maintenance in G-11 & G-10.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 9,
      jobsCompleted: 18,
      onTimePercent: 95,
      trustScore: 88,
      workPhotoUrls: ['/uploads/seed/work-carpenter.png'],
    },
    verification: {
      identityDetails: 'CNIC: 61101-7890123-5 | Name: Usman Farooq',
      skillDetails: '9 years residential carpentry in Islamabad G-11 sector',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and references.',
    },
  },
  // Mechanic (2)
  {
    name: 'Zeeshan Auto Care',
    email: 'zeeshan.mechanic@demo.kaarigar.pk',
    phone: '+923005552011',
    profile: {
      category: Category.mechanic,
      skills: ['Car Battery & Jumpstart', 'Engine Diagnostics', 'Brake & Suspension'],
      rate: 1200,
      area: 'G-11',
      bio: 'Mobile car & bike mechanic for home battery jumpstarts, oil changes, and tuning.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 11,
      jobsCompleted: 25,
      onTimePercent: 95,
      trustScore: 90,
      workPhotoUrls: ['/uploads/seed/work-mechanic.png'],
      aiReviewSummary:
        'Arrives quickly with diagnostic scanner and fixes home car start issues honestly.',
    },
    verification: {
      identityDetails: 'CNIC: 61101-9345678-5 | Name: Zeeshan Auto Care',
      skillDetails: '11 years EFI car & motorcycle diagnostics in G-11 Markaz',
      status: VerificationStatus.approved,
      adminRemark: 'Workshop and CNIC verified.',
    },
  },
  {
    name: 'Asif Mechanic',
    email: 'asif.mechanic@demo.kaarigar.pk',
    phone: '+923005552012',
    profile: {
      category: Category.mechanic,
      skills: ['Oil Change & Tuning', 'Bike Repair', 'Alternator & Starter'],
      rate: 1000,
      area: 'Saddar',
      bio: 'Home car & motorbike maintenance, starter repair, and periodic service.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 7,
      jobsCompleted: 14,
      onTimePercent: 92,
      trustScore: 84,
      workPhotoUrls: ['/uploads/seed/work-mechanic.png'],
    },
    verification: {
      identityDetails: 'CNIC: 37405-9456789-7 | Name: Asif Mechanic',
      skillDetails: '7 years auto electrical & mechanical repairs in Saddar Rawalpindi',
      status: VerificationStatus.approved,
      adminRemark: 'Identity verified.',
    },
  },
  // Painter (2)
  {
    name: 'Nadeem Abbas',
    email: 'nadeem.painter@demo.kaarigar.pk',
    phone: '+923005552004',
    profile: {
      category: Category.painter,
      skills: ['Interior Wall Painting', 'Weather Shield Exterior', 'Wood Polish'],
      rate: 1600,
      area: 'Bahria Town',
      bio: 'Clean finish interior, exterior weather shield, and dampness treatment specialist.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 7,
      jobsCompleted: 19,
      onTimePercent: 94,
      trustScore: 88,
      workPhotoUrls: ['/uploads/seed/work-painter.png'],
    },
    verification: {
      identityDetails: 'CNIC: 37405-4567890-7 | Name: Nadeem Abbas',
      skillDetails: '7 years residential painting and damp-proofing in Bahria Town',
      status: VerificationStatus.approved,
      adminRemark: 'Identity and portfolio verified.',
    },
  },
  {
    name: 'Faisal Qureshi',
    email: 'faisal.painter@demo.kaarigar.pk',
    phone: '+923005552008',
    profile: {
      category: Category.painter,
      skills: ['Ceiling Paint', 'Texture Finish', 'Waterproofing'],
      rate: 1550,
      area: 'I-8',
      bio: 'Dust-free interior painting, damp treatment, and door polish across I-8 & F-8.',
      isVerified: true,
      isAvailable: true,
      experienceYears: 8,
      jobsCompleted: 16,
      onTimePercent: 93,
      trustScore: 86,
      workPhotoUrls: ['/uploads/seed/work-painter.png'],
    },
    verification: {
      identityDetails: 'CNIC: 61101-8901234-7 | Name: Faisal Qureshi',
      skillDetails: '8 years interior painting and waterproofing in I-8 Islamabad',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and work portfolio.',
    },
  },
];

async function main() {
  ensureSeedImages();

  const adminEmail = (process.env.ADMIN_EMAIL || 'admin@kaarigar.pk').toLowerCase().trim();
  const adminName = process.env.ADMIN_NAME || 'Kaarigar Admin';
  const adminPhone = process.env.ADMIN_PHONE || '+923001112233';
  const adminPassword = process.env.ADMIN_PASSWORD;
  const demoPassword = process.env.DEMO_USER_PASSWORD;

  if (!adminPassword || adminPassword.length < 8) {
    throw new Error('ADMIN_PASSWORD must be set in .env and be at least 8 characters long.');
  }
  if (!demoPassword || demoPassword.length < 8) {
    throw new Error('DEMO_USER_PASSWORD must be set in .env and be at least 8 characters long.');
  }

  const [adminPasswordHash, demoPasswordHash] = await Promise.all([
    bcrypt.hash(adminPassword, SALT_ROUNDS),
    bcrypt.hash(demoPassword, SALT_ROUNDS),
  ]);

  // 1. Seed Admin
  const admin = await prisma.user.upsert({
    where: { email: adminEmail },
    update: { name: adminName, phone: adminPhone, passwordHash: adminPasswordHash, role: Role.admin },
    create: { name: adminName, email: adminEmail, phone: adminPhone, passwordHash: adminPasswordHash, role: Role.admin },
  });
  console.log(`Seeded admin: ${admin.email}`);

  // 2. Seed 5 Demo Customers
  for (const customer of DEMO_CUSTOMERS) {
    const email = customer.email.toLowerCase();
    await prisma.user.upsert({
      where: { email },
      update: { name: customer.name, phone: customer.phone, passwordHash: demoPasswordHash, role: Role.customer, languagePref: 'en' },
      create: { name: customer.name, email, phone: customer.phone, passwordHash: demoPasswordHash, role: Role.customer, languagePref: 'en' },
    });
  }
  console.log(`Seeded ${DEMO_CUSTOMERS.length} demo customers.`);

  // 3. Seed 12 Demo Workers (2 per category across all 6 categories)
  for (const worker of DEMO_WORKERS) {
    const email = worker.email.toLowerCase();
    const user = await prisma.user.upsert({
      where: { email },
      update: { name: worker.name, phone: worker.phone, passwordHash: demoPasswordHash, role: Role.worker, languagePref: 'ur' },
      create: { name: worker.name, email, phone: worker.phone, passwordHash: demoPasswordHash, role: Role.worker, languagePref: 'ur' },
    });

    const p = worker.profile;
    const profile = await prisma.workerProfile.upsert({
      where: { userId: user.id },
      update: {
        category: p.category,
        skills: p.skills,
        rate: p.rate,
        area: p.area,
        bio: p.bio,
        isVerified: p.isVerified,
        isAvailable: p.isAvailable,
        experienceYears: p.experienceYears,
        workPhotoUrls: p.workPhotoUrls || [],
        jobsCompleted: p.jobsCompleted || 0,
        onTimePercent: p.onTimePercent ?? null,
        trustScore: p.trustScore || 60,
        aiReviewSummary: p.aiReviewSummary || null,
        aiReviewSummaryAt: p.aiReviewSummary ? new Date() : null,
      },
      create: {
        userId: user.id,
        category: p.category,
        skills: p.skills,
        rate: p.rate,
        area: p.area,
        bio: p.bio,
        isVerified: p.isVerified,
        isAvailable: p.isAvailable,
        experienceYears: p.experienceYears,
        workPhotoUrls: p.workPhotoUrls || [],
        jobsCompleted: p.jobsCompleted || 0,
        onTimePercent: p.onTimePercent ?? null,
        trustScore: p.trustScore || 60,
        aiReviewSummary: p.aiReviewSummary || null,
        aiReviewSummaryAt: p.aiReviewSummary ? new Date() : null,
      },
    });

    const existingReq = await prisma.verificationRequest.findFirst({ where: { workerId: profile.id } });
    if (!existingReq) {
      await prisma.verificationRequest.create({
        data: {
          workerId: profile.id,
          identityDetails: worker.verification.identityDetails,
          skillDetails: worker.verification.skillDetails,
          documentUrl: p.workPhotoUrls?.[0] || null,
          status: worker.verification.status,
          adminRemark: worker.verification.adminRemark,
        },
      });
    }
  }
  console.log(`Seeded ${DEMO_WORKERS.length} demo workers across all 6 categories.`);

  // 4. Seed sample multi-aspect reviews & 1 open ReviewFlag idempotently
  const areeba = await prisma.user.findUnique({ where: { email: 'areeba.khan@demo.kaarigar.pk' } });
  const sara = await prisma.user.findUnique({ where: { email: 'sara.ahmed@demo.kaarigar.pk' } });
  const imran = await prisma.workerProfile.findFirst({ where: { user: { email: 'imran.electrician@demo.kaarigar.pk' } } });
  const bilalAc = await prisma.workerProfile.findFirst({ where: { user: { email: 'bilal.ac@demo.kaarigar.pk' } } });
  const tariq = await prisma.workerProfile.findFirst({ where: { user: { email: 'tariq.plumber@demo.kaarigar.pk' } } });

  const existingReviews = await prisma.review.count();
  if (existingReviews === 0 && areeba && sara && imran && bilalAc && tariq) {
    const b1 = await prisma.booking.create({
      data: {
        customerId: sara.id,
        workerId: imran.id,
        category: Category.electrician,
        description: 'Ceiling fan capacitor replacement and DB breaker check.',
        address: 'House 12, Street 5, G-10/2, Islamabad',
        scheduledDate: new Date(Date.now() - 2 * 86400000),
        status: BookingStatus.completed,
        urgency: Urgency.today,
        priceMin: 800,
        priceMax: 1200,
        agreedPrice: 1000,
        cashReceived: 1000,
        completedAt: new Date(Date.now() - 2 * 86400000),
      },
    });
    await prisma.review.create({
      data: {
        bookingId: b1.id,
        customerId: sara.id,
        workerId: imran.id,
        rating: 5,
        qualityRating: 5,
        punctualityRating: 5,
        priceRating: 5,
        behaviourRating: 5,
        tags: ['On time', 'Clean work', 'Fair price'],
        comment: 'Came within 15 minutes, fixed the fan neatly and charged Rs 1,000.',
        aiSentiment: 'positive',
      },
    });

    const b2 = await prisma.booking.create({
      data: {
        customerId: areeba.id,
        workerId: bilalAc.id,
        category: Category.ac,
        description: 'Inverter split AC low cooling and indoor unit water drip.',
        address: 'House 14, Street 6, G-10/3, Islamabad',
        scheduledDate: new Date(Date.now() - 3 * 86400000),
        status: BookingStatus.completed,
        urgency: Urgency.now,
        priceMin: 2500,
        priceMax: 4000,
        agreedPrice: 3200,
        cashReceived: 3200,
        completedAt: new Date(Date.now() - 3 * 86400000),
      },
    });
    await prisma.review.create({
      data: {
        bookingId: b2.id,
        customerId: areeba.id,
        workerId: bilalAc.id,
        rating: 5,
        qualityRating: 5,
        punctualityRating: 5,
        priceRating: 4,
        behaviourRating: 5,
        tags: ['Explained the problem', 'Clean work', 'Brought own tools'],
        comment: 'Cleared clogged drain pipe and topped up R410A gas properly.',
        aiSentiment: 'positive',
      },
    });

    const b3 = await prisma.booking.create({
      data: {
        customerId: sara.id,
        workerId: tariq.id,
        category: Category.plumber,
        description: 'Kitchen mixer tap leak and sink trap tightening.',
        address: 'House 8, Street 14, F-8/3, Islamabad',
        scheduledDate: new Date(Date.now() - 4 * 86400000),
        status: BookingStatus.completed,
        urgency: Urgency.today,
        priceMin: 600,
        priceMax: 1000,
        agreedPrice: 800,
        cashReceived: 800,
        completedAt: new Date(Date.now() - 4 * 86400000),
      },
    });
    await prisma.review.create({
      data: {
        bookingId: b3.id,
        customerId: sara.id,
        workerId: tariq.id,
        rating: 5,
        qualityRating: 5,
        punctualityRating: 4,
        priceRating: 5,
        behaviourRating: 5,
        tags: ['Polite', 'Fair price'],
        comment: 'Fixed kitchen tap leak neatly in 20 minutes.',
        aiSentiment: 'positive',
      },
    });
    console.log('Seeded 3 completed bookings with multi-aspect reviews.');
  }

  // 5. Seed 1 open ReviewFlag for Admin A4 demo
  const existingFlags = await prisma.reviewFlag.count();
  if (existingFlags === 0 && imran) {
    const sampleBooking = await prisma.booking.findFirst({ where: { workerId: imran.id } });
    await prisma.reviewFlag.create({
      data: {
        bookingId: sampleBooking?.id || null,
        workerId: imran.id,
        type: FlagType.price_too_high,
        severity: FlagSeverity.medium,
        reason: 'Sample AI alert: proposed offer exceeded typical G-10 fan repair range (Rs 800–1,200) by >40%.',
        status: FlagStatus.open,
      },
    });
    console.log('Seeded 1 open ReviewFlag.');
  }
}

main()
  .catch((error) => {
    console.error('Seed failed:', error);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
