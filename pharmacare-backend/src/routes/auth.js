const express = require('express');
const { register, login } = require('../controllers/authController');

const router = express.Router();

const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

router.post('/register', register);
router.post('/login', login);

router.delete('/delete-account', require('../middleware/auth'), async (req, res) => {
  const userId = req.userId;
  await prisma.$transaction(async tx => {
    const links = await tx.userMedication.findMany({ where: { userId } });
    await tx.userMedication.deleteMany({ where: { userId } });
    await tx.medication.deleteMany({
      where: { id: { in: links.map(link => link.medicationId) }, userMedications: { none: {} } }
    });
    await tx.familyMember.deleteMany({ where: { userId } });
    await tx.user.delete({ where: { id: userId } });
  });
  res.json({ success: true });
});
module.exports = router;
