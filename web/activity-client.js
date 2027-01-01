;(()=>{
 if(typeof window==='undefined'||typeof document==='undefined'||typeof location==='undefined'||typeof navigator==='undefined'||window.__pmReady||navigator.globalPrivacyControl||navigator.doNotTrack==='1')return;
 const {hostname:h,pathname:path}=location;
 if(/^\/(monitor|admin|dashboard|login|api|auth|professional|clinician)(\/|$)/.test(path)||new URLSearchParams(location.search).get('bereich')==='fachperson')return;
 const flutter=h==='dailywords-635c5.web.app';
 const scope=h==='whalespotting.birdspotting.eu'?'whale':h==='birdspotting.eu'?'bird':flutter||h.endsWith('dailywords-project.org')&&!h.startsWith('fishspotting.')?'words':h.endsWith('cogtest.eu')||h.startsWith('kognition.')||/^\/(kognition|screening|saturn)(\/|$)/.test(path)?'cog':'fish';
 const key='pm:v1:'+scope,endpoint=(flutter?'https://www.dailywords-project.org':'')+'/api/activity-v1';
 const visible=()=>document.visibilityState==='visible'&&!document.prerendering;
 const id=()=>crypto.randomUUID(),ttl=72*3600000;
 let ready=false,busy=false,chain=Promise.resolve(),retry,delay=3000;
 window.__pmReady=true;
 function serial(fn){
  chain=chain.then(()=>navigator.locks?navigator.locks.request(key,fn):fn()).catch(()=>{});
 }
 function flush(){
  if(busy||!navigator.onLine)return;
  busy=true;let failed=false;
  (async()=>{
   for(const k of Object.keys(localStorage).filter(k=>k.startsWith(key+':q:'))){
    const body=localStorage.getItem(k);
    if(!body)continue;
    if(Date.now()-JSON.parse(body).a<ttl){
     const result=await fetch(endpoint,{method:'POST',body,keepalive:true,referrerPolicy:'no-referrer',signal:AbortSignal.timeout(10000)});
     if(!result.ok&&![400,403,413].includes(result.status))throw Error();
    }
    localStorage.removeItem(k);
   }
   delay=3000;
  })().catch(()=>{failed=true;delay=Math.min(300000,delay*2)}).finally(()=>{
   busy=false;clearTimeout(retry);
   if(Object.keys(localStorage).some(k=>k.startsWith(key+':q:')))retry=setTimeout(flush,failed?delay:20);
  });
 }
 function mark(stage){
  if(!ready||!visible()||/^\/(monitor|admin|dashboard|login|api|auth|professional|clinician)(\/|$)/.test(location.pathname))return;
  const now=Date.now();
  serial(()=>{
   let info=JSON.parse(localStorage.getItem(key)||'null');
   if(!info||now-info.last>=1800000||now-info.a>=ttl-60000)info={s:id(),a:now,offline:!navigator.onLine,last:now,stage:0};
   if(stage>1)info.last=now;
   if(stage>info.stage||stage===3){
    const {s,a,offline}=info,e=stage===3?id():undefined;
    localStorage.setItem(key+':q:'+(e||s+stage),JSON.stringify({s,a,offline,scope,stage,e}));
    info.stage=stage;
   }
   localStorage.setItem(key,JSON.stringify(info));
   flush();
  });
 }
 function init(){ready=true;mark(1)}
 if(flutter)window.addEventListener('flutter-first-frame',init,{once:true});
 else if(document.readyState==='complete')init();else window.addEventListener('load',init,{once:true});
 document.addEventListener('visibilitychange',()=>mark(1));
 window.addEventListener('pageshow',()=>mark(1));
 window.addEventListener('online',flush);
 window.addEventListener('pm:complete',()=>mark(3));
 window.pmComplete=()=>mark(3);
 document.addEventListener('click',ev=>{
  if(!ev.isTrusted||!(ev.target instanceof Element))return;
  const el=ev.target.closest('button,a,select,[role=button],input[type=submit],flutter-view,[data-pm-action]');
  if(!el||el.closest('header nav,[data-pm-ignore],form[action*=login]')||/login|anmeld|abmeld|cookie|datenschutz|impressum|passwort|einloggen|registrier|sign in/i.test(el.id+' '+el.className+' '+el.textContent.slice(0,100)))return;
  if(scope==='words'&&!flutter&&!el.href?.includes('dailywords-635c5.web.app'))return;
  mark(2);
 },true);
 document.addEventListener('change',ev=>{if(ev.isTrusted&&ev.target.matches('select')&&['bird','whale'].includes(scope))mark(2)},true);
})();
