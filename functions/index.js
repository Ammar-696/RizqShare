const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {onSchedule}=require('firebase-functions/v2/scheduler');
const {onDocumentCreated}=require('firebase-functions/v2/firestore');
const {initializeApp}=require('firebase-admin/app');
const {getFirestore}=require('firebase-admin/firestore');
const {getMessaging}=require('firebase-admin/messaging');
const {randomInt}=require('node:crypto');
initializeApp();
const db=getFirestore(), users=db.collection('users'), foods=db.collection('foods');
function check(ok,msg='Invalid request'){
 if(!ok) throw new HttpsError('failed-precondition',msg);
}
function str(s,max=100,min=1){
 check(typeof s==='string'&&s.trim().length>=min&&s.length<=max);
 return s.trim();
}
function point(p){
 check(Number.isFinite(p.lat)&&Math.abs(p.lat)<=90&&Number.isFinite(p.lng)&&Math.abs(p.lng)<=180);
 return {lat:p.lat,lng:p.lng};
}
async function alertUser(id,title){
 const token=(await users.doc(id).get()).get('token');
 if(token) await getMessaging().send({token,notification:{title}}).catch(e=>console.warn(e.code));
}
exports.operate=onCall(async request=>{
 if(!request.auth)throw new HttpsError('unauthenticated','Sign in first');
 const uid=request.auth.uid,me=users.doc(uid),d=request.data,a=d.action;
 const user=(await me.get()).data();
 if(a==='register'){
 check(!user&&['Member','Recipient','Donor'].includes(d.role));
 await me.create({role:'Member',name:str(d.name)});return true;
 }
 check(user,'Profile required');
 const member=['Member','Recipient','Donor'].includes(user.role);
 const admin=user.role==='Admin';
 if(a==='token'){await me.update({token:str(d.token,4096,0)});return true;}
 if(a==='profile'){
 const fields=d.lat!=null?point(d):{name:str(d.name),address:str(d.address,100,0),phone:str(d.phone,100,0)};
 await me.update(fields);return true;
 }
 if(a==='feedback'){
 await db.collection('feedback').add({uid,text:str(d.text,400),created:Date.now()});return true;
 }
 if(admin&&a==='review'){
 const people=(await users.where('role','in',['Member','Donor','Recipient']).get()).docs.map(doc=>({id:doc.id,name:doc.get('name'),phone:doc.get('phone')||'',verified:!!doc.get('verified')}));
 const notes=(await db.collection('feedback').orderBy('created','desc').limit(50).get()).docs.map(doc=>doc.data());
 return {people,notes};
 }
 if(d.id!=null)check(/^[a-zA-Z0-9_-]+$/.test(str(d.id)));
 if(admin&&a==='verify'){await users.doc(d.id).update({verified:true});return true;}
 if(a==='geocode'){
 check(member);
 const q=new URLSearchParams({address:str(d.address),key:process.env.GEOCODING_KEY});
 const result=await (await fetch('https://maps.googleapis.com/maps/api/geocode/json?'+q)).json();
 check(result.status==='OK','Address unavailable. Try GPS or a more specific address.');
 return point(result.results[0].geometry.location);
 }
 const ref=d.id?foods.doc(d.id):foods.doc(),secret=db.collection('pins').doc(ref.id);
 const result=await db.runTransaction(async tx=>{
 const f=(await tx.get(ref)).data(),now=Date.now();
 const active=f&&f.end>now;
 if(a==='save'){
 check(member&&(!d.id||(active&&f.owner===uid&&f.status==='Available')),'Listing cannot be changed');
 const x=d.fields;
 check(Number.isInteger(x.count)&&x.count>0&&x.count<=9999);
 check(Number.isSafeInteger(x.end)&&x.end>now&&x.end<=now+7*3600000,'Check your deadline and phone clock');
 check(['Meals','Bakery','Produce','Packaged'].includes(x.category)&&Array.isArray(x.tags)&&x.tags.length<=5);
 const fields={...point(x),name:str(x.name),description:str(x.description,400),address:str(x.address),category:x.category,tags:x.tags.map(t=>str(t,30)),end:x.end,count:x.count};
 if(x.photo){
 const url=new URL(str(x.photo,2048));
 check(url.origin==='https://firebasestorage.googleapis.com'&&decodeURIComponent(url.pathname).includes('/o/photos/'+uid+'/'));
 fields.photo=x.photo;
 }
 if(f)tx.update(ref,{...fields,reminded:f.end===x.end?!!f.reminded:false});
 else tx.create(ref,{...fields,id:ref.id,created:now,owner:uid,status:'Available'});
 return true;
 }
 check(f,'Donation missing');
 if(a==='delete'){
 check(admin||(f.owner===uid&&(f.status==='Available'||(!active&&f.status==='Claimed'))));
 tx.delete(ref);tx.delete(secret);return true;
 }
 check(active,'Pickup deadline passed');
 if(a==='claim'){
 check(member&&f.owner!==uid&&f.status==='Available','Already reserved');
 const pin=String(randomInt(1000,10000));
 tx.create(secret,{pin,attempts:0,contacts:{}});
 tx.update(ref,{reservedAt:now,recipient:uid,status:'Claimed'});return pin;
 }
 check(f.status==='Claimed');
 const code=(await tx.get(secret)).data();
 if(a==='cancel'){
 check(uid===f.recipient);
 tx.update(ref,{recipient:null,reservedAt:null,status:'Available'});
 tx.delete(secret);return true;
 }
 if(a==='contact'){
 check((uid===f.owner||uid===f.recipient)&&f.reservedAt===d.reservedAt);
 const contacts=code.contacts||{};
 if(d.phone!=null){
 check(typeof d.phone==='string'&&/^[+]?[0-9]{7,15}$/.test(d.phone));
 tx.update(secret,{contacts:{...contacts,[uid]:d.phone}});return d.phone;
 }
 return contacts[uid===f.owner?f.recipient:f.owner]||'unshared';
 }
 if(a==='pin'&&uid===f.recipient)return code.pin;
 check(a==='complete'&&uid===f.owner);
 check(!code.lockUntil||code.lockUntil<=now,'Wait five minutes before retrying');
 if(d.pin!==code.pin){
 const n=code.attempts+1;
 tx.update(secret,{attempts:n%5,lockUntil:n%5===0?now+300000:0});return false;
 }
 tx.update(ref,{status:'Completed',completed:now});tx.delete(secret);return true;
 });
 check(result,'Incorrect PIN');
 if(a==='claim')await alertUser((await ref.get()).get('owner'),'Your donation was claimed').catch(()=>{});
 return result;
});
exports.nearby=onDocumentCreated('foods/{id}',async event=>{
 const f=event.data.data();
 const docs=(await users.where('role','in',['Member','Donor','Recipient']).get()).docs;
 for(const doc of docs){
 const u=doc.data();
 if(doc.id===f.owner||u.lat==null||!u.token)continue;
 const rad=Math.PI/180;
 const h=Math.sin((f.lat-u.lat)*rad/2)**2+Math.cos(f.lat*rad)*Math.cos(u.lat*rad)*Math.sin((f.lng-u.lng)*rad/2)**2;
 if(12742*Math.asin(Math.sqrt(h))<=10)await alertUser(doc.id,'Nearby donation: '+f.name);
 }
});
exports.reminders=onSchedule('every 1 minutes',async()=>{
 const now=Date.now();
 const rows=await foods.where('end','>',now).where('end','<=',now+1800000).get();
 for(const row of rows.docs){
 const f=row.data();
 if(!f.reminded&&f.status!=='Completed'){
 await alertUser(f.owner,'Pickup ends soon: '+f.name);
 await row.ref.update({reminded:true});
 }
 }
});
