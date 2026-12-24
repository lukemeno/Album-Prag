import { readFileSync, writeFileSync, mkdirSync, cpSync, mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { runInNewContext } from 'node:vm'
import { execFileSync } from 'node:child_process'
import assert from 'node:assert/strict'

const here = fileURLToPath(new URL('.', import.meta.url))
const source = join(here, '../Album-Figma')
const read = file => readFileSync(join(source, file), 'utf8')
const script = read('album.js')
const catalog = script.slice(script.indexOf('const views='), script.indexOf('Object.assign(paths,'))
const { groups, views } = runInNewContext(catalog + '\n;({groups,views})')
const screens = groups.flatMap(([group, ...ids]) => ids.map(id => ({group, id, label:views[id]})))
assert.equal(screens.length, views.length)
assert.equal(new Set(screens.map(s => s.id)).size, views.length)
const local = join(here, 'screens')
mkdirSync(local,{recursive:true})
const temp = mkdtempSync(join(tmpdir(), 'album-layers-'))
const html = read('index.html').replace('Album · iOS','Album · SCREEN')
const css = read('album.css') + `
html, body, main { width:100%; height:100%; margin:0; padding:0; overflow:hidden; max-width:none }
body { background:#f7f6f4 }
main { display:grid; place-items:center }
main > .catalog, main > #chapters, main > footer, .stage .zoom { display:none !important }
main > .stage { display:block; width:min(390px, 100vw, calc(100vh * 390 / 844)); margin:0; padding:0 }
.stage article { max-width:none }
.stage .slot { border-radius:0; outline:0; box-shadow:none }
`
const js = script.replace('init();build()\n})();','init();single(Number(document.body.dataset.screen))\n})();')
 .replace("el.style.height=754*ratio+'px'", "const h=360*844/390;el.style.height=h*ratio+'px';el.firstChild.style.height=h+'px'")
assert(js.includes('single(Number(document.body.dataset.screen))') && js.includes('360*844/390'))
writeFileSync(join(local,'album.css'),css)
writeFileSync(join(local,'album.js'),js)
cpSync(join(source,'assets'),join(local,'assets'),{recursive:true})
for (const [i,s] of screens.entries()) {
  assert(s.label)
  s.key = String(i+1).padStart(2,'0') + '-' + s.label.normalize('NFD').replace(/\p{Mark}/gu,'').replaceAll(' ','-').toLowerCase()
  s.name = String(i+1).padStart(2,'0') + ' · ' + s.label
  const dir = join(temp, s.key)
  mkdirSync(dir)
  const entry = html.replace('SCREEN',s.label).replace('<body>', '<body data-screen="'+s.id+'">')
  writeFileSync(join(local,s.key+'.html'),entry)
  writeFileSync(join(dir,'index.html'),entry)
  writeFileSync(join(dir,'album.js'),js)
  writeFileSync(join(dir,'album.css'),css)
  cpSync(join(source,'assets'),join(dir,'assets'),{recursive:true})
  execFileSync('git',['init','-q'],{cwd:dir})
}
writeFileSync(join(temp,'screens.json'),JSON.stringify(screens,null,2))
console.log(temp)
