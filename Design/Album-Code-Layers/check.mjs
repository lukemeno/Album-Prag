import { chromium } from '../album-v2/node_modules/@playwright/test/index.mjs'
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import assert from 'node:assert/strict'
const dir = process.argv[2]
const screens=JSON.parse(readFileSync(dir+'/screens.json','utf8'))
const browser=await chromium.launch({channel:'chrome',headless:true})
try {
 for (const [width,height] of [[1512,982],[390,844]]) {
 const page=await browser.newPage({viewport:{width,height}})
 const errors=[]
 page.on('pageerror', e=>errors.push(String(e)))
 page.on('requestfailed', r=>errors.push(r.url()))
 for (const {key,id,label} of screens) {
  await page.goto(pathToFileURL(dir+'/'+key+'/index.html').href)
  const screen=page.locator('.phone .screen')
  assert.equal(await screen.count(),1,key)
  assert.equal(await screen.getAttribute('data-id'),String(id),key)
  assert.equal(await screen.getAttribute('aria-label'),label,key)
  assert.equal(await page.locator('.catalog:visible,#chapters:visible,.zoom:visible,main>footer:visible').count(),0,key)
  const rect=await page.locator('.phone').boundingBox()
  assert(Math.abs(rect.width-390)<1 && Math.abs(rect.height-844)<1 && Math.abs(rect.x-(width-390)/2)<1 && Math.abs(rect.y-(height-844)/2)<1,JSON.stringify({key,rect}))
  assert.equal(await page.locator('img').evaluateAll(imgs=>imgs.filter(i=>!i.naturalWidth).length),0,key)
  assert.deepEqual(errors,[],key)
 }
 console.log(screens.length+' separate start screens verified in '+width+' × '+height)
 await page.close()
 }
} finally { await browser.close() }
