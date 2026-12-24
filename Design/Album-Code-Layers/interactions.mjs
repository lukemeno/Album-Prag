import { chromium } from '../album-v2/node_modules/@playwright/test/index.mjs'
import assert from 'node:assert/strict'
const browser = await chromium.launch({channel:'chrome',headless:true})
try {
 const page = await browser.newPage({viewport:{width:1512,height:982}})
 const errors=[]
 page.setDefaultTimeout(3000)
 page.on('pageerror', e=>errors.push(String(e)))
 const open = key=>page.goto(new URL('./screens/'+key+'.html',import.meta.url).href)
 const expectScreen = id=>page.locator('.screen[data-id="'+id+'"]').waitFor()
 const click = async id=>{
  await page.locator('.phone [data-a="'+id+'"]').first().click()
  await expectScreen(id)
 }
 await open('01-reise-ohne-datum')
 for (const id of [16,17,18,32]) await click(id)
 await open('05-erster-start')
 await click(20)
 await open('14-alle-angesehen')
 await click(5)
 await open('31-album')
 await click(33)
 await open('13-ideen')
 const box=await page.locator('.deck').boundingBox()
 const x=box.x+box.width/2,y=box.y+box.height/2
 await page.mouse.move(x,y)
 await page.mouse.down()
 await page.mouse.move(x+132,y,{steps:10})
 await page.mouse.up()
 await expectScreen(6)
 assert.deepEqual(errors,[])
 console.log('Navigation, photo picker, trip creation, vote overview, recap and swipe passed.')
} finally { await browser.close() }
