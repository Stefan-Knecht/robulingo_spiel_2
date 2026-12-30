// One shared lock per origin, including routes without an update menu.
// An exclusive lock is only requested after explicit user interaction.
(()=>{
 if(window.releaseGuard)return;
 const key="app-release-v1",locks=navigator.locks;
 let leave,lease,held=false,requested=false,edited=false;
 function join(){
   if(!locks||held)return;
   lease=locks.request(key,{mode:"shared"},()=>new Promise(resolve=>{
     held=true;
     leave=()=>{held=false;resolve()};
   })).catch(()=>{held=false});
 }
 join();
 addEventListener("pagehide",()=>leave?.());
 addEventListener("pageshow",e=>{if(e.persisted){requested=false;join()}});
 document.addEventListener("input",e=>{
   if(e.target.matches?.("textarea,input:not([type=button],[type=range],[type=checkbox],[type=radio]),[contenteditable]"))edited=true;
 },true);
 const valid=x=>typeof x==="string"&&/^[a-f0-9]{12}$/.test(x);
 function verify(app,actual){
   try{
     const k=key+app,target=sessionStorage.getItem(k);
     if(!target)return "";
     sessionStorage.removeItem(k);
     return target===actual?"installed":"stale";
   }catch{return ""}
 }
 async function apply(app,target,ready){
   if(requested||!valid(target)||!held||!ready()||edited)return "blocked";
   if(!navigator.onLine)return "failed";
   requested=true;
   let committed=false;
   try{
     const daily=app==="DailyWords";
     const path=daily?"/dailywords-release.json":"/api/app-release";
     const res=await fetch(path+"?check="+Date.now(),{cache:"no-store",credentials:"omit",redirect:"error",signal:AbortSignal.timeout(12000)});
     if(!res.ok)return "failed";
     const data=await res.json();
     if(data.build!==target||!Number.isFinite(Date.parse(data.time))||
        (daily?data.app!=="dailywords":data.origin!==location.origin))return "failed";
     if(!held)return "blocked";
     leave();
     await lease;
     return await locks.request(key,{ifAvailable:true},lock=>{
       if(!lock||edited||document.hidden||!ready()||document.querySelector('[aria-busy=true],[data-protect-training-exit=true],dialog[open]'))return "blocked";
       if(!navigator.onLine)return "failed";
       sessionStorage.setItem(key+app,target);
       location.reload();
       committed=true;
       return "starting";
     });
   }catch{return "failed"}
   finally{if(!committed){requested=false;if(!held)join()}}
 }
 window.releaseGuard={apply,verify};
})();
