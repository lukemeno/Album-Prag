from pathlib import Path
d=Path.home()/'Movies/Album-Moodboard/Atelier'
for name in ['I','II']:
 s=(d/(name+'.html')).read_text().replace('requestAnimationFrame(', 'testRequest(').replace('cancelAnimationFrame(', 'testCancel(').replace('select(data.length===5&&data[0][0]===6?1:0)', '''let j=0
 const moves=[[[680,1200],[1090,1200]],[[700,1120],[700,1250]],[[704,1345],[704,1500]],[[890,1480],[500,1480]],[[914,1300],[694,1055]],[[561,1350],[565,1531]],[[535,1240],[1063,1275]],[[604,1340],[970,1410],[935,1428],[603,1500]],[[1120,1110],[478,1110]],[[628,1100],[1090,1110]]]
 cv.setPointerCapture=()=>{}
 let clock=0, tasks=new Map(),seq=0
const testRequest=f=>{tasks.set(++seq,f);return seq}
const testCancel=i=>tasks.delete(i)
function settle(){clock=performance.now()+8000;for(let [id,f] of tasks){tasks.delete(id);f(clock)}}
function test(){
 select(j);let callback=ref.onload
 ref.onload=()=>{callback()
 const [x,y,w,h]=bounds[n-1],z=cv.getBoundingClientRect()
 const e=([X,Y])=>({clientX:z.left+(X-x)*z.width/w,clientY:z.top+(Y-y)*z.height/h,pointerId:42})
 const m=moves[n-1],begin=e(m[0]),end=e(m.at(-1))
 const assert=(cond,key)=>{if(!cond)throw Error(n+' '+key+' '+t)}
 cv.onpointerdown(begin);cv.onpointermove(end);cv.onpointercancel({...end,type:'pointercancel'});settle();assert(t===start(),'abort')
 cv.onpointerdown(begin);m.slice(1).forEach(pt=>cv.onpointermove(e(pt)));cv.onpointerup(end);settle();assert(t===1,'gesture')
 $('#reset').click();assert(t===start(),'reset')
 const checks=new Set;document.querySelectorAll('.triptych button').forEach(el=>{el.click();checks.add(cv.toDataURL('image/jpeg',.1))});assert(checks.size===3,'frames')
 $('#play').click();if(!reduce.matches){assert(playing,'play');$('#play').click();assert(!playing,'pause');$('#play').click();settle();assert(t===1,'finish')}
 console.log(n+' OK')
 if(++j<data.length)test()}
 }
 test()''')
 (d/('qa'+name+'.html')).write_text(s)
