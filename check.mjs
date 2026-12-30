import { PGlite } from '@electric-sql/pglite'
import fs from 'node:fs'
export const db=new PGlite()
await db.exec(`create role anon;create role authenticated;create schema auth;create table auth.users(id uuid primary key);create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;`)
await db.exec(fs.readFileSync('supabase/migrations/20261230000100_inventory.sql','utf8'))
export const users=['lider','auditor','admin','otro','externo']
for(const [i,u] of users.entries()){
 const id='00000000-0000-0000-0000-00000000000'+i
 await db.query('insert into auth.users values($1)',[id])
 if(i<4)await db.query('insert into pcb.members values ($1,$2,$3)',[id,u,i===3?'lider':u])
}
export async function run(u,op,payload={}){
 return db.transaction(async t=>{
 await t.exec('set local role authenticated')
 await t.query("select set_config('test.uid',$1,true)",['00000000-0000-0000-0000-00000000000'+users.indexOf(u)])
 return (await t.query('select public.pcb_control($1,$2) as r',[op,JSON.stringify(payload)])).rows[0].r
 })
}
console.log(await run('admin','registro'))
