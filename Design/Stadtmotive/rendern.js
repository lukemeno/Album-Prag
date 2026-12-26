// node Design/Stadtmotive/rendern.js <Ordner mit SVG>   schreibt je Motiv ein PNG mit 2400 × 1200
const { chromium } = require('playwright')
const fs = require('fs'), path = require('path')
;(async () => {
  const ordner = path.resolve(process.argv[2])
  const browser = await chromium.launch()
  const seite = await browser.newPage({ viewport: { width: 1200, height: 600 }, deviceScaleFactor: 2 })
  for (const datei of fs.readdirSync(ordner).filter(f => f.endsWith('.svg'))) {
    await seite.setContent(`<style>body{margin:0}svg{display:block}</style>${fs.readFileSync(path.join(ordner, datei), 'utf8')}`)
    await seite.screenshot({ path: path.join(ordner, datei.replace('.svg', '.png')) })
  }
  await browser.close()
})()
