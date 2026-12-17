const express = require('express');
const router = express.Router();
const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function getActiveUser(req) {
  return prisma.user.findUnique({ where: { id: req.userId } });
}

router.get('/', async (req, res) => {
  try {
    const userId = req.userId;
    const reminders = await prisma.reminder.findMany({
      where: {
        userMed: {
          userId: userId 
        }
      },
      include: {
        userMed: {
          include: {
            medication: true
          }
        }
      },
      orderBy: { id: 'asc' }
    });

    // Flutter'ın beklediği veri formatına map'leme
    const mappedReminders = reminders.map(r => ({
      id: r.id,
      userMedId: r.userMedId,
      medicationId: r.userMed?.medication?.id || 0,
      time: r.time,
      status: r.status,
      dosageAmount: r.dosageAmount,
      isActive: r.isActive ?? true,
      daysOfWeek: r.daysOfWeek || [], 
      medicationName: r.userMed?.medication?.name || 'Bilinmeyen İlaç',
      familyMemberId: r.userMed?.familyMemberId === null ? 0 : r.userMed.familyMemberId
    }));

    res.json({ data: mappedReminders });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
});

// --- 2. HATIRLATICI EKLE (0 / NULL KRİZİ VE İZOLE EDİLDİ) ---
router.post('/', async (req, res) => {
  try {
    const { medicationId, familyMemberId, time, daysOfWeek, dosageAmount } = req.body;

    const user = await getActiveUser(req);
    if (!user) return res.status(404).json({ message: 'Kullanici bulunamadi' });

    let fId = null;
    if (familyMemberId !== undefined && familyMemberId !== null && familyMemberId !== 0 && familyMemberId !== '0') {
      fId = parseInt(familyMemberId);
    }

    // Giriş yapan kullanıcının ID'sine mühürleyerek ara tablo kontrolü yapılıyor
    let userMed = await prisma.userMedication.findFirst({
      where: { 
        medicationId: parseInt(medicationId), 
        familyMemberId: fId, 
        userId: user.id 
      }
    });

    if (!userMed) return res.sendStatus(404);

    const reminder = await prisma.reminder.create({
      data: {
        userMedId: userMed.id,
        time: time,
        daysOfWeek: daysOfWeek || [1,2,3,4,5,6,7],
        dosageAmount: parseInt(dosageAmount) || 1,
        isActive: true,
      },
      include: {
        userMed: { include: { medication: true, familyMember: true } }
      }
    });
    
    const flatReminder = {
      ...reminder,
      familyMemberId: reminder.userMed.familyMemberId === null ? 0 : reminder.userMed.familyMemberId,
      medicationName: reminder.userMed.medication ? reminder.userMed.medication.name : 'Kayıtlı İlaç'
    };

    res.json({ data: flatReminder });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// --- 3. HATIRLATICI GÜNCELLE ---
router.param('id', async (req, res, next, id) => {
  const owned = await prisma.reminder.findFirst({
    where: { id: Number(id), userMed: { userId: req.userId } }
  });
  if (!owned) return res.sendStatus(404);
  next();
});

router.put('/:id', async (req, res) => {
  try {
    const reminder = await prisma.reminder.update({
      where: { id: parseInt(req.params.id) },
      data: Object.fromEntries(['time', 'daysOfWeek', 'dosageAmount', 'isActive']
        .filter(key => key in req.body).map(key => [key, req.body[key]])),
    });
    res.json({ data: reminder });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// --- 4. HATIRLATICI SİL ---
router.delete('/:id', async (req, res) => {
  try {
    await prisma.doseLog.deleteMany({ where: { reminderId: parseInt(req.params.id) } });
    await prisma.reminder.delete({ where: { id: parseInt(req.params.id) } });
    res.json({ message: 'Silindi' });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// --- 5. DOZ KAYDET (ALDOM / ATLADIM) ---
router.post('/:id/log', async (req, res) => {
  try {
    const { status } = req.body; 
    const log = await prisma.doseLog.create({
      data: {
        reminderId: parseInt(req.params.id),
        status: status,
        loggedAt: new Date(),
      }
    });

    if (status === 'taken') {
      const reminder = await prisma.reminder.findUnique({
        where: { id: parseInt(req.params.id) },
        include: { userMed: { include: { medication: true } } }
      });
      if (reminder?.userMed?.medication) {
        const med = reminder.userMed.medication;
        if (med.stockCount > 0) {
          await prisma.medication.update({
            where: { id: med.id },
            data: { stockCount: med.stockCount - reminder.dosageAmount }
          });
        }
      }
    }

    res.json({ data: log });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

module.exports = router;