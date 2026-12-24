import { readFileSync,writeFileSync,existsSync } from 'node:fs'
import assert from 'node:assert/strict'
const path = name=>new URL(name,import.meta.url)
const read = file=>JSON.parse(readFileSync(path(file),'utf8'))
const refs=read('screens/.figma/entity_refs.json').sources
const entries=Object.entries(read('screens/imports.json')).sort(([a],[b])=>a.localeCompare(b))
const base='https://www.figma.com/design/x1WOtEvBBiWYtcK34M09qs?node-id='
let group=''
const lines=['# Album in Figma', '', '[Alle Bereiche auf der verlinkten Seite öffnen]('+base+'28-4)', '',
 'Jeder Link startet einen eigenen Code Layer mit Beispieldaten. Die Ansichten sind nach Bereichen angeordnet. Änderungen in einem Layer gelten nur für diesen Prototyp und gehen beim Neuladen verloren.', '']
for (const [i,[key,item]] of entries.entries()){
 const {nodeId,componentGuid,frame,fileKey,fileUrl,status,label}=item
 assert(existsSync(path('screens/'+key)),key)
 assert(refs[key].some(r=>r.nodeId===nodeId && r.componentGuid===componentGuid && r.fileKey===fileKey),key)
 assert(frame && nodeId && componentGuid && fileUrl.startsWith(base+nodeId.replace(':','-')+'&'),key)
 assert(['setup_pending','success','completed'].includes(status),key)
 if(group!==item.group){
  group=item.group
  lines.push('## '+group,'')
 }
 const id=nodeId.replace(':','-')
 lines.push('* ['+label+']('+base+id+'&autoplay-code-preview='+id+')')
 if(entries[i+1]?.[1].group!==group) lines.push('')
}
for (const field of ['nodeId','frame','componentGuid','label']){
 assert.equal(new Set(entries.map(([,v])=>v[field])).size,58,field)
}
writeFileSync(path('README.md'),lines.join('\n'))
console.log(entries.length+' references and distinct frames, nodes, components and names verified.')
