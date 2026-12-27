'use strict';
// Local by default. --share-rc explicitly deploys a seven-day Firebase preview. All build output stays outside the original checkout.
const fs=require('node:fs'), path=require('node:path'), os=require('node:os');
const {spawnSync}=require('node:child_process');
const {createHash}=require('node:crypto');
const root=path.resolve(__dirname,'..'), home=os.homedir();
const share=process.argv[2]==='--share-rc';
const base=path.resolve(process.argv[share?3:2]||'D:/Proyectos/NutriRC');
const sdk=path.join(base,'flutter-3.50.3'), revision='493b58a7f990b9f69491a0116208c713946ece77';
const env={...process.env};
function check(ok,msg){if(!ok)throw Error(msg)}
function run(cwd,cmd,args,read=false){
 const r=spawnSync(cmd,args,{cwd,env,encoding:'utf8',stdio:read?['ignore','pipe','inherit']:'inherit'});
 if(r.error) throw r.error;
 check(r.status===0,'Fallo '+cmd+' '+args.join(' '));
 return read?r.stdout.trim():'';
}
const json=f=>JSON.parse(fs.readFileSync(f,'utf8'));
const hash=f=>createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const region=path.join(home,'Nutri-Catalogo-Privado','regional.json');
const defines=path.join(home,'Nutri-Dodo-LIVE','dart-defines-pending.json');
function validate(data,regional){
 check(hash(path.join(data,'nutrikuaa_foods.db'))==='a070cead5371f765a0d8718c84b3956b7d543517c0f633f8b620fb9686eeb0bf','Revisar USDA');
 check(hash(regional)==='d5d20f20ca00cdb438c7a3164a1dabf8da33754605d5c27ff12ea30b49304f4f'&&json(regional).length===4399,'Revisar catalogo regional');
}
function publishPreview(work){
 const folder=path.join(work,'build/web');
 const read=file=>fs.readFileSync(path.join(folder,file),'utf8');
 const worker=read('nutri_offline_worker.js');
 for(const file of ['assets/assets/data/regional.json','assets/assets/data/nutrikuaa_foods.db','main.dart.js']){
   check(worker.includes(hash(path.join(folder,file))),'Revisar cache offline: '+file);
 }
 const config=json(path.join(work,'firebase.json')).hosting;
 check(config.public==='build/web'&&config.target==='nutri','Destino incorrecto');
 check(config.headers.some(rule=>rule.headers.some(h=>h.key==='Content-Security-Policy')),'Falta CSP');
 delete config.target;
 config.site='nutrikuaa-nutri';
 config.ignore.push('**/*.map','**/*.pem','**/*.nutrikuaa','**/*.env*','**/*.log');
 config.headers.push({source:'**',headers:[{key:'X-Robots-Tag',value:'noindex, nofollow'}]});
 const stage=fs.mkdtempSync(path.join(path.dirname(work),'canal-'));
 fs.mkdirSync(path.join(stage,'build'));
 fs.cpSync(folder,path.join(stage,'build/web'),{recursive:true});
 fs.writeFileSync(path.join(stage,'firebase.json'),JSON.stringify({hosting:config}));
 console.log('Vista previa publica por 7 dias, catalogo incluido. Solo pacientes ficticios.');
 const args=['-y','firebase-tools@latest','hosting:channel:deploy','nutri-rc','--expires','7d','--project','nutrikuaa-nutri','--no-authorized-domains'];
 if(process.platform==='win32')run(stage,'cmd.exe',['/d','/c','npx.cmd',...args]);
 else run(stage,'npx',args);
}
function main(){
 check(!/[\s&|<>^%!"]/.test(base)&&!base.toLowerCase().startsWith(root.toLowerCase()),'Usar una ruta separada sin espacios');
 validate(path.join(root,'assets/data'),region);
 const cfg=json(defines), expected=json(path.join(root,'config/dodo_live_pending.json'));
 const key=cfg.NUTRI_LICENSE_PUBLIC_KEY_BASE64;
 check(typeof key==='string'&&Buffer.from(key,'base64').length===32,'Clave publica incorrecta');
 check(cfg.NUTRI_ALLOW_LIVE_DODO==='false'&&cfg.NUTRI_PRODUCTION==='false'&&cfg.NUTRI_PREMIUM_PREVIEW==='false','Se requiere modo prueba');
 check(Object.keys(cfg).length===Object.keys(expected).length&&Object.keys(expected).every(k=>k==='NUTRI_LICENSE_PUBLIC_KEY_BASE64'||cfg[k]===expected[k]),'Configuracion inesperada');
 const py=[['py','-3'],['python'],['python3']].find(([cmd,...a])=>spawnSync(cmd,[...a,'-c','import sys;sys.exit(sys.version_info < (3,9))']).status===0);
 check(py,'Falta Python 3.9 o superior');
 const git=(cwd,...a)=>run(cwd,'git',a,true);
 check(git(root,'branch','--show-current')==='codex/nutri-dodo-test-20261226','Rama incorrecta');
 fs.mkdirSync(base,{recursive:true});
 if(!fs.existsSync(sdk)){
   console.log('Descargando Flutter aislado...');
   const tmp=fs.mkdtempSync(path.join(base,'sdk-'));
   run(tmp,'curl.exe',['--fail','--location','--retry','2','-o','flutter.zip','https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.3-stable.zip']);
   const archive=path.join(tmp,'flutter.zip');
   const h=createHash('sha256'), fd=fs.openSync(archive,'r'), buf=Buffer.alloc(1048576);
   try{let n;while((n=fs.readSync(fd,buf,0,buf.length,null))>0)h.update(buf.subarray(0,n));}finally{fs.closeSync(fd)}
   check(h.digest('hex')==='83e0f5179acbef95a2f01db609753820296834fb7b4e15907a425726fb9963b3','Descarga no verificada');
   run(tmp,'tar.exe',['-xf','flutter.zip']);
   fs.renameSync(path.join(tmp,'flutter'),sdk);
   fs.unlinkSync(archive);
 }
 check(git(sdk,'rev-parse','HEAD')===revision&&!git(sdk,'status','--porcelain','--untracked-files=no'),'Revisar SDK aislado');
 const bin=path.join(sdk,'bin');
 env.PATH=bin+path.delimiter+process.env.PATH;
 env.FLUTTER_ROOT=sdk;
 const work=fs.mkdtempSync(path.join(base,'rc-'));
 console.log('Copia de prueba:',work);
 const zip=path.join(work,'codigo.zip');
 run(root,'git',['archive','--format=zip','-o',zip,'HEAD']);
 const python=(...a)=>run(work,py[0],[...py.slice(1),...a]);
 python('-m','zipfile','-e',zip,'.');
 fs.unlinkSync(zip);
 const data=path.join(work,'assets/data');
 check(json(path.join(data,'regional.json')).length===0,'Catalogo base inesperado');
 fs.copyFileSync(region,path.join(data,'regional.json'));
 fs.writeFileSync(path.join(work,'rc.json'),JSON.stringify(cfg));
 const tool=(name,args)=>process.platform==='win32'
   ?run(work,'cmd.exe',['/d','/c',path.join(bin,name+'.bat'),...args])
   :run(work,path.join(bin,name),args);
 const flutter=(...a)=>tool('flutter',a);
 flutter('--version');
 flutter('pub','get','--enforce-lockfile');
 flutter('analyze','--no-fatal-infos','--no-fatal-warnings');
 flutter('test');
 tool('dart',['run','tools/setup_sqlite_web.dart']);
 flutter('build','web','--release','--pwa-strategy=none','--no-web-resources-cdn','--dart-define-from-file=rc.json');
 python('tools/build_web_pwa.py');
 const out=path.join(work,'build/web/assets/assets/data');
 validate(out,path.join(out,'regional.json'));
 console.log('USDA y 4399 registros regionales verificados en la compilacion. Solo datos ficticios. Ctrl+C para salir.');
 if(share) return publishPreview(work);
 python('tools/serve_web_qa.py','--preview');
}
try{main()}catch(e){console.error(e.message);process.exitCode=1}
