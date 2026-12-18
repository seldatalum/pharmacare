const express = require('express');
const cors = require('cors');
require('dotenv').config();
const { PrismaClient } = require('@prisma/client');
const auth = require('./middleware/auth');
if (!process.env.DATABASE_URL || (process.env.JWT_SECRET || '').length < 32)
  throw new Error('Set DATABASE_URL and JWT_SECRET (32+ characters) in .env');

const authRoutes = require('./routes/auth');
const medicationRoutes = require('./routes/medications');

const app = express();
const PORT = process.env.PORT || 3000;
const prisma = new PrismaClient();

app.disable('x-powered-by');
app.use('/api', (req,res,next)=>{
  res.set({'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});
  next();
});
app.use(cors());
app.use(express.json());
const throttle=require('./middleware/throttle');
app.post(['/api/v1/auth/login','/api/v1/auth/register','/api/v1/auth/change-password','/api/v1/auth/forgot-password','/api/v1/auth/reset-password'],throttle(25));
app.use("/api/v1/care", auth, require("./routes/care"));
app.use("/api/v1/assistant", auth, require("./routes/assistant"));

app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/medications', auth, medicationRoutes);
const reminderRoutes = require('./routes/reminders');
app.use('/api/v1/reminders', auth, reminderRoutes);
const familyRoutes = require('./routes/family');
app.use('/api/v1/family', auth, familyRoutes);

app.get('/health', (req, res) => {
  res.json({ status: 'OK', message: 'PharmaCare API calisiyor!' });
});

require('./services/reset')(app, prisma);

app.post('/api/v1/auth/change-password', auth, async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;
    if (typeof currentPassword !== 'string' || typeof newPassword !== 'string' ||
        newPassword.length < 8 || Buffer.byteLength(newPassword)>72)
      return res.status(400).json({message:'Yeni şifre en az 8 karakter, en çok 72 bayt olmalı.'});
    const user = await prisma.user.findUnique({ where: { id: req.userId } });
    if (!user) {
      return res.status(404).json({ success: false, message: 'Kullanıcı bulunamadı' });
    }

    // ✅ Mevcut şifreyi doğrula
    const bcrypt = require('bcryptjs');
    const isValid = await bcrypt.compare(currentPassword, user.password);
    if (!isValid) {
      return res.status(400).json({ success: false, message: 'Mevcut şifreniz hatalı!' });
    }

    // ✅ Yeni şifreyi hashle ve kaydet
    const hashedPassword = await bcrypt.hash(newPassword, 12);
    await prisma.user.update({
      where: { id: req.userId },
      data: { password: hashedPassword }
    });

    return res.status(200).json({ success: true, message: 'Şifre güncellendi' });

  } catch (error) {

    return res.status(500).json({ success: false });
  }
});

app.use((err, req, res, next) => {
  res.status(err.code === 'P2025' ? 404 : 500).json({ message: 'İşlem tamamlanamadı.' });
});
if (require.main === module) {
  const host = process.env.HOST || '127.0.0.1';
  app.listen(Number(PORT), host, () => console.log('PharmaCare API ready on port ' + PORT));
}
module.exports = app;
