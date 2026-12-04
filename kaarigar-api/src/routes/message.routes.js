const express = require('express');
const chatController = require('../controllers/chat.controller');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

router.get('/threads', authenticate, chatController.listThreads);

module.exports = router;
