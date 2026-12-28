const assert = require('node:assert/strict');
const root = 'projects/demo-luia/databases/(default)/documents';
const owner = 'owner' + Date.now();
const list = 'users/'+owner+'/wishlists/list';
const lock = 'wishReservations/'+owner+'/lists/list/items/item';
const details = uid => lock+'/holders/'+uid;
const fields = {notes:'privado',orderUrl:'',orderNumber:'42'};
const put = (path,data) => ({update:{name:root+'/'+path, fields:Object.fromEntries(
  Object.entries(data).map(([k,stringValue])=>[k,{stringValue}]))}});
const del = path => ({delete:root+'/'+path});
async function call(uid, arg){
  const encode = obj => Buffer.from(JSON.stringify(obj)).toString('base64url');
  const token = uid==='admin'?'owner':encode({alg:'none'})+'.'+encode({sub:uid,user_id:uid,iat:Math.floor(Date.now()/1000),exp:Math.floor(Date.now()/1000)+3600,aud:'demo-luia'})+'.';
  const write = Array.isArray(arg);
  const res = await fetch('http://127.0.0.1:8896/v1/'+root+(write?':commit':'/'+arg),{
    method:write?'POST':'GET',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:write?JSON.stringify({writes:arg}):undefined});
  if (![200,403,404].includes(res.status)) throw Error(await res.text());
  return res.status;
}
(async()=>{
  assert.equal(await call('admin',[put(list,{ownerId:owner,privacy:'public'}),put(list+'/items/item',{}),
    ...['a','b'].map(id=>put('users/'+owner+'/contacts/'+id,{status:'accepted'}))]),200);
  const reserve = id => call(id,[put(lock,{}),put(details(id),fields)]);
  assert.equal(await call('a',lock),404);
  assert.equal(await call(owner,lock),403);
  assert.equal(await call('stranger',lock),403);
  assert.equal(await call('a',[put(lock,{})]),403);
  assert.equal(await reserve(owner),403);
  assert.equal(await reserve('stranger'),403);
  const results = await Promise.all(['a','b'].map(reserve));
  const [winner,other] = results[0]===200?['a','b']:['b','a'];
  assert.deepEqual(results.sort(),[200,403]);
  assert.equal(await call(owner,lock),403);
  assert.equal(await call(other,lock),200);
  assert.equal(await call(other,details(other)),404);
  for(const uid of [owner,other]){
    assert.equal(await call(uid,details(winner)),403);
    assert.equal(await call(uid,[del(lock),del(details(winner))]),403);
  }
  assert.equal(await call(other,[put(details(other),fields)]),403);
  assert.equal(await call(winner,details(winner)),200);
  assert.equal(await call(winner,[put(details(winner),{...fields,notes:'edit'})]),200);
  assert.equal(await call(winner,[del(lock)]),403);
  assert.equal(await call(winner,[del(lock),del(details(winner))]),200);
  assert.equal(await reserve(other),200);
  console.log('Reservas OK');
})();
