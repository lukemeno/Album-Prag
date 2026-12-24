const reduce=matchMedia('(prefers-reduced-motion: reduce)')
const names=['Fahrkarte abreißen','Fallblatt umklappen','Zeile wählen','Bühne wechseln','Foto umheften','Tinte auftragen','Uhrzeit wählen','Strecke abfahren','Seite wenden','Datum drehen']
const crops=[[454,1085,692,356],[470,1017,660,352],[466,1200,652,367],[487,510,626,345],[493,907,625,578],[465,1260,541,334],[467,988,665,367],[510,1275,579,291],[433,983,730,414],[447,950,706,320]]
const start=()=>n===10 ? 0.2 : 0
const positions=()=>n===10?[.2,.52,1]:[0,.5,1]
const state=p=>n===10?Math.round(p*5)+4+'. Oktober  ·  '+days[Math.round(p*5)][0]:
 n===7?num(9+Math.round(9*p))+':00  ·  '+days[1][p<1.5/9?0:p<5.5/9?1:2]:fields[p<.01?6:p>.99?8:7]
function stop(){cancelAnimationFrame(raf);playing=false;$('#play').textContent='▶ Abspielen'}
function set(p){
 t=clip(p);draw(t);$('#seek').value=Math.round(t*1000)
 $('output').textContent=Math.round(duration*t)+' ms';$('#state').textContent=state(t)
 cv.setAttribute('aria-valuenow',Math.round(100*t));cv.setAttribute('aria-valuetext',state(t))
 let dist=positions().map(x=>Math.abs(x-t))
 document.querySelectorAll('.triptych button').forEach((el,j)=>el.classList.toggle('active',dist[j]===Math.min(...dist)))
}
function travel(end,auto=false){
 stop();if(!ready)return
 let from=t,ms=auto?duration*Number($('#speed').value)*Math.abs(end-from):200
 if(reduce.matches||from===end)return set(end)
 let then=performance.now()
 if(auto){playing=true;$('#play').textContent='Ⅱ Pause'}
 function step(now){
 let u=clip((now-then)/ms);set(u===1?end:from+(end-from)*(auto?u:1-(1-u)**3))
 if(u<1)raf=requestAnimationFrame(step);else stop()
 }
 raf=requestAnimationFrame(step)
}
function select(i){
 stop();gesture=null;ready=false;idx=(i+data.length)%data.length
 ;[n,fields]=data[idx];[paper,ink,a,b]=fields[3].split(' ').map(c=>'#'+c)
 document.body.style.cssText='--paper:'+paper+';--ink:'+ink+';--accent:'+a
 duration=[780,540,470,860,940,1260,1800,800,900,1500][n-1]
 $('.swatches').innerHTML=[paper,ink,a,b].map(c=>'<i title="'+c+'" style="background:'+c+'"></i>').join('')
 const contents={'.num':num(n)+'　 /　 '+fields[0],'h1':fields[1],'.lead':fields[4],'#mobile':fields[4],'#explain':fields[5],'#cancel':fields[9],'#material':fields[10],'#feel':fields[11]+'.'}
 for(let k in contents)$(k).textContent=contents[k]
 cv.setAttribute('aria-label',names[n-1]+'. '+fields[4])
 const items=document.querySelectorAll('nav button')
 items.forEach((v,j)=>v.setAttribute('aria-pressed',j===idx))
 let nav=$('nav');nav.scrollLeft=items[idx].offsetLeft-nav.offsetLeft-nav.clientWidth/2+items[idx].offsetWidth/2
 $('.triptych').replaceChildren()
 ref.onload=()=>{
 ready=true
 const [x,y,w,h]=bounds[n-1], [sx,sy,sw,sh]=crops[n-1]
 cv.height=Math.round(cv.width*h/w)
 positions().forEach((v,j)=>{
 draw(v)
 const el=document.createElement('button'),small=document.createElement('small'),thumb=document.createElement('canvas')
 thumb.width=440;thumb.height=Math.round(440*sh/sw)
 thumb.getContext('2d').drawImage(cv,(sx-x)*cv.width/w,(sy-y)*cv.height/h,sw*cv.width/w,sh*cv.height/h,0,0,440,thumb.height)
 small.textContent=num(j+1)+'　'+Math.round(v*duration)+' ms'
 el.append(thumb,small,fields[6+j]);el.onclick=()=>{stop();set(v)}
 $('.triptych').append(el)
 })
 set(start())
 }
 ref.src='data:image/jpeg;base64,'+data[idx][2]
}
function xy(e){let z=cv.getBoundingClientRect(),[x,y,w,h]=bounds[n-1];return [x+w*(e.clientX-z.left)/z.width,y+h*(e.clientY-z.top)/z.height]}
cv.onpointerdown=e=>{
 if(!ready||gesture)return
 let [x,y]=xy(e)
 const ranges=[[1050,1430],[1040,1290],[1220,1590],[530,1560],[900,1580],[1220,1610],[1090,1380],[1240,1580],[965,1760],[963,1250]]
 let [lo,hi]=ranges[n-1]
 if(y<lo||y>hi)return
 stop();cv.setPointerCapture(e.pointerId);gesture={x,y,p:t,id:e.pointerId,moved:false}
}
cv.onpointermove=e=>{
 if(!gesture||gesture.id!==e.pointerId)return
 const [x,y]=xy(e),dx=x-gesture.x,dy=y-gesture.y,p=gesture.p
 if(Math.hypot(dx,dy)<8&&!gesture.moved)return
 gesture.moved=true
 let v=[p+dx/Math.max(100,Math.min(390,1120-gesture.x)),p+dy/120,p+dy/149,p-dx/310,p-dy/260,p+dy/169,(x-537)/526,p+(p<.5?dx:-dx)/720+dy/380,p-dx/540,(Math.atan2(x-800,1918-y)/.14+2.5)/5][n-1]
 if(n===8){
 const along=clip((x-603)/367)
 if(gesture.lower===undefined)gesture.lower=p>.5
 if(along>.92&&!gesture.locked)gesture.turn=true
 if(gesture.turn && along<gesture.last-.003){gesture.lower=!gesture.lower;gesture.turn=false;gesture.locked=true}
 if(along<.85)gesture.locked=false
 if(gesture.locked)gesture.turn=false
 gesture.last=along
 v=gesture.lower?1-.5*along:.5*along
 }
 if(n===5)gesture.target=Math.abs(x-694)<95&&Math.abs(y-1055)<108
 gesture.raw=clip(v);if(!reduce.matches)set(v)
}
function release(e){
 if(!gesture||gesture.id!==e.pointerId)return
 const [x,y]=xy(e),{p,moved,target,raw}=gesture
 gesture=null
 if(e.type==='pointercancel')return travel(p)
 let v=raw??p
 if(!moved){
 if(n===7)v=clip((x-537)/526)
 else if(n===10)v=clip((Math.atan2(x-800,1918-y)/.14+2.5)/5)
 else if(n===2)v=x<659?0:1
 else if(n===3)v=y<1424?0:1
 else if(n===4)v=y>1410?1:y>1240?0:+(p<.5)
 else if(n===8)v=y>1416?1:0
 else v=+(p<.5)
 }
 if(n===7)v=Math.round(v*9)/9
 else if(n===10)v=Math.round(v*5)/5
 else if(n===5&&moved&&p===0)v=target?1:0
 else v=+(v>=[.6,.5,.5,.5,.5,.7,.5,.5,.5,.5][n-1])
 travel(v)
}
cv.onpointerup=cv.onpointercancel=release
cv.onkeydown=e=>{
 let step=n===7?1/9:n===10?.2:1
 if(e.key==='Escape'){stop();set(gesture?.p??start());gesture=null;return}
 if(!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown','Home','End','Enter',' '].includes(e.key))return
 e.preventDefault();stop();set(e.key==='Home'?0:e.key==='End'?1:e.key==='Enter'||e.key===' '?+(t<.5):t+step*(['ArrowLeft','ArrowDown'].includes(e.key)?-1:1))
}
$('#play').onclick=()=>{if(!ready)return;if(playing)return stop();if(t>=.999)set(start());travel(1,true)}
$('#seek').oninput=e=>{if(ready){stop();set(+e.target.value/1000)}}
$('#reset').onclick=()=>{stop();if(ready)set(start())}
$('#original').onclick=()=>{stop();$('dialog img').src=ref.src;$('dialog').showModal()}
$('dialog button').onclick=()=>$('dialog').close()
$('#back').onclick=()=>{select(idx-1);scrollTo(0,0)}
$('#next').onclick=()=>{select(idx+1);scrollTo(0,0)}
data.forEach(([id,f],i)=>{let el=document.createElement('button');el.textContent=num(id)+' '+f[2];el.onclick=()=>select(i);$('nav').append(el)})
document.onvisibilitychange=()=>{if(document.hidden)stop()}
select(data.length===5&&data[0][0]===6?1:0)
