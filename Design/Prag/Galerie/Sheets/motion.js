const $=s=>document.querySelector(s), ref=$('#ref'), cv=$('canvas'), ctx=cv.getContext('2d')
const mix=(a,b,t)=>a+(b-a)*t, unit=x=>Math.max(0,Math.min(1,x)), smooth=x=>unit(x)**2*(3-2*unit(x))
function draw(t){
 const g=ctx, p=smooth(t), q=Math.sin(Math.PI*p), [paper,ink,a,b]=colors
 g.setTransform(2,0,0,2,0,0)
 const box=(x,y,w,h,c,r=0)=>{g.fillStyle=c;g.beginPath();g.roundRect(x,y,w,h,r);g.fill()}
 const circle=(x,y,r,c)=>{g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,7);g.fill()}
 const label=(s,x,y,size,c=ink,font='Georgia',align='center')=>{g.fillStyle=c;g.font='bold '+size+'px '+font;g.textAlign=align;g.textBaseline='middle';g.fillText(s,x,y)}
 const path=(d,c,w=1)=>{g.lineWidth=w;g.strokeStyle=c;g.stroke(new Path2D(d))}
 const fill=(d,c)=>{g.fillStyle=c;g.fill(new Path2D(d))}
 const local=(x,y,r,f)=>{g.save();g.translate(x,y);g.rotate(r);f();g.restore()}
 const art=(x,y,w,h,sx,sy,sw,sh)=>g.drawImage(ref,sx*ref.naturalWidth/1600,sy*ref.naturalHeight/2000,sw*ref.naturalWidth/1600,sh*ref.naturalHeight/2000,x,y,w,h)
 const shadow=(s=10)=>{g.shadowColor='#23150948';g.shadowBlur=s*2;g.shadowOffsetY=s}
 const clear=()=>{g.shadowColor='transparent';g.shadowBlur=0;g.shadowOffsetY=0}
 const arc=(x,y,r,c,w=1)=>{g.beginPath();g.arc(x,y,r,0,7);g.strokeStyle=c;g.lineWidth=w;g.stroke()}
 const route=(d,c,w,k)=>{g.save();g.lineCap='round';g.setLineDash([k*600,900]);path(d,c,w);g.restore()}
 box(0,0,600,300,paper)
 g.save()
 switch(n){
 case 1:{
 label('09:00    Karlsbrücke',335,155,30)
 local(450,201,-.16,()=>{g.strokeStyle=a;g.lineWidth=2;g.strokeRect(-67,-24,134,48);label('05. OKT',0,1,21,a)})
 const x=171+403*p
 shadow();box(30,65,136,170,b,3);clear()
 for(let j=0;j<20;j++)path('M42 '+(78+j*7)+' Q96 '+(40+j*10)+' 154 '+(78+j*7),ink,.45)
 box(55,116,87,65,paper);label('05',98,150,40,ink)
 g.save();g.beginPath();g.rect(x,40,610-x,210);g.clip();shadow();box(170,65,400,170,b);clear()
 for(let j=0;j<25;j++)path('M175 '+(74+j*6)+' C284 '+(15+j*9)+' 451 '+(171+j*2)+' 565 '+(74+j*6),ink,.55)
 box(251,114,234,70,paper);label('PRAHA  /  05',368,151,24);g.restore()
 for(let j=0;j<13;j++)circle(166,70+j*13,4,paper)
 if(q>.01){shadow();fill('M'+x+' 65 q'+(-90*q)+' 75 0 170 l'+(54*q)+' -20 Z','#fffbec');clear()}
 break}
 case 2:{
 art(0,0,600,300,480,682,635,318)
 box(0,0,600,300,'#07142965')
 for(let j=0;j<52;j++){let x=j*139%600,y=(j*59+t*90)%300;path('M'+x+' '+y+'l-3 15','#ffffff36',1.2)}
 box(36,81,528,133,'#1c1c1e',14)
 for(let j=0;j<6;j++){
 const x=54+j*83, k=j===1?1-p:j===2?p:0
 box(x,94,74,108,'#090a0d',8);box(x+3,97,68,102,'#302e2c',6)
 label(j+4,x+37,149,66,a,'Arial')
 if(k>0){g.globalAlpha=k;g.strokeStyle=a;g.lineWidth=3;g.strokeRect(x,94,74,108);g.globalAlpha=1}
 if(j===2){g.save();g.translate(x,148);g.scale(1,Math.cos(p*Math.PI));box(2,-51,70,51,'#423b32',5);g.beginPath();g.rect(1,-51,70,51);g.clip();label('6',37,1,66,a,'Arial');g.restore()}
 box(x,147,74,3,'#0e0e0f')
 }
 break}
 case 3:{
 for(let j=0;j<2;j++){g.save();g.globalCompositeOperation='multiply';g.translate((j?1:-1)*q*22,0);label('Prag',145,90,90,j?a:ink,'Arial');g.restore()}
 for(let j=0;j<2;j++){
 let y=152+j*66; if(j===0){for(let x=0;x<560;x+=5)for(let l=0;l<53;l+=5)circle(x,y+l+66*p,2.7*(1-x/560),a)}
 label(j?'11:00    Prager Burg':'09:00    Karlsbrücke',57,y+25,25,ink,'Arial','left')
 }
 art(350,20,222,128,492,685,607,368)
 break}
 case 4:{
 for(let j=0;j<3;j++){
 let x=-(18+36*j)*p
 shadow(5);g.save();g.beginPath();g.rect(0,[0,107,197][j],600,300);g.clip()
 art(x,0,710,305,460,797,677,291);g.restore();clear()
 }
 for(let j=0;j<6;j++){let y=248-20*(j===1?1-p:j===2?p:0);shadow(4);box(45+j*85,y,82,85,'#fff5dc',12);clear();label(j+4,86+j*85,y+28,28,ink,'Arial')}
 break}
 case 5:{
 for(let j=0;j<6;j++)local(66+93*j,48,j%2?.06:-.04,()=>{shadow(4);box(-34,-26,68,52,'#fff6df');clear();label(j+4,0,1,24)})
 arc(159+93*p,47,25,a,3)
 art(45,99,191,167,520,1158,215,220)
 local(413-160*p,191-48*p-40*q,.18-.24*p,()=>{
 shadow(6+14*q);box(-86,-83,172,166,'#fffdf9');clear();art(-77,-74,154,118,800,1208,211,198);label('Café Louvre',0,64,17)
 box(-39,-92,78,23,'#e1c99bbb')
 })
 break}
 case 6:{
 const d='M64 74 C380 10 119 237 543 217'
 art(47,102,105,73,494,1295,143,97);art(444,70,102,108,496,1440,146,148)
 for(let j=0;j<23;j++){g.save();g.translate(Math.sin(j*82)*6,Math.cos(j*16)*10);g.globalAlpha=.065;route(d,a,9+j%8,p);g.restore()}
 route(d,a,3,p);label('Karlsbrücke',149,207,21);label('Prager Burg',457,43,21)
 for(let j=0;j<22;j++)circle(520+Math.sin(j)*j*2,220+Math.cos(j*7)*j,unit((p-.83)*6)*j%4,a)
 break}
 case 7:{
 art(0,0,600,202,487,861,625,210)
 const sky=g.createLinearGradient(0,0,600,0)
 sky.addColorStop(0,'#ffb46936');sky.addColorStop(1,'#48276b22');box(0,0,600,202,sky)
 box(0,0,600,202,'rgba(24,22,82,'+(.66*p)+')')
 let x=64+p*472,y=265-36*Math.sin(p*Math.PI)
 path('M64 265 Q300 192 536 265',ink,2)
 for(let j=0;j<=12;j++){let u=j/12;box(64+472*u,251-Math.sin(u*Math.PI)*36,1,8,ink)}
 shadow();circle(x,y,33,'#fffde6c4');clear();arc(x,y,34,'#ffffff',3);g.save();g.beginPath();g.arc(x,y,30,0,7);g.clip();path('M'+(x-44)+' '+(y+6)+'q44 -14 88 0',b,4);g.restore();circle(x,y,13,'#ffb224')
 for(let j=0;j<12;j++)local(x,y,j*Math.PI/6,()=>box(-1,16,2,6,'#ffb224'))
 box(246,149,108,39,'#3f210fca',22);label(String(9+Math.round(p*9)).padStart(2,'0')+':00',300,170,21,'#fffbe6','Arial')
 break}
 case 8:{
 const d='M105 62 V116 Q105 145 135 145 H439 Q468 145 468 174 V235'
 const track=document.createElementNS("http://www.w3.org/2000/svg","path")
 track.setAttribute("d",d)
 const length=track.getTotalLength(), pos=track.getPointAtLength(length*p)
 path(d,ink,5);route(d,a,10,p*length/600)
 let x=pos.x,y=pos.y
 circle(105,62,15,a);circle(468,235,15,b)
 circle(x,y,17,ink);circle(x,y,10,paper)
 label('09:00   Karlsbrücke',150,62,28,ink,'Arial','left');label('11:00   Prager Burg',430,235,28,ink,'Arial','right')
 break}
 case 9:{
 box(0,0,600,300,ink);art(165,0,270,113,480,538,640,393)
 box(26,111,548,166,paper,6);label('06    Oktober',198,190,29,ink)
 local(442,197,-.14,()=>{arc(0,0,53,a,2);arc(0,0,48,a);label('PRAHA',0,0,19,a)})
 let x=574-548*p
 g.save();g.beginPath();g.rect(25,107,x-25,178);g.clip();box(26,111,548,166,'#fff9e8');label('05    Oktober',198,190,29,ink);g.restore()
 if(q>.01){shadow();fill('M'+x+' 111 q'+(-q*135)+' 34 '+(-q*95)+' 166 l'+(q*95)+' 0 Z','#decaaa');clear()}
 break}
 case 10:{
 art(0,0,600,300,446,534,704,352);box(0,0,600,300,'#060d29a6')
 arc(300,660,499,a,2);arc(300,660,421,a,2)
 for(let j=0;j<6;j++){let angle=(j-2.5)*.212;local(300,660,angle,()=>label(j+4,0,-460,32,a))}
 local(300,660,(-1.5+p)*.212,()=>{g.shadowColor=a;g.shadowBlur=20;arc(0,-460,39,a,5);clear()})
 route('M62 120 L158 49 L280 115 L379 54 L521 112',a,1.8,p)
 for(let [x,y] of [[62,120],[158,49],[280,115],[379,54],[521,112]]){g.shadowColor=a;g.shadowBlur=17;label('✦',x,y,25,a);clear()}
 }
 }
 g.restore()
}
const slider=$('input'),play=$('#play'),phases=[...document.querySelectorAll('.phase')]
let raf,drag=false
function render(p){
 slider.value=Math.round(p*1000)
 draw(p)
 phases.forEach((v,j)=>v.classList.toggle('on',j===Math.round(p*2)))
}
function pause(){cancelAnimationFrame(raf);play.textContent='▶  Abspielen'}
function run(){
 if(play.textContent.includes('Pause'))return pause()
 const start=performance.now(),from=+slider.value>=995?0:+slider.value/1000
 play.textContent='Ⅱ  Pause'
 function tick(now){let p=unit(from+(now-start)/(duration*Number($('select').value)));render(p);if(p<1)raf=requestAnimationFrame(tick);else pause()}
 raf=requestAnimationFrame(tick)
}
play.onclick=run
slider.oninput=()=>{pause();render(+slider.value/1000)}
phases.forEach((v,j)=>v.onclick=()=>{pause();render(j/2)})
function scrub(e){let rect=cv.getBoundingClientRect();render(unit((e.clientX-rect.left)/rect.width))}
cv.onpointerdown=e=>{pause();cv.setPointerCapture(e.pointerId);drag=true;scrub(e)}
cv.onpointermove=e=>{if(drag)scrub(e)}
cv.onpointerup=cv.onpointercancel=()=>drag=false
function ready(){
 phases.forEach((v,j)=>{draw(j/2);v.querySelector('canvas').getContext('2d').drawImage(cv,0,0,480,240)})
 render(.5)
}
if(ref.complete&&ref.naturalWidth)ready();else ref.onload=ready
