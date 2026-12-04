const env = require('./utils/env');
const prisma = require('./utils/prisma');
const app = require('./app');
const { expireStalePendingBookings } = require('./services/booking.service');

async function start() {
  try {
    await prisma.$connect();

    // Expire pending booking requests past requestExpiresAt every 5 seconds.
    const expiryTimer = setInterval(() => {
      expireStalePendingBookings().catch(() => {});
    }, 5000);
    expiryTimer.unref();

    const server = app.listen(env.port, () => {
      console.log(`Kaarigar API running on http://localhost:${env.port} (${env.nodeEnv})`);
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
