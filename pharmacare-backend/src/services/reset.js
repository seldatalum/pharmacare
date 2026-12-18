const { randomInt } = require('node:crypto');
const bcrypt = require('bcryptjs');
const nodemailer = require('nodemailer');

module.exports = function installReset(app, prisma, env = process.env) {
  const pending = new Map();
  const mail = env.SMTP_HOST && env.SMTP_USER && env.SMTP_PASS
    ? nodemailer.createTransport({
        host: env.SMTP_HOST, port: Number(env.SMTP_PORT || 587),
        secure: env.SMTP_PORT === '465', requireTLS: true,
        auth: { user: env.SMTP_USER, pass: env.SMTP_PASS }
      }) : null;
  const accepted = { success: true };
  app.post('/api/v1/auth/forgot-password', async (req, res) => {
    if (!mail) return res.status(503).json({ message: 'E-posta servisi yapılandırılmadı.' });
    const { email } = req.body || {};
    if (typeof email !== 'string' || !/^[^\s@,;<>]+@[^\s@,;<>]+$/.test(email))
      return res.sendStatus(400);
    const user = await prisma.user.findUnique({ where: { email } });
    const now = Date.now();
    for (const [address, entry] of pending) if (entry.until <= now) pending.delete(address);
    if (!user || pending.get(email)?.retry > now) return res.json(accepted);
    const code = 'PHMA-' + randomInt(100000, 1000000);
    const entry = { code, attempts: 5, retry: now + 60000, until: now + 600000 };
    pending.set(email, entry);
    try {
      await mail.sendMail({
        from: env.SMTP_FROM || env.SMTP_USER, to: { address: email },
        subject: 'PharmaCare şifre yenileme',
        text: 'Tek kullanımlık kodunuz ' + code + '. 10 dakika geçerlidir.'
      });
      return res.json(accepted);
    } catch {
      if (pending.get(email) === entry) pending.delete(email);
      res.sendStatus(503);
    }
  });
  app.post('/api/v1/auth/reset-password', async (req, res) => {
    const { email, code, newPassword } = req.body || {};
    const entry = pending.get(email);
    if (!entry || entry.until <= Date.now() || entry.attempts <= 0) return res.sendStatus(400);
    entry.attempts--;
    if (code !== entry.code || typeof newPassword !== 'string' || newPassword.length < 8 || Buffer.byteLength(newPassword)>72)
      return res.sendStatus(400);
    pending.delete(email);
    const password = await bcrypt.hash(newPassword, 12);
    await prisma.user.update({ where: { email }, data: { password } });
    return res.json(accepted);
  });
};
