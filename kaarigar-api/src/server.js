const env = require('./utils/env');
const prisma = require('./utils/prisma');
const app = require('./app');

async function start() {
  try {
    await prisma.$connect();

    const server = app.listen(env.port, () => {
      console.log(`Kaarigar API running on http://localhost:${env.port} (${env.nodeEnv})`);
    });

    const shutdown = async (signal) => {
      console.log(`Received ${signal}. Shutting down gracefully...`);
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
