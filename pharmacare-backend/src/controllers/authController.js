const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const generateToken = (userId) => {
  return jwt.sign({ userId }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  });
};

// Kayıt
const register = async (req, res) => {
  try {
    const { name, email, password, birthDate, gender } = req.body;

    if (typeof name!=='string'||!name.trim()||name.length>100||
        typeof email!=='string'||email.length>254||!/^\S+@[^\s@]+\.[^\s@]+$/.test(email)||
        typeof password!=='string'||password.length<8||Buffer.byteLength(password)>72) {
      return res.status(400).json({ message: 'Ad, geçerli e-posta ve en az 8 karakter (en fazla 72 bayt) şifre gerekli' });
    }

    const existingUser = await prisma.user.findUnique({ where: { email } });
    if (existingUser) {
      return res.status(400).json({ message: 'Bu email zaten kullanılıyor' });
    }

    const hashedPassword = await bcrypt.hash(password, 12);

    const user = await prisma.user.create({
      data: { name, email, password: hashedPassword, birthDate: birthDate ? new Date(birthDate) : null, gender: gender || null },
    });

    const token = generateToken(user.id);

    res.status(201).json({
      token,
      user: { id: user.id, name: user.name, email: user.email, birth_date: user.birthDate, created_at: user.createdAt },
    });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
};

// Giriş
const login = async (req, res) => {
  try {
    const { email, password } = req.body;

    if (typeof email!=='string'||!email||typeof password!=='string'||!password) {
      return res.status(400).json({ message: 'Email ve şifre gerekli' });
    }

    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) {
      return res.status(401).json({ message: 'Email veya şifre hatalı' });
    }

    const isPasswordValid = await bcrypt.compare(password, user.password);
    if (!isPasswordValid) {
      return res.status(401).json({ message: 'Email veya şifre hatalı' });
    }

    const token = generateToken(user.id);

    res.json({
      token,
      user: { id: user.id, name: user.name, email: user.email, birth_date: user.birthDate, created_at: user.createdAt },
    });
  } catch (error) {

    res.status(500).json({ message: 'Sunucu hatası' });
  }
};

module.exports = { register, login };
