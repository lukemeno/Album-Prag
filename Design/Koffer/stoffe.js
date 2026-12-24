/* Stoffe und Beschläge des Koffers. Jede Funktion gibt eine fertige Leinwand zurück. */
const zufall=s=>()=>(s=(s*16807)%2147483647)/2147483647;
const leinwand=(b,h,m)=>{const c=document.createElement('canvas');c.width=b*m;c.height=h*m;const x=c.getContext('2d');x.scale(m,m);return[c,x]};
const STOFF={};
/* gewaschenes Leintuch: nur Falten und Licht, die Webart liegt als Kachel darüber */
const bett=(abend)=>{
 const B=440,H=960,m=2,[c,x]=leinwand(B,H,m);
 const F=abend?{g:'#2b2925',hell:'rgba(255,222,176,.10)',dunkel:'rgba(0,0,0,.34)',licht:'rgba(255,206,146,.13)'}:{g:'#e8e4dc',hell:'rgba(255,253,246,.75)',dunkel:'rgba(128,112,82,.17)',licht:'rgba(255,250,236,.5)'};
 x.fillStyle=F.g;x.fillRect(0,0,B,H);
 const w=(pfad,farbe,blur,breite)=>{x.save();x.shadowColor=farbe;x.shadowBlur=blur*m;x.shadowOffsetX=4000*m;x.translate(-4000,0);x.lineCap='round';if(breite){x.lineWidth=breite;x.stroke(new Path2D(pfad))}else x.fill(new Path2D(pfad));x.restore()};
 const falte=(p,b)=>{w(p,F.hell,34,b);x.save();x.translate(10,13);w(p,F.dunkel,30,b*.6);x.restore()};
 if(abend){const g=x.createRadialGradient(70,60,20,70,60,820);g.addColorStop(0,'rgba(255,200,136,.22)');g.addColorStop(.45,'rgba(255,190,120,.07)');g.addColorStop(1,'rgba(10,10,14,.34)');x.fillStyle=g;x.fillRect(0,0,B,H)}
 falte('M-40 210C50 250 90 170 150 190',22);falte('M320 140C370 220 440 210 470 290',30);falte('M-30 690C70 660 130 760 240 728S380 690 480 726',34);
 falte('M260 860C320 800 380 850 460 800',24);falte('M-40 500C10 560 -6 620 40 670',26);falte('M370 560C420 610 400 690 460 740',18);
 if(!abend){w('M-60 290L270 110L340 174L-60 410Z',F.licht,26);w('M-60 460L390 210L460 272L-60 580Z','rgba(255,250,236,.42)',30);w('M250 870L480 740V820L310 930Z',F.licht,26)}
 return c};
STOFF.leinenHell=()=>bett(false);STOFF.leinenAbend=()=>bett(true);
const gewebeKachel=(abend)=>{const n=90,m=3,[c,x]=leinwand(n,n,m),r=zufall(23),h=abend?.42:1,d=abend?2.1:1;
 for(let i=0;i<n;i+=2){x.fillStyle=`rgba(255,253,244,${(.08+r()*.22)*h*(abend?.5:1)})`;x.fillRect(0,i,n,1);x.fillStyle=`rgba(${abend?'0,0,0':'94,78,50'},${r()*.09*d})`;x.fillRect(i,0,1,n)}
 for(let i=0;i<260;i++){const l=r()*7+1,px=r()*n,py=r()*n;x.fillStyle=r()<.5?`rgba(255,253,244,${.3*h*(abend?.4:1)})`:`rgba(${abend?'0,0,0,.2':'94,78,50,.12'})`;x.fillRect(px,py,l,.8);if(px+l>n)x.fillRect(px-n,py,l,.8)}
 return c};
STOFF.gewebeHell=()=>gewebeKachel(false);STOFF.gewebeAbend=()=>gewebeKachel(true);
/* feines Korn der matten Schale */
STOFF.korn=()=>{const n=96,m=3,[c,x]=leinwand(n,n,m),r=zufall(11);for(let i=0;i<5200;i++){x.fillStyle=r()<.5?`rgba(255,255,250,${r()*.13})`:`rgba(40,36,24,${r()*.11})`;x.fillRect((r()*n*2|0)/2,(r()*n*2|0)/2,.5,.5)}return c};
/* Leder: unregelmäßige Narben, nahtlos gekachelt */
STOFF.leder=()=>{const n=128,m=3,[c,x]=leinwand(n,n,m),r=zufall(37);
 for(let i=0;i<900;i++){const px=r()*n,py=r()*n,g=1.2+r()*2.4,w=r()*3;for(const dx of[-n,0,n])for(const dy of[-n,0,n]){if(px+dx<-6||px+dx>n+6||py+dy<-6||py+dy>n+6)continue;x.beginPath();x.ellipse(px+dx,py+dy,g,g*.62,w,0,7);x.strokeStyle=`rgba(62,36,14,${.05+.1*((i*7)%10)/10})`;x.lineWidth=.55;x.stroke();x.beginPath();x.ellipse(px+dx-.4,py+dy-.5,g*.7,g*.4,w,0,7);x.fillStyle='rgba(255,236,208,.05)';x.fill()}}
 return c};
