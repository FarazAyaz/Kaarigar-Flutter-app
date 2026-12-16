require('./env');
const prisma = require('./prisma');

async function main() {
  try {
    const rows = await prisma.$queryRaw`SELECT 1 AS ok`;
    if (!Array.isArray(rows) || rows.length === 0) {
      throw new Error('SELECT 1 returned an empty result.');
    }
    console.log('DB OK');
    await prisma.$disconnect();
    process.exit(0);
  } catch (err) {
    console.error(err.message || 'Database connection failed');
    await prisma.$disconnect();
    process.exit(1);
  }
}

main();
