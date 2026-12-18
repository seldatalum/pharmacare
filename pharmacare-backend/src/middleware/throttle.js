// Per-process counters only. Never retain passwords, emails or invite codes.
module.exports = function throttle(limit, windowMs=60000) {
  const counts=new Map();
  return (req,res,next)=>{
    const now=Date.now(), key=req.userId||req.ip;
    let state=counts.get(key);
    if(!state||state.until<=now) {
      if(counts.size>=4096) {
        for(const [k,v] of counts) if(v.until<=now)counts.delete(k);
        if(counts.size>=4096)return res.sendStatus(429);
      }
      state={used:0,until:now+windowMs};
      counts.set(key,state);
    }
    if(++state.used>limit) {
      res.set('Retry-After',String(Math.ceil((state.until-now)/1000)));
      return res.status(429).json({message:'Çok fazla deneme. Bir dakika sonra tekrar deneyin.'});
    }
    next();
  };
};
