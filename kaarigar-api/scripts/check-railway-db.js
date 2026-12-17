const path = require('node:path');
const { PrismaClient } = require(path.resolve(__dirname, '../node_modules/@prisma/client'));

async function main() {
  const railwayUrl = (process.env.RAILWAY_DATABASE_URL || '').trim();
  if (!railwayUrl) {
    console.error('Error: RAILWAY_DATABASE_URL is missing in this terminal environment.');
    process.exit(1);
  }

  const prisma = new PrismaClient({
    datasources: {
      db: { url: railwayUrl },
    },
  });

  try {
    const [info] = await prisma.$queryRawUnsafe(
      'SELECT current_database() AS db_name, version() AS pg_version'
    );
    console.log('Railway database:', info.db_name);
    console.log('PostgreSQL version:', info.pg_version);

    const tables = await prisma.$queryRawUnsafe(
      "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename"
    );

    if (tables.length === 0) {
      console.log('Public tables: 0');
      console.log('Database is empty and safe for restore.');
      return;
    }

    console.log(`Public tables (${tables.length}):`);
    for (const row of tables) {
      const safeTable = String(row.tablename).replace(/"/g, '""');
      const [countRow] = await prisma.$queryRawUnsafe(
        `SELECT COUNT(*)::int AS count FROM "public"."${safeTable}"`
      );
      console.log(`  - ${row.tablename}: ${countRow.count} row(s)`);
    }
    console.log('Database is NOT empty.');
  } catch (err) {
    console.error('Failed to connect or inspect Railway PostgreSQL.');
    if (err && err.code) {
      console.error('Error code:', err.code);
    }
    process.exitCode = 1;
  } finally {
    await prisma.$disconnect();
  }
}

main();