/* Zweigschatten vom Fenster */
STOFF.laub=()=>{const [c,x]=leinwand(460,880,1),r=zufall(41);
 const nur=(blur,a,zeichne)=>{x.save();x.shadowColor=`rgba(74,66,42,${a})`;x.shadowBlur=blur;x.shadowOffsetX=2000;x.translate(-2000,0);x.fillStyle=x.strokeStyle='#000';zeichne();x.restore()};
 const zweig=(x0,y0,cx,cy,x1,y1,n,gr,blur,a)=>nur(blur,a,()=>{x.lineWidth=3;x.beginPath();x.moveTo(x0,y0);x.quadraticCurveTo(cx,cy,x1,y1);x.stroke();
  for(let i=1;i<=n;i++){const t=i/n,u=1-t,px=u*u*x0+2*u*t*cx+t*t*x1,py=u*u*y0+2*u*t*cy+t*t*y1,w=Math.atan2(y1-y0,x1-x0)+(i%2?1:-1)*(.7+r()*.6),l=gr*(1-t*.35)*(.7+r()*.6);
   x.save();x.translate(px,py);x.rotate(w);x.beginPath();x.moveTo(0,0);x.quadraticCurveTo(l*.5,-l*.3,l,0);x.quadraticCurveTo(l*.5,l*.3,0,0);x.fill();x.restore()}});
 zweig(490,30,390,70,280,190,13,58,9,.2);zweig(470,-10,330,20,200,30,9,46,15,.15);zweig(490,190,440,240,400,360,8,50,12,.15);zweig(-30,760,50,720,120,600,8,56,16,.13);return c};
/* Teile in 200er Einheiten wie die Gegenstände, danach zugeschnitten */
const teil=(b,h,zeichne)=>{const[c,x]=neu();zeichne(x);const o=document.createElement('canvas');o.width=b*PX;o.height=h*PX;o.getContext('2d').drawImage(c,-RAND*PX,-RAND*PX);return o};
STOFF.schloss=()=>teil(76,48,x=>{const p=rund(8,6,56,30,8);wurf(x,p,.42,3,5);koerper(x,p,MESSING(x,8,6,64,36),{d:3,blur:5});const k=rund(24,12,24,18,5);wurf(x,k,.3,1,2);koerper(x,k,MESSING(x,24,30,48,12),{d:2,blur:3});fuell(x,kreis(36,21,3),'#5f4d28');fuell(x,rund(34.7,21,2.6,6,1),'#5f4d28');for(const a of[14,58])fuell(x,kreis(a,21,2),'rgba(90,68,28,.7)')});
STOFF.griff=()=>teil(200,62,x=>{const b=P('M30 58V36Q30 16 52 16H148Q170 16 170 36V58');weich(x,b,'rgba(44,34,22,.4)',7,4,7,15);strich(x,b,lin(x,30,8,170,60,'#b8946c','#a47d57','#8c6948'),17);strich(x,b,'rgba(255,240,215,.65)',1.1,[3.4,3.4]);weich(x,P('M52 11H148'),'rgba(255,242,220,.6)',4,0,0,2.4);for(const a of[30,170]){const m=rund(a-12,38,24,22,5);wurf(x,m,.3,2,4);koerper(x,m,MESSING(x,a-12,38,a+12,60),{d:2,blur:3})}});
const zug=(f0,f1)=>()=>teil(64,104,x=>{const k=rund(16,8,32,30,9);wurf(x,k,.4,3,4);koerper(x,k,MESSING(x,16,8,48,38),{d:3,blur:4});const l=P('M24 36H40L46 84Q46 94 36 94H28Q18 94 18 84Z');wurf(x,l,.42,4,6);koerper(x,l,lin(x,18,36,46,94,f0,f1),{d:3,blur:5});koernung(x,l,360,'rgba(255,238,214,.22)','rgba(60,30,10,.2)',.9);strich(x,P('M27 44L22 84Q22 90 29 90H35Q42 90 42 84L37 44'),'rgba(255,240,220,.7)',1,[3,2.6]);strich(x,kreis(32,36,6),MESSING(x,26,30,38,42),3.4)});
STOFF.zug=zug('#bb9468','#96714b');STOFF.zugHeute=zug('#c4603f','#97391f');
STOFF.oese=()=>teil(60,60,x=>{const r=kreis(28,28,17);strich(x,r,'rgba(50,34,16,.4)',9);strich(x,r,MESSING(x,12,12,46,46),8);fuell(x,kreis(28,28,13),'#4b3825');hohl(x,kreis(28,28,13),'rgba(0,0,0,.7)',4,3,3)});
