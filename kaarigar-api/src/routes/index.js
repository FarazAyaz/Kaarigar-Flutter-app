const express = require('express');
const healthRoutes = require('./health.routes');
const authRoutes = require('./auth.routes');
const adminRoutes = require('./admin.routes');
const workerRoutes = require('./worker.routes');
const verificationRoutes = require('./verification.routes');
const bookingRoutes = require('./booking.routes');
const reviewRoutes = require('./review.routes');
const complaintRoutes = require('./complaint.routes');
const agentRoutes = require('./agent.routes');
const offerRoutes = require('./offer.routes');
const messageRoutes = require('./message.routes');
const aiRoutes = require('./ai.routes');

const router = express.Router();

router.use('/health', healthRoutes);
router.use('/auth', authRoutes);
router.use('/workers', workerRoutes);
router.use('/verification', verificationRoutes);
router.use('/bookings', bookingRoutes);
router.use('/offers', offerRoutes);
router.use('/messages', messageRoutes);
router.use('/ai', aiRoutes);
router.use('/reviews', reviewRoutes);
router.use('/complaints', complaintRoutes);
router.use('/admin', adminRoutes);
router.use('/agent', agentRoutes);

module.exports = router;
