const router = require('express').Router();
const { PrismaClient } = require('@prisma/client');
const db = new PrismaClient();
const { randomBytes, createHash } = require('node:crypto');
const env = process.env;
const mail = env.SMTP_HOST && env.SMTP_USER && env.SMTP_PASS && require('nodemailer').createTransport({
  host:env.SMTP_HOST,port:Number(env.SMTP_PORT||587),secure:env.SMTP_PORT==='465',requireTLS:true,
  auth:{user:env.SMTP_USER,pass:env.SMTP_PASS}
});
const digest = code => createHash('sha256').update(code).digest('hex');
const validDay = d => typeof d === 'string' && /^\d{4}-\d\d-\d\d$/.test(d) &&
  Number.isFinite(Date.parse(d)) && new Date(d).toISOString().slice(0,10) === d;
const today = () => new Date(Date.now()+10800000).toISOString().slice(0,10);
const integer=(n,a,b)=>Number.isInteger(n)&&n>=a&&n<=b;
const familyOk = async (id,userId)=>id==null || (integer(id,1,2147483647) && await db.familyMember.findFirst({where:{id,userId}}));
const bad=(res,msg='Bilgileri kontrol edin.')=>res.status(400).json({message:msg});
const owns=(userId)=>({userMedications:{some:{userId},every:{userId}}});
const info={id:true,name:true};
router.get('/state', async(req,res)=>{
 const userId=req.userId;
 const shared=Number(req.query.link||0);
 if(req.query.link!==undefined && !integer(shared,1,2147483647))return bad(res);
 let owner=userId,scope={};
 if(shared){
   const access=await db.careLink.findFirst({where:{id:shared,viewerId:userId,approved:true}});
   if(!access)return res.sendStatus(403);
   owner=access.ownerId;
   scope={familyMemberId:access.familyId};
 }
 const [members,items,links]=await Promise.all([
   shared?[]:db.familyMember.findMany({where:{userId},select:{...info,relation:true},orderBy:{id:'asc'}}),
   db.userMedication.findMany({where:{userId:owner,...scope},include:{
     medication:true,reminders:{include:{doseLogs:{select:{status:true,day:true,loggedAt:true,snoozeUntil:true,amount:true},orderBy:{loggedAt:'desc'}}},orderBy:{time:'asc'}}},orderBy:{id:'desc'}}),
   shared?[]:db.careLink.findMany({where:{AND:[
     {OR:[{ownerId:userId},{viewerId:userId}]},
     {OR:[{approved:true},{expires:{gt:new Date()}}]}
   ]},orderBy:{id:'desc'},
     select:{id:true,ownerId:true,viewerId:true,approved:true,expires:true,alerts:true,familyId:true,
       owner:{select:info},viewer:{select:{...info,email:true}},family:{select:info}}})
 ]);
 const meds=items.map(({medication:m,reminders,familyMemberId})=>({
    ...(shared?{id:m.id,name:m.name,form:m.form,dosage:m.dosage,stockCount:m.stockCount,stockThreshold:m.stockThreshold}:m),
    profile:familyMemberId||0,reminders
 }));
 res.set('Cache-Control','no-store').json({members,meds,links:links.map(l=>l.approved||l.ownerId===userId?l:
   {...l,family:null,familyId:null,owner:{id:l.ownerId,name:'Davet'}}),mail:!!mail,ai:!!env.GROQ_API_KEY});
});
router.post('/invite',require('../middleware/throttle')(6),async(req,res)=>{
 const familyId=req.body?.profile===0?null:req.body?.profile,ownerId=req.userId;
 if(familyId===undefined)return bad(res);
 if(!await familyOk(familyId,ownerId))return bad(res);
 const code=randomBytes(8).toString('hex').toUpperCase();
 await db.careLink.deleteMany({where:{ownerId,approved:false,OR:[{familyId,viewerId:null},{expires:{lte:new Date()}}]}});
 await db.careLink.create({data:{ownerId,familyId,invite:digest(code),expires:new Date(Date.now()+900000)}});
 res.json({code});
});
router.post('/join',require('../middleware/throttle')(12),async(req,res)=>{
 if(typeof req.body?.code!=='string')return bad(res);
 const code=req.body.code.replace(/[\s-]/g,'').toUpperCase();
 if(!/^[A-F0-9]{16}$/.test(code))return bad(res,'Davet kodunu kontrol edin.');
 const invite=digest(code), viewerId=req.userId;
 const r=await db.$transaction(async tx=>{
   const link=await tx.careLink.findUnique({where:{invite}});
   if(!link || link.ownerId===viewerId)return {count:0};
   // Serialize simultaneous attempts by this viewer, including different codes.
   await tx.$queryRaw`SELECT id FROM "User" WHERE id=${viewerId} FOR UPDATE`;
   const now=new Date();
   const duplicate=await tx.careLink.findFirst({where:{
     viewerId,ownerId:link.ownerId,familyId:link.familyId,
     OR:[{approved:true},{expires:{gt:now}}]
   }});
   if(duplicate)return {count:0};
   return tx.careLink.updateMany({where:{invite,expires:{gt:now},viewerId:null,approved:false},
     data:{viewerId,invite:null}});
 });
 if(!r.count)return bad(res,'Davet geçersiz, kullanılmış veya süresi dolmuş.');
 res.json({ok:true});
});
router.patch('/links/:id',async(req,res)=>{
 const id=Number(req.params.id);
 if(!integer(id,1,2147483647))return bad(res);
 const r=await db.careLink.updateMany({where:{id,ownerId:req.userId,viewerId:{not:null},OR:[{approved:true},{expires:{gt:new Date()}}]},
 data:{approved:true,alerts:req.body?.alerts===true}});
 if(!r.count)return res.sendStatus(404);
 res.json({ok:true});
});
router.delete('/links/:id',async(req,res)=>{
 const id=Number(req.params.id);
 if(!integer(id,1,2147483647))return bad(res);
 const r=await db.careLink.deleteMany({where:{id,OR:[{ownerId:req.userId},{viewerId:req.userId}]}});
 if(!r.count)return res.sendStatus(404);
 res.json({ok:true});
});
router.post('/profile',async(req,res)=>{
 const name=String(req.body.name||'').trim();
 if(!name||name.length>70)return bad(res);
 res.json(await db.user.update({where:{id:req.userId},data:{name},select:info}));
});
router.post('/medicine',async(req,res)=>{
 const {id,profile,name,form,dosage,stockCount,stockThreshold,barcode,category,expiryDate,refill}=req.body;
 if(typeof name!=='string'||!name.trim()||name.length>150||!integer(stockCount,0,999999)||!integer(stockThreshold,0,999999)
   ||(expiryDate&&!validDay(expiryDate))||![form,dosage,category,barcode].every(x=>typeof x==='string'&&x.length<=150))return bad(res);
 const data={name:name.trim(),form,dosage,stockCount,stockThreshold,barcode,category,expiryDate:expiryDate?new Date(expiryDate):null,refill:refill===true};
 const userId=req.userId;
 if(id!=null){
  if(!integer(id,1,2147483647))return bad(res);
  if(!integer(req.body.previousStock,0,999999))return bad(res);
  const result=await db.medication.updateMany({where:{id,...owns(userId),stockCount:req.body.previousStock},data});
  if(!result.count)return res.status(409).json({message:'Stok değişti. Listeyi yenileyin.'});
  return res.json({id});
 }
 if(!await familyOk(profile||null,userId))return res.sendStatus(403);
 const row=await db.medication.create({data:{...data,userMedications:{create:{userId,familyMemberId:profile||null}}}});
 res.json({id:row.id});
});
router.post('/plan',async(req,res)=>{
 const {medicationId,times,daysOfWeek,startDay,intervalDays,dosageAmount,repeatAfter}=req.body;
 if(!Array.isArray(times)||!times.length||times.length>24||times.some(t=>typeof t!=='string'||!/^([01]\d|2[0-3]):[0-5]\d$/.test(t))||
 !Array.isArray(daysOfWeek)||!daysOfWeek.length||daysOfWeek.some(d=>!integer(d,1,7))||!validDay(startDay)||!integer(intervalDays,1,365)||
 !integer(dosageAmount,1,999)||![0,5,10,15,30].includes(repeatAfter)||!integer(medicationId,1,2147483647))return bad(res);
 const link=await db.userMedication.findFirst({where:{medicationId,userId:req.userId}});
 if(!link)return res.sendStatus(404);
 const result=await db.$transaction(async tx=>{
   await tx.$queryRaw`SELECT id FROM "UserMedication" WHERE id=${link.id} FOR UPDATE`;
   if(await tx.reminder.count({where:{userMedId:link.id,isActive:true,time:{in:times},daysOfWeek:{hasSome:daysOfWeek}}}))return null;
   return tx.reminder.createManyAndReturn({select:{id:true},data:[...new Set(times)].map(time=>({userMedId:link.id,time,daysOfWeek,startDay,intervalDays,dosageAmount,repeatAfter}))});
 });
 if(!result)return bad(res,'Aynı saat için etkin plan var. Önce mevcut planı durdurun.');
 res.json({count:result.length,reminderIds:result.map(r=>r.id)});
});
router.post('/stop/:id',async(req,res)=>{
 const r=await db.reminder.updateMany({where:{id:Number(req.params.id),userMed:{userId:req.userId},isActive:true},
 data:{endDay:today(),isActive:false}});
 if(!r.count)return res.sendStatus(404);
 res.json({ok:true});
});
async function notify(userId,familyId){
 if(!mail)return;
 const links=await db.careLink.findMany({where:{ownerId:userId,familyId,approved:true,alerts:true},include:{viewer:{select:{email:true}}}});
 for(const link of links){
 const address=link.viewer?.email;
 if(!address||!/^[^\s@,;<>]+@[^\s@,;<>]+$/.test(address))continue;
 await mail.sendMail({from:env.SMTP_FROM||env.SMTP_USER,to:{address},subject:'PharmaCare • Paylaşım güncellendi',
 text:'Takip ettiğiniz profilde yeni bir kayıt var. Ayrıntıları uygulamada görebilirsiniz.'}).catch(()=>console.warn('E-posta iletilemedi.'));
 }
}
async function log(req,res){
 const id=Number(req.params.id),userId=req.userId;
 const {status,day=today(),minutes}=req.body;
 if(!['taken','skipped','snoozed'].includes(status)||!validDay(day)||day>today()||
 (status==='snoozed'&&![5,10,15,30].includes(minutes)))return bad(res);
 const result=await db.$transaction(async tx=>{
   await tx.$queryRaw`SELECT id FROM "Reminder" WHERE id=${id} FOR UPDATE`;
   const r=await tx.reminder.findFirst({where:{id,userMed:{userId}},include:{userMed:true}});
   if(!r)return null;
   const midnight=Date.parse(day)-10800000;
   const previous=await tx.doseLog.findUnique({where:{reminderId_day:{reminderId:id,day}}}) || await tx.doseLog.findFirst({where:{reminderId:id,day:null,loggedAt:{gte:new Date(midnight),lt:new Date(midnight+86400000)}},orderBy:{loggedAt:"desc"}});
   if(previous&&previous.status!=='snoozed')return {log:previous,duplicate:true};
   const start=r.startDay||new Date(r.createdAt.getTime()+10800000).toISOString().slice(0,10);
   const offset=(Date.parse(day)-Date.parse(start))/86400000;
   if(!r.isActive||offset<0||offset%r.intervalDays||!r.daysOfWeek.includes(new Date(day).getUTCDay()||7))return {invalid:true};
   const data={status,day,amount:r.dosageAmount,loggedAt:new Date(),snoozeUntil:status==='snoozed'?new Date(Date.now()+minutes*60000):null};
   const log=previous?await tx.doseLog.update({where:{id:previous.id},data}):await tx.doseLog.create({data:{...data,reminderId:id}});
   if(status==='taken')await tx.$executeRaw`UPDATE "Medication" SET "stockCount"=GREATEST(0,"stockCount"-${r.dosageAmount}::int) WHERE id=${r.userMed.medicationId}`;
   return {log,familyId:r.userMed.familyMemberId};
 });
 if(!result)return res.sendStatus(404);
 if(result.invalid)return bad(res,'Bu güne ait etkin bir plan yok.');
 if(!result.duplicate&&status!=='snoozed')notify(userId,result.familyId).catch(()=>{});
 res.json({data:result.log,duplicate:!!result.duplicate});
}
router.post('/dose/:id',log);
router.logDose=log;
module.exports=router;
