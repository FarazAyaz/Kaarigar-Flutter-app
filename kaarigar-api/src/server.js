const os = require('node:os');
const env = require('./utils/env');
const prisma = require('./utils/prisma');
const app = require('./app');
const geminiProvider = require('./services/ai/geminiProvider');
const { expireStalePendingBookings } = require('./services/booking.service');

function getLanIpv4Addresses() {
  const nets = os.networkInterfaces();
  const addresses = [];
  for (const [name, entries] of Object.entries(nets)) {
    if (!entries) continue;
    for (const info of entries) {
      if (
        info.family === 'IPv4' &&
        !info.internal &&
        !info.address.startsWith('169.254.')
      ) {
        addresses.push({ name, address: info.address });
      }
    }
  }
  return addresses;
}

async function start() {
  try {
    await prisma.$connect();

    // Expire pending booking requests past requestExpiresAt every 5 seconds.
    const expiryTimer = setInterval(() => {
      expireStalePendingBookings().catch(() => {});
    }, 5000);
    expiryTimer.unref();

    const server = app.listen(env.port, env.host, () => {
      console.log(
        `Kaarigar API listening on http://${env.host}:${env.port} (${env.nodeEnv})`
      );
      // Safe boolean-only diagnostic log (never logs API key values)
      console.log(
        `  Gemini AI: GEMINI_API_KEY configured=${geminiProvider.isConfigured()}, model=${env.geminiModel}`
      );
      console.log(`  Local: http://localhost:${env.port}/health`);
      for (const lan of getLanIpv4Addresses()) {
        console.log(`  LAN (${lan.name}): http://${lan.address}:${env.port}/health`);
      }
    });

    const shutdown = async (signal) => {
      console.log(`Received ${signal}. Shutting down gracefully...`);
      clearInterval(expiryTimer);
      server.close(async () => {
        await prisma.$disconnect();
        process.exit(0);
      });
    };

    process.on('SIGINT', () => shutdown('SIGINT'));
    process.on('SIGTERM', () => shutdown('SIGTERM'));
  } catch (error) {
    console.error('Failed to start Kaarigar API:', error);
    await prisma.$disconnect();
    process.exit(1);
  }
}

start();
