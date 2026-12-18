const jwt = require('jsonwebtoken');

const authMiddleware = (req, res, next) => {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ message: 'Token gerekli' });
  }

  const token = authHeader.split(' ')[1];

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET, {algorithms:['HS256']});
    if (!Number.isSafeInteger(decoded.userId) || decoded.userId < 1 || !decoded.exp)
      return res.status(401).json({message:'Geçersiz oturum'});
    req.userId = decoded.userId;
    next();
  } catch (error) {
    return res.status(401).json({ message: 'Geçersiz token' });
  }
};


module.exports = authMiddleware;
