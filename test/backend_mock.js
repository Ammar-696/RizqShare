const vm=require('vm'),assert=require('node:assert/strict');
const docs={},exports2={};
function ref(path){const read=()=>({data:()=>docs[path],get:k=>docs[path]?.[k]});return {path,get:read,create:v=>docs[path]=v,update:v=>Object.assign(docs[path],v)}}
const db={collection:c=>({doc:id=>ref(c+'/'+(id||'new'))}),runTransaction:fn=>fn({get:r=>r.get(),create:(r,v)=>r.create(v),update:(r,v)=>r.update(v),delete:r=>delete docs[r.path]})};
vm.runInNewContext(require('fs').readFileSync('functions/index.js','utf8'),{exports:exports2,require:n=>n.startsWith('node:')?require(n):{initializeApp(){},getFirestore:()=>db,onCall:f=>f,onSchedule:()=>{},onDocumentCreated:()=>{},HttpsError:Error}});
const call=(uid,action,data={})=>exports2.operate({auth:{uid},data:{action,...data}});
(async()=>{
for(const role of ['Donor','Recipient'])await call(role,'register',{name:role,role});
const fields={name:'Rice',count:4,description:'Rice',address:'F8',category:'Meals',tags:[],lat:33,lng:73,end:Date.now()+500000};
await call('Donor','save',{fields});
const id='new';
await assert.rejects(call('Recipient','save',{fields,id}));
await assert.rejects(call('Donor','claim',{id}));
await call('Recipient','claim',{id});
const reservedAt=docs['foods/new'].reservedAt;
await call('Recipient','contact',{id,reservedAt,phone:'03001234567'});
assert.equal(await call('Donor','contact',{id,reservedAt}),'03001234567');
await assert.rejects(call('Donor','cancel',{id}));
await call('Recipient','cancel',{id});
assert.equal(docs['pins/new'],undefined);
const pin=await call('Recipient','claim',{id});
await assert.rejects(call('Recipient','claim',{id}));
await assert.rejects(call('Donor','pin',{id}));
await assert.rejects(call('Donor','complete',{id,pin:'0000'}));
await call('Donor','complete',{id,pin});
assert.equal(docs['foods/new'].status,'Completed');
assert.equal(docs['pins/new'],undefined);
console.log('Mock cloud workflow passed');
})()
