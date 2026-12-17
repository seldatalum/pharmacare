const test=require('node:test');
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
test('Concurrent dose, stock, scope, consent, revocation and schedule', {skip:!process.env.TEST_DATABASE_URL},async t=>{
  Object.assign(process.env,{DATABASE_URL:process.env.TEST_DATABASE_URL,JWT_SECRET:randomUUID(),SMTP_HOST:'',GROQ_API_KEY:''});
  const server=require('../src/index').listen(0,'127.0.0.1');
  await require('node:events').once(server,'listening');
  const tokens=[];
  async function api(key,path,body,method=body?'POST':'GET',status=200){
    const r=await fetch('http://127.0.0.1:'+server.address().port+'/api/v1/'+path,{
      method,headers:{Authorization:'Bearer '+key,'Content-Type':'application/json'},body:body?JSON.stringify(body):undefined});
    assert.equal(r.status,status,path+' '+await r.clone().text());
    return r.headers.get('content-type')?.includes('json')?r.json():null;
  }
  t.after(async()=>{try{for(const k of tokens)await api(k,'auth/delete-account',null,'DELETE');}finally{server.close();}});
  for(let i=0;i<3;i++)tokens.push((await api('', 'auth/register',{name:'Test',email:randomUUID()+'@example.invalid',password:randomUUID()},'POST',201)).token);
  const [a,b,c]=tokens;
  const day=new Date(Date.now()+10800000).toISOString().slice(0,10);
  const profile=(await api(a,'family',{name:'P',relation:'Demo'})).data.id;
  const med={name:'Test',form:'Jel',category:'Test',stockCount:3,stockThreshold:1,dosage:'',barcode:'',expiryDate:day};
  await api(a,'care/medicine',med);
  const medicationId=(await api(a,'care/medicine',{...med,profile})).id;
  const plan={medicationId,times:['08:00','20:00'],daysOfWeek:[1,2,3,4,5,6,7],intervalDays:2,startDay:day,repeatAfter:10,dosageAmount:2};
  await api(b,'care/plan',plan,'POST',404);
  await api(a,'care/plan',plan);
  await api(a,'care/plan',plan,'POST',400);
  const [x,y]=(await api(a,'care/state')).meds[0].reminders;
  await api(b,'care/dose/'+x.id,{day,status:'taken'},'POST',404);
  await api(a,'care/dose/'+x.id,{day,status:'snoozed',minutes:5});
  const records=await Promise.all([1,2,3].map(()=>api(a,'care/dose/'+x.id,{day,status:'taken'})));
  assert.equal(records.filter(x=>!x.duplicate).length,1);
  await api(a,'care/dose/'+y.id,{day,status:'skipped'});
  const item=(await api(a,'care/state')).meds[0];
  assert.equal(item.stockCount,1);assert.equal(item.reminders[0].doseLogs.length,1);
  const invite=await api(a,'care/invite',{profile});
  await api(b,'care/join',invite);
  await api(c,'care/join',invite,'POST',400);
  const id=(await api(b,'care/state')).links[0].id;
  const path='care/state?link='+id;
  await api(b,path,null,'GET',403);
  await api(b,'care/links/'+id,{alerts:true},'PATCH',404);
  await api(a,'care/links/'+id,{alerts:true},'PATCH');
  assert.equal((await api(b,path)).meds.length,1);
  await api(c,path,null,'GET',403);
  await api(a,'care/links/'+id,null,'DELETE');
  await api(b,path,null,'GET',403);
});
