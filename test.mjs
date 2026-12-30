import {run,db} from './check.mjs'
import {chromium} from 'playwright-core'
import binary from '@sparticuz/chromium'
import fs from 'node:fs'
import assert from 'node:assert/strict'
const fixture=Buffer.from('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','base64')
const browser=await chromium.launch({args:binary.args.filter(x=>x!=='--single-process'),executablePath:await binary.executablePath()})
const home='https://pilot.test/QR-code-/'
async function open(user,url=home){
 const p=await browser.newPage()
 p.setDefaultTimeout(5000)
 p.on('pageerror',e=>console.log('Browser error',e.message))
 await p.route('**/*',async route=>{
 const req=route.request(),u=new URL(req.url())
 if(u.origin==='https://pilot.test'){
 const path=u.pathname.split('/').pop()||'index.html'
 return route.fulfill({contentType:path.endsWith('html')?'text/html':'application/javascript',body:path==='config.js'?'const PROJECT="https://example.supabase.co",PUBLISHABLE="sb_publishable_demo"':fs.readFileSync('docs/'+path)})
 }
 assert.equal(u.origin,'https://example.supabase.co')
 const data=req.postDataJSON()
 let json
 if(u.pathname.includes('/auth/'))json={access_token:user,expires_at:Date.now()/1000+3600}
 else {assert.equal(req.headers()['authorization'],'Bearer '+user);json=await run(user,data.op,data.payload)}
 return route.fulfill({json,headers:{'access-control-allow-origin':'*'}})
 })
 await p.goto(url)
 await p.fill('#email',user+'@example.org');await p.fill('#pw','test');await p.click('#enter')
 await p.waitForSelector('#portal');return p
}
try{
 await assert.rejects(run('externo','registro'))
 let a=await open('lider')
 a.on('dialog',d=>d.accept('RETIRAR'))
 await a.setInputFiles('#file',{name:'Ejemplo.xlsx',mimeType:'application/octet-stream',buffer:fixture})
 await a.fill('#area','ICT');await a.click('#none');await a.locator('#rows input[type=checkbox]').first().check()
 await a.fill('#unit','Magazine');await a.click('#number');await a.click('#go')
 await a.waitForSelector('#cards svg')
 const url=await a.locator('#cards pre').first().textContent()
 assert.ok(url.startsWith(home+'#u='))
 let b=await open('auditor',url)
 await b.waitForSelector('#pcb')
 assert.equal(await b.locator('#lotrows tr').count(),15)
 for(const [code,label] of [['10000000000000000001','REGISTRADO'],['10000000000000000001','YA COMPROBADO'],['99999999999999999999','NO REGISTRADO EN ESTA UNIDAD']]){
 await b.fill('#pcb',code);await b.press('#pcb','Enter');assert.equal((await b.innerText('#answer')).split('\n')[0],label)
 }
 await b.waitForFunction(()=>document.querySelector('#sync').textContent.includes('guardadas'))
 assert.equal((await run('admin','historial')).lecturas.length,3)
 const files=(await run('auditor','registro')).files
 await assert.rejects(run('auditor','subir',{}))
 await assert.rejects(run('otro','retirar',files))
 await run('lider','retirar',files)
 await assert.rejects(run('auditor','resolver',{id:url.split('=')[1]}))
 console.log('PASS shared QR, 15 rows, audit, duplicate, missing, permissions and removal')
}finally{await browser.close();await db.close()}
