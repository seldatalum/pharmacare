const express = require('express');
const router = express.Router();
const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function getActiveUser(req) {
  return prisma.user.findUnique({ where: { id: req.userId } });
}

router.get('/', async (req, res) => {
  try {
    const user = await getActiveUser(req);
    if (!user) return res.status(404).json({ message: 'Kullanıcı bulunamadı' });

    const dbFamilyMembers = await prisma.familyMember.findMany({
      where: { userId: user.id },
      orderBy: { id: 'asc' }
    });

    const hasSelf = dbFamilyMembers.some(member => member.relation === 'Kendim' || member.id === 0);
    let finalMembers = [...dbFamilyMembers];
    
    if (!hasSelf) {
      finalMembers.unshift({
        id: 0, 
        name: user.name,
        relation: 'Kendim',
        birthDate: user.birthDate,
        notes: 'Ana Kullanıcı Hesabı',
        userId: user.id
      });
    }

    res.json({ data: finalMembers });
  } catch (error) {

    res.status(500).json({ message: 'Aile üyeleri yüklenemedi' });
  }
});

// --- 2. AİLE ÜYESİ EKLE (İZOLE EDİLDİ) ---
router.post('/', async (req, res) => {
  try {
    const { name, relation, birthDate, notes } = req.body;
    
    const user = await getActiveUser(req);
    if (!user) return res.status(404).json({ message: 'Kullanici bulunamadi' });

    const member = await prisma.familyMember.create({
      data: {
        name,
        relation: relation || 'Diger',
        birthDate: birthDate ? new Date(birthDate) : null,
        notes: notes || null,
        userId: user.id, // Sadece bu kullanıcıya bağlanıyor
      }
    });
    res.json({ data: member });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// --- 3. AİLE ÜYESİ GÜNCELLE (KENDİM/0 KORUMASI KORUNDU) ---
router.put('/:id', async (req, res) => {
  try {
    const memberId = parseInt(req.params.id);

    if (memberId === 0) {
      return res.status(403).json({ message: 'Ana kullanıcı hesabı bu endpoint üzerinden güncellenemez.' });
    }

    const { name, relation, birthDate, notes } = req.body;
    const updateData = {};
    if (name !== undefined) updateData.name = name;
    if (relation !== undefined) updateData.relation = relation;
    if (notes !== undefined) updateData.notes = notes;
    if (birthDate !== undefined) {
      updateData.birthDate = birthDate ? new Date(birthDate) : null;
    }

    const member = await prisma.familyMember.update({
      where: { id: memberId, userId: req.userId },
      data: updateData,
    });
    res.json({ data: member });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// --- 4. AİLE ÜYESİ SİL (KENDİM/0 KORUMASI KORUNDU) ---
router.delete('/:id', async (req, res) => {
  try {
    const memberId = parseInt(req.params.id);

    if (memberId === 0) {
      return res.status(403).json({ message: 'Ana kullanıcı hesabı silinemez.' });
    }

    const result = await prisma.familyMember.deleteMany({
      where: { id: memberId, userId: req.userId, userMeds: { none: {} } }
    });
    if (!result.count) return res.status(409).json({ message: 'Üye bulunamadı veya kayıtlı ilaçları var.' });
    res.json({ message: 'Silindi' });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

module.exports = router;