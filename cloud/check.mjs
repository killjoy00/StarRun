// Test only a new random slot. Never touch a player backup.
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import worker from './worker.mjs';
const key=()=> 'Bearer '+randomBytes(32).toString('hex');
const token=key(), blob='0'.repeat(64)+':'+randomBytes(512).toString('base64');
const endpoint='https://starrun-saves.killjoy00.workers.dev/v1/backup';
const live=process.argv.includes('--live');
let db;
if(!live) {
 const {DatabaseSync}=await import('node:sqlite');
 const {readFileSync}=await import('node:fs');
 db=new DatabaseSync(':memory:'); db.exec(readFileSync(new URL('schema.sql',import.meta.url),'utf8'));
}
const env={LIMIT:{limit:()=>({success:true})},SAVES:{prepare:sql=>({bind:(...args)=>({
 first:()=>db.prepare(sql).get(...args),run:()=>({meta:db.prepare(sql).run(...args)})})})}};
async function test(method,status,rev='new',auth=token){
 const headers={Authorization:auth,'X-Save-Revision':rev};
 const body=method==='PUT'?blob:undefined;
 if(body) headers['Content-Length']=String(body.length);
 const r=new Request(endpoint,{method,headers,body,redirect:'error'});
 const response=await (live?fetch(r):worker.fetch(r,env));
 assert.equal(response.status,status,method+' returned '+response.status);
 return response.json();
}
await test('GET',401,'new','');
await test('GET',404);
const a=await test('PUT',200);
await test('PUT',409);
await test('GET',404,'new',key());
assert.equal((await test('GET',200)).blob,blob);
const b=await test('PUT',200,a.revision);
await test('PUT',409,a.revision);
await test('DELETE',409,a.revision);
await test('DELETE',200,b.revision);
await test('GET',404);
console.log('Isolated save, read, conflict and delete checks passed');
