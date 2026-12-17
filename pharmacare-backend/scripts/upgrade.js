// Run only on a backed-up v1 installation. Never use reset or db push here.
require('dotenv').config({quiet:true});
const {spawnSync}=require('node:child_process');
const path=require('node:path');
const {Client}=require('pg');
const prisma=path.resolve('node_modules/.bin/prisma');
const url=process.env.DATABASE_URL;
if(!url||!['public',null].includes(new URL(url).searchParams.get('schema')))throw Error('DATABASE_URL public şeması gerekli.');
function run(args,allowDiff=false){
 const p=spawnSync(prisma,args,{stdio:'inherit',env:{...process.env,CHECKPOINT_DISABLE:'1'}});
 if(p.status!==0&&!(allowDiff&&p.status===2))throw Error('Prisma kontrolü başarısız.');
 return p.status;
}
function compare(model){
 return run(['migrate','diff','--from-schema-datasource','prisma/schema.prisma','--to-schema-datamodel',model,'--exit-code'],true);
}
async function main(){
 const pg=new Client({connectionString:url});
 await pg.connect();
 let history;
 try{history=(await pg.query("SELECT to_regclass('public._prisma_migrations') AS hist")).rows[0].hist;}finally{await pg.end();}
 if(compare('prisma/schema.prisma')!==0){
  if(compare('scripts/v1.prisma')!==0)throw Error('Şema v1 ile eşleşmiyor. Veritabanı değiştirilmedi.');
  if(!history){
   for (const name of ['20260310225721_init','20260311003909_add_birthdate_gender','20261217000000_ownership']) run(['migrate','resolve','--applied',name]);
  }
  run(['migrate','deploy']);
 }
 if(compare('prisma/schema.prisma')!==0)throw Error('Son şema denetimi başarısız.');
 run(['generate']);
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
