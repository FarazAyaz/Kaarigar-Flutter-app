require('dotenv').config();
const bcrypt = require('bcrypt');
const {
  PrismaClient,
  Role,
  Category,
  VerificationStatus,
  BookingStatus,
} = require('@prisma/client');

const prisma = new PrismaClient();

const SALT_ROUNDS = 12;

const DEMO_CUSTOMERS = [
  {
    name: 'Areeba Khan',
    email: 'areeba.khan@demo.kaarigar.pk',
    phone: '+923215551001',
  },
  {
    name: 'Bilal Ahmed',
    email: 'bilal.ahmed@demo.kaarigar.pk',
    phone: '+923335551002',
  },
  {
    name: 'Zainab Tariq',
    email: 'zainab.tariq@demo.kaarigar.pk',
    phone: '+923455551003',
  },
];

const DEMO_WORKERS = [
  {
    name: 'Imran Malik',
    email: 'imran.electrician@demo.kaarigar.pk',
    phone: '+923005552001',
    profile: {
      category: Category.electrician,
      skills: ['UPS Installation', 'House Wiring', 'Circuit Breaker Repair'],
      rate: 1500,
      area: 'G-10',
      bio: 'Certified residential electrician with 8 years of experience across Islamabad sectors.',
      isVerified: true,
    },
    verification: {
      identityDetails: 'CNIC: 61101-1234567-1',
      skillDetails: 'NAVTTC Certified Electrician, 8 years residential & UPS systems experience',
      status: VerificationStatus.approved,
      adminRemark: 'Identity and trade certificate verified.',
    },
  },
  {
    name: 'Tariq Mahmood',
    email: 'tariq.plumber@demo.kaarigar.pk',
    phone: '+923005552002',
    profile: {
      category: Category.plumber,
      skills: ['Pipe Leak Repair', 'Geyser Installation', 'Water Motor Repair'],
      rate: 1400,
      area: 'F-8',
      bio: 'Specialist in concealed piping, gas/electric geysers, and pressure pump repairs.',
      isVerified: true,
    },
    verification: {
      identityDetails: 'CNIC: 61101-2345678-3',
      skillDetails: '10 years sanitary and plumbing installation across F-6, F-7, F-8',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and work references.',
    },
  },
  {
    name: 'Kamran Siddiqui',
    email: 'kamran.carpenter@demo.kaarigar.pk',
    phone: '+923005552003',
    profile: {
      category: Category.carpenter,
      skills: ['Custom Cabinets', 'Door Fitting', 'Furniture Repair'],
      rate: 1800,
      area: 'Saddar',
      bio: 'Experienced woodworker handling kitchen cabinets, solid wood doors, and locks.',
      isVerified: true,
    },
    verification: {
      identityDetails: 'CNIC: 37405-3456789-5',
      skillDetails: '12 years custom furniture and home carpentry in Rawalpindi Saddar',
      status: VerificationStatus.approved,
      adminRemark: 'Workshop address and CNIC verified.',
    },
  },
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
    },
    verification: {
      identityDetails: 'CNIC: 37405-4567890-7',
      skillDetails: '7 years residential painting and damp-proofing in Bahria Town',
      status: VerificationStatus.approved,
      adminRemark: 'Identity and portfolio verified.',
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
    },
    verification: {
      identityDetails: 'CNIC: 37405-5678901-9',
      skillDetails: '5 years domestic electrical maintenance in Satellite Town',
      status: VerificationStatus.pending,
      adminRemark: null,
    },
  },
  {
    name: 'Waqas Hussain',
    email: 'waqas.plumber@demo.kaarigar.pk',
    phone: '+923005552006',
    profile: {
      category: Category.plumber,
      skills: ['Bathroom Renovation', 'Sanitary Fitting', 'Drain Unclogging'],
      rate: 1700,
      area: 'DHA',
      bio: 'Reliable plumbing technician serving DHA phases with modern sanitary fittings.',
      isVerified: false,
    },
    verification: {
      identityDetails: 'CNIC: 61101-6789012-1',
      skillDetails: '6 years modern sanitary ware and PPR piping in DHA Islamabad',
      status: VerificationStatus.pending,
      adminRemark: null,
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
    },
    verification: {
      identityDetails: 'CNIC: 61101-7890123-5 | Name: Usman Farooq',
      skillDetails: '9 years residential carpentry in Islamabad G-11 sector',
      status: VerificationStatus.approved,
      adminRemark: 'Verified identity and references.',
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
    update: {
      name: adminName,
      phone: adminPhone,
      passwordHash: adminPasswordHash,
      role: Role.admin,
    },
    create: {
      name: adminName,
      email: adminEmail,
      phone: adminPhone,
      passwordHash: adminPasswordHash,
      role: Role.admin,
    },
  });
  console.log(`Seeded admin: ${admin.email}`);

  // 2. Seed Demo Customers
  for (const customer of DEMO_CUSTOMERS) {
    const email = customer.email.toLowerCase();
    await prisma.user.upsert({
      where: { email },
      update: {
        name: customer.name,
        phone: customer.phone,
        passwordHash: demoPasswordHash,
        role: Role.customer,
      },
      create: {
        name: customer.name,
        email,
        phone: customer.phone,
        passwordHash: demoPasswordHash,
        role: Role.customer,
      },
    });
  }
  console.log(`Seeded ${DEMO_CUSTOMERS.length} demo customers.`);

  // 3. Seed Demo Workers, Profiles, and Verification Requests
  for (const worker of DEMO_WORKERS) {
    const email = worker.email.toLowerCase();
    const user = await prisma.user.upsert({
      where: { email },
      update: {
        name: worker.name,
        phone: worker.phone,
        passwordHash: demoPasswordHash,
        role: Role.worker,
      },
      create: {
        name: worker.name,
        email,
        phone: worker.phone,
        passwordHash: demoPasswordHash,
        role: Role.worker,
      },
    });

    const profile = await prisma.workerProfile.upsert({
      where: { userId: user.id },
      update: {
        category: worker.profile.category,
        skills: worker.profile.skills,
        rate: worker.profile.rate,
        area: worker.profile.area,
        bio: worker.profile.bio,
        isVerified: worker.profile.isVerified,
      },
      create: {
        userId: user.id,
        category: worker.profile.category,
        skills: worker.profile.skills,
        rate: worker.profile.rate,
        area: worker.profile.area,
        bio: worker.profile.bio,
        isVerified: worker.profile.isVerified,
      },
    });

    const existingReq = await prisma.verificationRequest.findFirst({
      where: { workerId: profile.id },
    });

    if (!existingReq) {
      await prisma.verificationRequest.create({
        data: {
          workerId: profile.id,
          identityDetails: worker.verification.identityDetails,
          skillDetails: worker.verification.skillDetails,
          documentUrl: null,
          status: worker.verification.status,
          adminRemark: worker.verification.adminRemark,
        },
      });
    }
  }
  console.log(`Seeded ${DEMO_WORKERS.length} demo workers across all 4 categories and 8 Islamabad/Rawalpindi areas.`);

  // 4. Seed sample bookings & reviews idempotently if none exist yet
  const existingBookings = await prisma.booking.count();
  if (existingBookings === 0) {
    const areeba = await prisma.user.findUnique({ where: { email: 'areeba.khan@demo.kaarigar.pk' } });
    const bilal = await prisma.user.findUnique({ where: { email: 'bilal.ahmed@demo.kaarigar.pk' } });
    const imranProfile = await prisma.workerProfile.findFirst({ where: { user: { email: 'imran.electrician@demo.kaarigar.pk' } } });
    const tariqProfile = await prisma.workerProfile.findFirst({ where: { user: { email: 'tariq.plumber@demo.kaarigar.pk' } } });
    const kamranProfile = await prisma.workerProfile.findFirst({ where: { user: { email: 'kamran.carpenter@demo.kaarigar.pk' } } });
    const nadeemProfile = await prisma.workerProfile.findFirst({ where: { user: { email: 'nadeem.painter@demo.kaarigar.pk' } } });

    if (areeba && bilal && imranProfile && tariqProfile && kamranProfile && nadeemProfile) {
      const b1 = await prisma.booking.create({
        data: {
          customerId: areeba.id,
          workerId: imranProfile.id,
          category: Category.electrician,
          description: 'Ceiling fan capacitor and lounge DB breaker check.',
          address: 'House 12, Street 5, G-10/2, Islamabad',
          scheduledDate: new Date(Date.now() - 2 * 24 * 60 * 60 * 1000),
          status: BookingStatus.completed,
        },
      });
      await prisma.review.create({
        data: {
          bookingId: b1.id,
          customerId: areeba.id,
          workerId: imranProfile.id,
          rating: 5,
          comment: 'On time, neat wiring, explained the fault before starting.',
        },
      });

      const b2 = await prisma.booking.create({
        data: {
          customerId: bilal.id,
          workerId: tariqProfile.id,
          category: Category.plumber,
          description: 'Kitchen sink mixer tap leak and geyser pressure check.',
          address: 'House 8, Street 14, F-8/3, Islamabad',
          scheduledDate: new Date(Date.now() - 3 * 24 * 60 * 60 * 1000),
          status: BookingStatus.completed,
        },
      });
      await prisma.review.create({
        data: {
          bookingId: b2.id,
          customerId: bilal.id,
          workerId: tariqProfile.id,
          rating: 5,
          comment: 'Clean work, fixed the leak quickly and charged fairly.',
        },
      });

      const b3 = await prisma.booking.create({
        data: {
          customerId: areeba.id,
          workerId: kamranProfile.id,
          category: Category.carpenter,
          description: 'Kitchen cabinet hinge replacement and bedroom door lock.',
          address: 'House 12, Street 5, G-10/2, Islamabad',
          scheduledDate: new Date(Date.now() - 5 * 24 * 60 * 60 * 1000),
          status: BookingStatus.completed,
        },
      });
      await prisma.review.create({
        data: {
          bookingId: b3.id,
          customerId: areeba.id,
          workerId: kamranProfile.id,
          rating: 4,
          comment: 'Polite carpenter, solid cabinet alignment.',
        },
      });

      await prisma.booking.create({
        data: {
          customerId: bilal.id,
          workerId: nadeemProfile.id,
          category: Category.painter,
          description: 'Drawing room damp wall touch-up and ceiling coat.',
          address: 'House 21, Phase 4, Bahria Town, Rawalpindi',
          scheduledDate: new Date(Date.now() + 2 * 24 * 60 * 60 * 1000),
          status: BookingStatus.pending,
        },
      });
      console.log('Seeded 4 sample bookings and 3 verified reviews.');
    }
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
