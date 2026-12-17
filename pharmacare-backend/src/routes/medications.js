const express = require('express');
const router = express.Router();
const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();
const { checkInteractions } = require('../services/interactionService'); 

async function getActiveUser(req) {
  return prisma.user.findUnique({ where: { id: req.userId } });
}

router.get('/', async (req, res) => {
  try {
    const user = await getActiveUser(req);
    if (!user) return res.status(404).json({ message: 'Kullanici bulunamadi' });

    // Mühendislik Filtresi: Sadece BU kullanıcıya ait ara tablo ilişkisi olan ilaçları getir
    const medications = await prisma.medication.findMany({
      where: {
        userMedications: {
          some: {
            userId: user.id
          }
        }
      },
      include: {
        userMedications: { where: { userId: user.id } }
      },
      orderBy: { createdAt: 'desc' }
    });

    const mappedData = medications.map(med => {
      const userMedRelation = med.userMedications.find(um => um.userId === user.id);
      
      let fId = userMedRelation ? userMedRelation.familyMemberId : null;

      if (fId === null || fId === undefined) {
        fId = 0; // Flutter tarafındaki 'Kendim' eşleşmesi
      }

      return {
        ...med,
        familyMemberId: fId
      };
    });

    res.json({ data: mappedData });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
});

// --- 2. İLAÇ EKLE (HESAP BAĞLANTISI TAMİR EDİLDİ) ---
router.post('/', async (req, res) => {
  try {
    const { name, barcode, stockCount, family_member_id, familyMemberId, form, dosage } = req.body;
    
    const user = await getActiveUser(req);
    if (!user) return res.status(404).json({ message: 'Kullanici bulunamadi' });
    
    const rawId = familyMemberId !== undefined ? familyMemberId : family_member_id;
    
    let fId = null;
    if (rawId !== null && rawId !== undefined && rawId !== 0 && rawId !== '0') {
      fId = Number(rawId);
      if (!Number.isInteger(fId) || !await prisma.familyMember.findFirst({
        where: { id: fId, userId: user.id }
      })) return res.sendStatus(404);
    }

    // 1. ADIM: İlacı ana tabloya kaydet
    const medication = await prisma.medication.create({
      data: {
        name: name || '',
        barcode: barcode || null,
        stockCount: parseInt(stockCount) || 0,
        form: form || 'Tablet',
        dosage: dosage || '',
      }
    });

    // 2. ADIM: Ara tablo ilişkisini sadece AKTİF giriş yapan kullanıcıya mühürle
    await prisma.userMedication.create({
      data: {
        userId: user.id,
        medicationId: medication.id,
        familyMemberId: fId 
      }
    });

    res.json({ 
      data: {
        ...medication,
        familyMemberId: fId === null ? 0 : fId
      } 
    });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
});

// --- 3. İLAÇ GÜNCELLE ---
router.put('/:id', async (req, res) => {
  try {
    const { id } = req.params;
    const updateData = {};
    const incomingStock = req.body.stockCount !== undefined ? req.body.stockCount : req.body.stock_count;

    if (incomingStock !== undefined) {
      updateData.stockCount = parseInt(incomingStock);
    }

    const medication = await prisma.medication.update({
      where: { id: parseInt(id), userMedications: { some: { userId: req.userId }, every: { userId: req.userId } } },
      data: updateData
    });
    
    res.json({ data: medication });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
});

// --- 4. GÜVENLİ SİLME ---
router.delete('/:id', async (req, res) => {
  try {
    const medId = parseInt(req.params.id);

    const deleted = await prisma.medication.deleteMany({
      where: { id: medId, userMedications: { some: { userId: req.userId }, every: { userId: req.userId } } }
    });
    if (!deleted.count) return res.sendStatus(404);
    res.json({ message: 'İlaç ve bağlı tüm kayıtlar başarıyla silindi' });
  } catch (error) {

    res.status(500).json({ message: 'Silme işlemi başarısız' });
  }
});

// --- 5. BARKOD SORGULAMA ---
router.get('/barcode/:barcode', async (req, res) => {
  try {
    const { barcode } = req.params;


    const cached = await prisma.medication.findFirst({ where: { barcode, userMedications: { some: { userId: req.userId } } } });
    if (cached) {
      return res.json({ name: cached.name, barcode: cached.barcode, form: cached.form, dosage: cached.dosage, source: 'CACHE' });
    }
    if (process.env.EXTERNAL_LOOKUPS !== 'true' || !/^[0-9-]{4,18}$/.test(barcode))
      return res.sendStatus(404);
    try {
      const fdaRes = await fetch(`https://api.fda.gov/drug/ndc.json?search=package_ndc:${barcode}&limit=1`);
      const fdaData = await fdaRes.json();
      if (fdaData?.results?.length > 0) {
        const item = fdaData.results[0];
        return res.json({ name: item.brand_name || item.generic_name || '', barcode, form: item.dosage_form || '', dosage: item.active_ingredients?.[0]?.strength || '', source: 'US' });
      }
    } catch (_) {}
    return res.status(404).json({ message: 'Ilac bulunamadi' });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// Google Translate Yardımcı Fonksiyonu
async function translateToTurkish(text) {
  if (!text) return null;
  try {
    const safeText = text.substring(0, 1500).replace(/\n/g, ' '); 
    const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=tr&dt=t&q=${encodeURIComponent(safeText)}`;
    const res = await fetch(url);
    const data = await res.json();
    let translatedText = '';
    if (data && data[0]) {
      data[0].forEach(item => {
        if (item[0]) translatedText += item[0];
      });
      return translatedText;
    }
    return text; 
  } catch (error) {

    return text;
  }
}

const turkishDrugMap = {
  'parol': 'acetaminophen',
  'nurofen': 'ibuprofen',
  'aspirin': 'aspirin',
  'augmentin': 'amoxicillin',
  'amoksisilin': 'amoxicillin',
  'amoxicillin': 'amoxicillin',
  'cipro': 'ciprofloxacin',
  'arveles': 'diclofenac',
  'voltaren': 'diclofenac',
  'diklofenak': 'diclofenac',
  'nexium': 'esomeprazole',
  'lansoprazol': 'lansoprazole',
  'omeprazol': 'omeprazole',
  'coraspin': 'aspirin',
  'vermidon': 'acetaminophen',
  'gripin': 'acetaminophen',
  'tylol': 'acetaminophen',
  'metformin': 'metformin',
  'glucophage': 'metformin',
  'beloc': 'metoprolol',
  'norvasc': 'amlodipine',
  'enapril': 'enalapril',
  'zestril': 'lisinopril',
  'lipitor': 'atorvastatin',
  'crestor': 'rosuvastatin',
  'xanax': 'alprazolam',
  'lustral': 'sertraline',
  'paxil': 'paroxetine',
  'prozac': 'fluoxetine',
  'zoloft': 'sertraline',
  'ventolin': 'albuterol',
  'symbicort': 'budesonide',
  'prednol': 'prednisolone',
  'kortizol': 'cortisol',
  'ampisillin': 'ampicillin',
  'penisilin': 'penicillin',
  'eritromisin': 'erythromycin',
  'klaritromisin': 'clarithromycin',
  'azitromisin': 'azithromycin',
  'zithromax': 'azithromycin',
  'ketof': 'ketoprofen',
  'cataflam': 'diclofenac',
  'brufen': 'ibuprofen',
  'majezik': 'flurbiprofen',
  'naprosyn': 'naproxen',
  'sinecod': 'butamirate',
  'alfagrip': 'acetaminophen',
  'tylenol': 'acetaminophen',
  'ibuprofen': 'ibuprofen',
  'naproxen': 'naproxen',
};

router.post('/ai-info', async (req, res) => {
  const name = req.body?.name;
  if (typeof name !== 'string' || !name.trim() || name.length > 120) return res.sendStatus(400);
  if (!process.env.GROQ_API_KEY) return res.sendStatus(503);
  try {
    const form = await require('../services/form').suggestForm(name);
    if (!form) return res.sendStatus(404);
    res.json({ form });
  } catch {
    res.sendStatus(502);
  }
});

router.get('/detail/:name', async (req, res) => {
  try {
    const rawName = req.params.name.toLowerCase().trim();
    const name = turkishDrugMap[rawName] || rawName;

    if (process.env.EXTERNAL_LOOKUPS !== 'true') return res.sendStatus(404);
    const fdaRes = await fetch(`https://api.fda.gov/drug/label.json?search=openfda.generic_name:${encodeURIComponent(name)}&limit=1`);
    const fdaData = await fdaRes.json();
    
    if (!fdaData.results || fdaData.results.length === 0) {
      return res.status(404).json({ message: 'Detay bulunamadi' });
    }

    const r = fdaData.results[0];
    const [activeIngredient, purpose, usage, warnings, dosage, doNotUse, askDoctor, pregnancyWarning] = await Promise.all([
      translateToTurkish(r.active_ingredient?.[0]),
      translateToTurkish(r.purpose?.[0]),
      translateToTurkish(r.indications_and_usage?.[0]),
      translateToTurkish(r.warnings?.[0]),
      translateToTurkish(r.dosage_and_administration?.[0]),
      translateToTurkish(r.do_not_use?.[0]),
      translateToTurkish(r.ask_doctor?.[0]),
      translateToTurkish(r.pregnancy_or_breast_feeding?.[0]),
    ]);
    
    res.json({
      activeIngredient: activeIngredient || null,
      purpose: purpose || null,
      usage: usage || null,
      warnings: warnings || null,
      dosage: dosage || null,
      doNotUse: doNotUse || null,
      askDoctor: askDoctor || null,
      pregnancyWarning: pregnancyWarning || null,
    });
  } catch (error) {
    res.status(500).json({ message: 'Sunucu hatasi' });
  }
});

// İlaç Etkileşim Kontrolü
router.post('/check-interaction', async (req, res) => {
  try {
    const { newMedName, existingMeds } = req.body;
    if (!newMedName || !existingMeds) {
      return res.status(400).json({ message: 'Eksik veri: İlaç isimleri gerekli.' });
    }
    if (process.env.EXTERNAL_LOOKUPS !== 'true') return res.sendStatus(503);
    const result = await checkInteractions(newMedName, existingMeds);
    res.json(result);
  } catch (error) {
    res.status(500).json({ message: 'Etkileşim kontrolü hatası' });
  }
});

module.exports = router;