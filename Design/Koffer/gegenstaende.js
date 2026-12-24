const PX=3.93,RAND=36,WEG=3000*PX;   /* 786 px je Gegenstand: 262 pt bei 3x */
const rnd=(s=>()=>(s=(s*16807)%2147483647)/2147483647)(19);
const neu=()=>{const c=document.createElement('canvas');c.width=c.height=(200+2*RAND)*PX;const x=c.getContext('2d');x.scale(PX,PX);x.translate(RAND,RAND);return[c,x]};
/* Zeichnung weit nach links schieben (im Gerätemaß), damit nur ihr Schatten ins Bild fällt, auch bei gedrehtem Kontext */
const beiseite=x=>{const m=x.getTransform();x.setTransform(m.a,m.b,m.c,m.d,m.e-WEG,m.f)};
const P=d=>new Path2D(d);
const kreis=(cx,cy,rx,ry=rx,dreh=0)=>{const p=new Path2D();p.ellipse(cx,cy,rx,ry,dreh,0,Math.PI*2);return p};
const rund=(x,y,w,h,r)=>{const p=new Path2D();p.roundRect(x,y,w,h,r);return p};
const lin=(x,x0,y0,x1,y1,...s)=>{const g=x.createLinearGradient(x0,y0,x1,y1);s.forEach((c,i)=>g.addColorStop(i/(s.length-1),c));return g};
const rad=(x,cx,cy,r,s)=>{const g=x.createRadialGradient(cx-r*.35,cy-r*.35,0,cx,cy,r);s.forEach((c,i)=>g.addColorStop(i/(s.length-1),c));return g};
const fuell=(x,p,f)=>{x.fillStyle=f;x.fill(p)};
const strich=(x,p,f,w=1,dash)=>{x.save();x.strokeStyle=f;x.lineWidth=w;x.lineCap='round';x.lineJoin='round';if(dash)x.setLineDash(dash);x.stroke(p);x.restore()};
/* weicher Fleck: nur der unscharfe Schatten eines Pfads wird sichtbar */
const weich=(x,p,farbe,blur,dx=0,dy=0,breite=0)=>{x.save();x.shadowColor=farbe;x.shadowBlur=blur*PX;x.shadowOffsetX=WEG+dx*PX;x.shadowOffsetY=dy*PX;beiseite(x);if(breite){x.strokeStyle='#000';x.lineWidth=breite;x.lineCap='round';x.stroke(p)}else{x.fillStyle='#000';x.fill(p)}x.restore()};
/* Schatten im Inneren der Form, entlang der Kante, die (dx,dy) abgewandt ist */
const hohl=(x,p,farbe,blur,dx,dy)=>{x.save();x.clip(p);const q=new Path2D('M-60-60H260V260H-60Z');q.addPath(p);x.shadowColor=farbe;x.shadowBlur=blur*PX;x.shadowOffsetX=WEG+dx*PX;x.shadowOffsetY=dy*PX;beiseite(x);x.fillStyle='#000';x.fill(q,'evenodd');x.restore()};
/* matter Körper: Grundfarbe, weiche Lichtkante, weiche Schattenkante */
const koerper=(x,p,f,o={})=>{fuell(x,p,f);hohl(x,p,o.dunkel||'rgba(48,36,24,.34)',o.blur||9,-(o.d||5),-(o.d||6));hohl(x,p,o.hell||'rgba(255,252,244,.55)',(o.blur||9)*.6,(o.d||5)*.6,(o.d||6)*.6)};
/* Wurf eines Teils auf darunterliegende Teile */
const wurf=(x,p,a=.24,d=5,blur=7)=>weich(x,p,`rgba(44,34,22,${a})`,blur,d,d*1.2);
const koernung=(x,p,n,hell='rgba(255,255,255,.2)',dunkel='rgba(30,20,10,.14)',g=1)=>{x.save();x.clip(p);for(let i=0;i<n;i++){x.fillStyle=i%2?hell:dunkel;x.fillRect(rnd()*200,rnd()*200,g*(.5+rnd()),g*(.5+rnd()))}x.restore()};
const gewebe=(x,p,a=.14,abstand=2.2)=>{x.save();x.clip(p);x.lineWidth=.7;for(let i=0;i<200;i+=abstand){x.strokeStyle=`rgba(255,255,255,${a*(.5+rnd())})`;x.beginPath();x.moveTo(0,i);x.lineTo(200,i+rnd()-.5);x.stroke();x.strokeStyle=`rgba(40,30,20,${a*(.3+rnd()*.7)})`;x.beginPath();x.moveTo(i,0);x.lineTo(i+rnd()-.5,200);x.stroke()}x.restore()};
const drehen=(x,w,cx=100,cy=100)=>{x.translate(cx,cy);x.rotate(w*Math.PI/180);x.translate(-cx,-cy)};
const MESSING=(x,x0,y0,x1,y1)=>lin(x,x0,y0,x1,y1,'#e2cc97','#bd9c5c','#d5ba7c','#8f733f');

const OBJ={};

/* Schlüssel mit Lederanhänger (unterkunft) */
OBJ.schluessel=x=>{
 x.save();drehen(x,14,90,148);
 const t=rund(70,120,74,48,[24,8,8,24]);wurf(x,t,.3,7,9);koerper(x,t,lin(x,70,120,144,168,'#cfa983','#a57c57'),{d:3,blur:5});koernung(x,t,900);
 strich(x,rund(75,125,64,38,[19,5,5,19]),'rgba(255,240,220,.7)',.9,[3,2.6]);
 fuell(x,kreis(86,144,5),'#5b4532');strich(x,kreis(86,144,6.8),'#c7a764',2.6);x.restore();
 const k=P('M84 140C62 160 36 150 46 124');wurfStrich(x,k,3);strich(x,k,'#b9573c',2.8);
 /* Schlüssel */
 x.save();x.translate(8,-16);drehen(x,-40);
 const bogen=new Path2D();bogen.ellipse(46,100,30,27,0,0,Math.PI*2);bogen.ellipse(47,100,17,15,0,0,Math.PI*2,true);
 const rest=new Path2D();rest.roundRect(72,93,112,13,6);rest.roundRect(76,89,8,21,3);rest.roundRect(88,91,4,17,2);rest.roundRect(153,100,11,30,[0,0,2,2]);rest.roundRect(170,100,11,36,[0,0,2,2]);rest.roundRect(160,118,8,8,1);
 const alles=new Path2D(bogen);alles.addPath(rest);
 wurf(x,alles,.3,6,7);
 koerper(x,rest,MESSING(x,72,88,120,140),{d:2.6,blur:3.5});koerper(x,bogen,MESSING(x,18,72,76,130),{d:3.4,blur:5});
 koernung(x,alles,500,'rgba(255,248,220,.3)','rgba(80,55,20,.18)',.8);
 strich(x,P('M84 96H178'),'rgba(255,250,230,.55)',1.6);x.restore();
};
function wurfStrich(x,p,w){weich(x,p,'rgba(44,34,22,.26)',4,4,6,w)}

/* Kleinbildkamera (sehen) */
OBJ.kamera=x=>{
 const band=P('M30 78C0 40 58 8 100 28S196 30 178 82');weich(x,band,'rgba(44,34,22,.22)',6,9,12,8);strich(x,band,'#a98560',7.5);strich(x,band,'rgba(255,235,205,.55)',.8,[3,3]);
 const k=rund(20,58,160,102,14);
 koerper(x,k,'#ded8cc',{d:4,blur:7});
 const leder=rund(20,86,160,60,0);x.save();x.clip(k);fuell(x,leder,lin(x,20,86,20,146,'#48463f','#34332e'));koernung(x,leder,2600,'rgba(255,255,255,.1)','rgba(0,0,0,.25)',.9);x.restore();
 hohl(x,k,'rgba(30,22,12,.3)',8,-4,-5);strich(x,P('M20 86H180M20 146H180'),'rgba(40,30,20,.35)',.8);
 for(const[px,r]of[[46,11],[164,8]]){const d=kreis(px,58,r,r*.42);wurf(x,d,.25,2,3);koerper(x,rund(px-r,50,r*2,10,3),lin(x,px-r,0,px+r,0,'#eee9de','#a7a095','#d6d0c4'),{d:2,blur:3})}
 const sucher=rund(36,66,28,15,3);fuell(x,sucher,lin(x,36,66,64,81,'#64706c','#242a28'));hohl(x,sucher,'rgba(0,0,0,.6)',3,2,2);
 fuell(x,rund(138,69,28,9,3),'#cfc8ba');fuell(x,kreis(150,73.500,2.6),'#c8553a');
 const l1=kreis(100,112,42);wurf(x,l1,.42,7,9);koerper(x,l1,lin(x,62,74,140,152,'#f1ede4','#9d968a'),{d:3,blur:5});
 koerper(x,kreis(100,112,34),'#2f302c',{d:4,blur:6,hell:'rgba(255,255,255,.18)'});
 for(let r=33;r>27;r-=2)strich(x,kreis(100,112,r),'rgba(255,255,255,.13)',.6);
 strich(x,kreis(100,112,24),'#8d877c',1.6);
 const g=kreis(100,112,20);fuell(x,g,rad(x,100,112,22,['#6f8894','#2a363d','#10171a']));
 weich(x,P('M87 108Q90 98 101 97'),'rgba(220,235,240,.85)',3,0,0,4);weich(x,kreis(108,122,3.5),'rgba(190,170,215,.7)',4);
};

/* Tasse auf Unterteller (essen) */
OBJ.tasse=x=>{
 const u=kreis(92,86,74);wurf(x,u,.2,6,12);koerper(x,u,'#f6f2ea',{d:5,blur:10,dunkel:'rgba(70,55,35,.24)'});
 strich(x,kreis(92,86,70),'#c9ab6b',1.2);hohl(x,kreis(92,86,52),'rgba(70,55,35,.2)',8,4,5);
 const h=rund(136,76,42,18,9);x.save();drehen(x,-12,136,86);wurf(x,h,.3,5,6);koerper(x,h,'#faf7f0',{d:4,blur:5});x.restore();
 const t=kreis(92,86,48);wurf(x,t,.36,9,12);koerper(x,t,'#fbf9f4',{d:4,blur:7});
 strich(x,kreis(92,86,46.500),'#c9ab6b',1.1);
 const i=kreis(92,86,40);fuell(x,i,'#e8e1d4');hohl(x,i,'rgba(70,45,20,.45)',7,5,6);
 const k=kreis(93,88,35);fuell(x,k,rad(x,93,88,38,['#c79a6c','#9a6a42','#5e3d24']));
 weich(x,P('M80 92C76 78 96 72 104 84S96 104 90 96S92 84 98 88'),'rgba(238,215,182,.8)',5,0,0,7);
 weich(x,P('M67 78Q75 62 94 61'),'rgba(255,248,235,.55)',3,0,0,2.4);
 /* Löffel und Keks */
 x.save();drehen(x,52,150,146);
 const l=new Path2D();l.roundRect(146,132,7,58,3.5);l.addPath(kreis(149.500,128,11,16));wurf(x,l,.32,5,6);koerper(x,l,MESSING(x,138,112,160,190),{d:2.5,blur:4});hohl(x,kreis(149.500,128,7,11.500),'rgba(90,65,20,.55)',4,3,3);x.restore();
 const kk=kreis(58,158,21);wurf(x,kk,.34,6,8);koerper(x,kk,rad(x,58,158,24,['#e8c690','#cf9f62','#b07f45']),{d:3,blur:6,hell:'rgba(255,235,195,.7)'});koernung(x,kk,420,'rgba(255,238,200,.35)','rgba(120,70,20,.25)',1.1);
 strich(x,kreis(58,158,13),'rgba(130,80,30,.4)',1.2,[2,3.4]);
};

/* Fernglas (aussicht) */
OBJ.fernglas=x=>{
 const riemen=P('M46 66C10 40 14 6 60 12C104 18 74 60 154 54C180 56 176 70 160 70');weich(x,riemen,'rgba(44,34,22,.2)',5,7,9,4);strich(x,riemen,'#96734f',3.6);
 const rohr=m=>{
  const auge=rund(m-19,36,38,30,8);const haupt=P(`M${m-24} 62h48l11 92c2 10-4 16-12 16h-46c-8 0-14-6-12-16z`);const ring=rund(m-37,150,74,30,11);
  const alles=new Path2D(haupt);alles.addPath(auge);alles.addPath(ring);wurf(x,alles,.3,9,12);
  koerper(x,auge,lin(x,m-19,0,m+19,0,'#53514a','#6a675e','#2e2d29'),{d:3,blur:5});strich(x,P(`M${m-18} 46h36`),'rgba(255,255,255,.2)',.8);
  koerper(x,haupt,lin(x,m-36,0,m+36,0,'#a98763','#c7a67f','#94704f','#7a5a3e'),{d:8,blur:12});koernung(x,haupt,1100,'rgba(255,240,220,.18)','rgba(60,35,10,.2)',.9);
  koerper(x,rund(m-25,58,50,11,3),MESSING(x,m-25,0,m+25,0),{d:2,blur:3});
  koerper(x,ring,lin(x,m-37,0,m+37,0,'#4b4942','#77736a','#33322d','#23221f'),{d:4,blur:6});
  for(let i=m-30;i<m+34;i+=3.4)strich(x,P(`M${i} 156v18`),'rgba(255,255,255,.1)',.9);
 };
 koerper(x,rund(78,78,44,18,6),MESSING(x,78,78,122,96),{d:3,blur:4});koerper(x,rund(82,116,36,14,5),'#4b4942',{d:3,blur:4});
 rohr(58);rohr(142);
 const rad_=rund(88,60,24,66,9);wurf(x,rad_,.3,4,5);koerper(x,rad_,lin(x,88,0,112,0,'#d9c08a','#e8d5a6','#a88950'),{d:3,blur:5});
 for(let i=80;i<108;i+=4)strich(x,P(`M90 ${i}h20`),'rgba(90,65,25,.45)',1.4);
};

/* Buch in Leinen (sehen) */
OBJ.buch=x=>{
 x.save();drehen(x,-6);
 const unterdeckel=rund(42,22,124,166,[3,7,7,3]);wurf(x,unterdeckel,.34,10,14);koerper(x,unterdeckel,'#4d5747',{d:2,blur:3});
 const schnitt=rund(46,26,116,157,2);fuell(x,schnitt,lin(x,150,26,166,190,'#e9d7a6','#b89a5c','#ddc488'));
 for(let i=0;i<6;i++){strich(x,P(`M${154+i*1.4} 28V181`),'rgba(120,92,40,.5)',.5);strich(x,P(`M46 ${172+i*1.9}H160`),'rgba(120,92,40,.45)',.5)}
 const d=rund(34,14,120,162,[4,6,6,4]);wurf(x,d,.3,3,5);koerper(x,d,lin(x,34,14,154,176,'#77836d','#616d58'),{d:2.5,blur:5,hell:'rgba(240,245,225,.45)'});gewebe(x,d,.17,1.7);
 strich(x,P('M49 15V175'),'rgba(30,38,22,.45)',1.8);strich(x,P('M51.500 15V175'),'rgba(230,240,210,.3)',.8);
 strich(x,rund(62,28,80,134,2),'#d3bc85',1.3);strich(x,rund(66,32,72,126,1),'rgba(211,188,133,.6)',.6);
 x.save();x.translate(102,78);x.strokeStyle='#dcc68f';x.lineWidth=1.3;x.stroke(P('M0-24C8-14 20-12 20 0S8 14 0 24C-8 14-20 12-20 0S-8-14 0-24Z'));x.stroke(P('M0-13L3.500-3.500L13 0L3.500 3.500L0 13L-3.500 3.500L-13 0L-3.500-3.500Z'));x.restore();
 strich(x,P('M84 122H120M90 130H114'),'#d3bc85',1.3);
 const b=P('M118 182c3 8-4 12 2 20l8-5 7 5c-6-9 2-13-2-21z');wurf(x,b,.25,3,4);koerper(x,b,'#b9573c',{d:2,blur:3});
 x.restore();
};

/* Sonnenbrille (aussicht) */
OBJ.brille=x=>{
 x.save();drehen(x,-7);
 const buegel=[P('M24 86C14 52 40 46 70 52L150 68'),P('M176 86C186 48 156 42 128 50L58 68')];
 for(const b of buegel){weich(x,b,'rgba(44,34,22,.2)',5,9,14,7);strich(x,b,'#5d4332',7.5);strich(x,b,'rgba(230,190,150,.3)',1.4)}
 const rahmen=P('M16 88C16 74 34 70 54 70S92 74 92 86C92 116 78 140 53 140S16 118 16 88ZM108 86C108 74 126 70 146 70S184 74 184 88C184 118 172 140 147 140S108 116 108 86Z');
 const steg=P('M88 88Q100 76 112 88');
 const glas=P('M25 90C25 80 40 78 54 78S83 80 83 89C83 112 71 131 53 131S25 112 25 90ZM117 89C117 80 132 78 146 78S175 80 175 90C175 112 165 131 147 131S117 112 117 89Z');
 wurf(x,rahmen,.34,10,14);weich(x,steg,'rgba(44,34,22,.3)',8,10,14,6);
 strich(x,steg,'#6a4c38',6.500);
 koerper(x,rahmen,lin(x,16,70,184,140,'#7a5941','#4f3828','#8a6446'),{d:2.6,blur:4,hell:'rgba(255,225,190,.5)'});
 x.save();x.clip(rahmen);for(let i=0;i<46;i++)weich(x,kreis(16+rnd()*168,68+rnd()*74,2+rnd()*5,1.5+rnd()*3,rnd()*3),rnd()<.6?'rgba(30,15,5,.6)':'rgba(214,160,100,.5)',4);x.restore();
 fuell(x,glas,lin(x,0,78,0,132,'#424a44','#6f776b','#aab09c'));hohl(x,glas,'rgba(10,15,10,.55)',5,3,4);
 x.save();x.clip(glas);weich(x,P('M20 128L70 70M112 128L162 70'),'rgba(255,255,255,.3)',6,0,0,12);x.restore();
 for(const px of[20,180])fuell(x,kreis(px,88,2.6),'#cdb377');
 x.restore();
};

/* Schlafmaske (flug) */
OBJ.maske=x=>{
 const band=P('M28 92C-6 34 58 14 100 30S204 32 172 94');weich(x,band,'rgba(44,34,22,.2)',6,8,12,7);strich(x,band,'#8b947f',7);for(let i=0;i<3;i++)strich(x,band,'rgba(255,255,255,.18)',.7,[1.6,4+i]);
 const m=P('M18 100C18 72 44 68 68 72C86 75 90 84 100 84S114 75 132 72C156 68 182 72 182 100C182 132 162 148 138 148C116 148 112 126 100 126S84 148 62 148C38 148 18 132 18 100Z');
 wurf(x,m,.32,9,13);koerper(x,m,lin(x,30,70,160,150,'#b9c1af','#99a28d'),{d:9,blur:16,dunkel:'rgba(40,50,30,.36)',hell:'rgba(250,255,240,.55)'});gewebe(x,m,.12,1.6);
 x.save();x.translate(100,108);x.scale(.89,.84);x.translate(-100,-108);strich(x,m,'rgba(255,255,250,.75)',1,[3.4,3]);x.restore();
 weich(x,P('M44 94q14 9 28 0M128 94q14 9 28 0'),'rgba(60,70,50,.35)',3,0,0,1.8);
};

/* Strohhut (aussicht) */
OBJ.hut=x=>{
 const krempe=kreis(100,100,92);wurf(x,krempe,.3,11,16);koerper(x,krempe,rad(x,100,100,110,['#ead9b2','#dcc596','#c4a972']),{d:4,blur:8});
 const flecht=(cx,cy,r0,r1)=>{for(let r=r0;r<r1;r+=4.4){strich(x,kreis(cx,cy,r),'rgba(125,95,45,.34)',1,[4.5,2.4]);strich(x,kreis(cx,cy,r+1.800),'rgba(255,245,215,.5)',1,[3,3.6])}};
 flecht(100,100,52,90);koernung(x,krempe,1800,'rgba(255,245,215,.3)','rgba(110,80,30,.2)',.9);
 const kopf=kreis(100,98,50);wurf(x,kopf,.46,11,15);koerper(x,kopf,rad(x,100,98,60,['#efe0bc','#dfc797','#bfa26c']),{d:6,blur:14});
 flecht(100,96,3,36);
 const band=new Path2D();band.addPath(kreis(100,98,50));const loch=kreis(100,97,39.500);band.addPath(loch);
 x.save();x.clip(band,'evenodd');fuell(x,kreis(100,98,50),lin(x,50,48,150,148,'#57594e','#383a31'));for(let r=41;r<50;r+=2)strich(x,kreis(100,98,r),'rgba(255,255,255,.1)',.6);hohl(x,kopf,'rgba(20,20,10,.5)',9,-5,-6);x.restore();
 for(const b of[P('M138 126l22 30-9-2-5 8-18-28z'),P('M142 122l32 14-9 4 1 9-32-18z')]){wurf(x,b,.3,4,6);koerper(x,b,'#46483e',{d:2,blur:4,hell:'rgba(255,255,255,.2)'})}
 const kn=rund(128,115,18,16,6);wurf(x,kn,.3,3,4);koerper(x,kn,'#505247',{d:2,blur:4,hell:'rgba(255,255,255,.25)'});
};

/* Besteck in Leinenserviette (essen) */
OBJ.besteck=x=>{
 x.save();drehen(x,13);
 const tuch=rund(52,30,92,142,6);wurf(x,tuch,.3,8,11);koerper(x,tuch,lin(x,52,30,144,172,'#b4bca9','#98a18d'),{d:3,blur:7,hell:'rgba(250,255,240,.5)'});gewebe(x,tuch,.16,1.6);
 strich(x,rund(58,36,80,130,3),'rgba(255,255,248,.6)',.9,[3,3]);
 const stahl=(p,x0,x1)=>{wurf(x,p,.36,5,6);koerper(x,p,lin(x,x0,0,x1,0,'#d9cfb6','#f3ecd9','#b2a380','#8f8264'),{d:2,blur:3})};
 const gabel=P('M68 46h3v24h3V46h3.500v24h3V46h3.500v24h3V46h3v30q0 12-8 14l3 84a5 5 0 0 1-10 0l3-84q-8-2-8-14z');stahl(gabel,66,92);
 const messer=P('M100 46q14 14 9 56l-2 6 3 66a5 5 0 0 1-11 0l1-68z');stahl(messer,96,114);
 const loeffel=new Path2D();loeffel.addPath(kreis(128,64,12,19));loeffel.addPath(P('M125 80h6l3 94a6 6 0 0 1-12 0z'));stahl(loeffel,114,142);hohl(x,kreis(128,63,8,14),'rgba(90,75,40,.5)',5,3,4);
 const band=rund(46,112,104,34,3);wurf(x,band,.34,3,5);koerper(x,band,lin(x,46,112,150,146,'#efe9da','#ddd4bf'),{d:2,blur:4});gewebe(x,band,.2,1.6);
 strich(x,P('M50 118H146M50 140H146'),'rgba(120,104,70,.45)',.9,[3,3]);x.restore();
};

/* Trinkflasche (essen) */
OBJ.flasche=x=>{
 x.save();drehen(x,34);
 const schlaufe=P('M88 34C62 -4 138 -4 112 34');weich(x,schlaufe,'rgba(44,34,22,.3)',5,7,10,8);strich(x,schlaufe,'#a57e59',7.500);strich(x,schlaufe,'rgba(255,235,205,.55)',.9,[3,3]);
 const rumpf=P('M88 44H112C112 56 134 58 134 76V174C134 184 126 190 116 190H84C74 190 66 184 66 174V76C66 58 88 56 88 44Z');
 const deckel=rund(84,22,32,26,5);
 const alles=new Path2D(rumpf);alles.addPath(deckel);wurf(x,alles,.36,11,14);
 koerper(x,rumpf,lin(x,66,0,134,0,'#d3cbb8','#f4efe2','#e2dac7','#b7ad97'),{d:4,blur:9});koernung(x,rumpf,700,'rgba(255,255,250,.3)','rgba(110,95,65,.14)',.8);
 weich(x,P('M80 76V172'),'rgba(255,255,252,.85)',5,0,0,5);
 koerper(x,deckel,lin(x,84,0,116,0,'#ad8a64','#d3b48c','#94714f'),{d:2,blur:4});for(let i=89;i<114;i+=5)strich(x,P(`M${i} 25v20`),'rgba(80,55,30,.35)',.9);
 const bd=rund(66,112,68,30,0);x.save();x.clip(rumpf);fuell(x,bd,lin(x,66,0,134,0,'#8f9984','#aab39f','#6f7964'));x.restore();
 x.restore();
};

/* Notizheft mit Stift (sehen) */
OBJ.heft=x=>{
 x.save();drehen(x,-7,90,100);
 const seiten=rund(40,30,108,146,[4,10,10,4]);wurf(x,seiten,.34,9,12);koerper(x,seiten,'#efe8d8',{d:2,blur:3});
 for(let i=0;i<5;i++)strich(x,P(`M46 ${169+i*1.5}H142M${141+i*1.5} 34V170`),'rgba(130,110,70,.4)',.5);
 const d=rund(36,24,106,144,[5,11,11,5]);wurf(x,d,.3,2,4);koerper(x,d,lin(x,36,24,142,168,'#c6a37c','#a8845f'),{d:3,blur:6,hell:'rgba(255,235,205,.5)'});koernung(x,d,2000,'rgba(255,238,214,.2)','rgba(80,50,20,.18)',.9);
 strich(x,P('M48 26V166'),'rgba(80,52,26,.35)',1.4);
 const b=rund(112,22,11,149,2);wurf(x,b,.3,3,3);koerper(x,b,'#5d6553',{d:2,blur:3});
 strich(x,rund(60,58,40,20,3),'rgba(255,240,215,.65)',.9);strich(x,P('M67 68h26'),'rgba(255,240,215,.65)',.9);x.restore();
 x.save();drehen(x,24,160,110);
 const s=P('M154 44h12v118l-6 20-6-20z');wurf(x,s,.36,6,7);koerper(x,s,lin(x,154,0,166,0,'#e7d6ae','#f7ebc8','#c7ae78'),{d:2,blur:3});
 fuell(x,P('M154 162h12l-6 20z'),'#e3c7a0');fuell(x,P('M157.500 173h5l-2.500 9z'),'#3b3b34');fuell(x,rund(154,44,12,14,1),'#b9573c');strich(x,P('M154 61h12M154 65h12'),'#9a8450',1.6);x.restore();
};

/* Stofftasche (shopping) */
OBJ.tasche=x=>{
 x.save();drehen(x,9);
 for(const[p,a]of[['M70 82C56 12 112 6 112 80',.3],['M92 84C92 20 156 24 134 86',.36]]){const q=P(p);weich(x,q,`rgba(44,34,22,${a})`,5,7,10,9);strich(x,q,'#c9b994',9);strich(x,q,'rgba(255,250,232,.7)',.9,[3,3])}
 const t=P('M46 68L156 70L162 180Q104 188 40 180Z');wurf(x,t,.34,10,14);koerper(x,t,lin(x,40,68,162,184,'#e9dfc6','#d2c5a6'),{d:6,blur:12,hell:'rgba(255,252,238,.7)'});gewebe(x,t,.22,1.8);
 strich(x,P('M47 78L155 80'),'rgba(120,102,64,.5)',.9,[3,3]);
 weich(x,P('M62 92Q70 130 56 172M142 98Q134 138 148 168'),'rgba(110,92,56,.3)',7,0,0,4);weich(x,P('M68 92Q76 130 62 172'),'rgba(255,252,238,.8)',5,0,0,3);
 const e=rund(86,118,30,20,3);wurf(x,e,.2,2,3);koerper(x,e,'#8f9984',{d:1.5,blur:3});strich(x,P('M92 128h18'),'rgba(255,255,248,.8)',1.2);x.restore();
};

/* Lederbörse mit Reißverschluss (shopping) */
OBJ.boerse=x=>{
 x.save();drehen(x,-12);
 const t=P('M38 76Q40 62 56 62H144Q160 62 162 76L170 140Q170 156 150 156H50Q30 156 30 140Z');wurf(x,t,.34,9,12);koerper(x,t,lin(x,30,62,170,156,'#c49d75','#9d7954'),{d:8,blur:14,hell:'rgba(255,232,200,.55)'});koernung(x,t,2200,'rgba(255,238,214,.22)','rgba(80,48,18,.2)',.9);
 const rv=P('M42 79Q100 71 158 79');strich(x,rv,'rgba(70,44,20,.55)',7);strich(x,rv,'#d8c28a',3.4,[2,1.6]);
 strich(x,P('M40 90Q100 82 160 90'),'rgba(255,238,212,.65)',.9,[3,3]);
 const z=P('M140 80l20 30a7 7 0 0 1-11 8l-14-35z');wurf(x,z,.36,4,6);koerper(x,z,'#8a6646',{d:2,blur:3});const r=kreis(139,80,6);strich(x,r,MESSING(x,132,72,146,88),3);
 const k=kreis(64,128,9);wurf(x,k,.3,2,3);koerper(x,k,MESSING(x,55,119,73,137),{d:2,blur:3});x.restore();
};

/* Kulturbeutel (unterkunft) */
OBJ.kultur=x=>{
 x.save();drehen(x,-8);
 const griff=P('M76 64C74 26 126 26 124 64');weich(x,griff,'rgba(44,34,22,.3)',5,7,10,8);strich(x,griff,'#a57e59',8);strich(x,griff,'rgba(255,238,212,.6)',.8,[3,3]);
 const t=P('M26 84C26 68 38 58 56 58H144C162 58 174 68 174 84L180 144C180 160 170 166 156 166H44C30 166 20 160 20 144Z');wurf(x,t,.36,10,14);koerper(x,t,lin(x,20,58,180,166,'#a6ae99','#848e78'),{d:10,blur:18,hell:'rgba(248,255,235,.5)',dunkel:'rgba(34,42,24,.42)'});gewebe(x,t,.17,1.6);
 const boden=P('M23 130H177L180 144C180 160 170 166 156 166H44C30 166 20 160 20 144Z');x.save();x.clip(t);wurf(x,boden,.3,0,4);koerper(x,boden,lin(x,20,130,180,166,'#bd976f','#9a764f'),{d:4,blur:8});koernung(x,boden,700,'rgba(255,238,214,.2)','rgba(80,48,18,.2)',.9);x.restore();
 const rv=P('M34 80Q100 64 166 80');strich(x,rv,'rgba(30,36,22,.55)',7);strich(x,rv,'#d8c28a',3.4,[2,1.6]);
 strich(x,P('M26 137H176'),'rgba(255,238,212,.65)',.9,[3,3]);
 const z=P('M48 76l-14 30a6 6 0 0 0 10 6l12-34z');wurf(x,z,.36,4,6);koerper(x,z,'#a57e59',{d:2,blur:3});strich(x,kreis(52,75,5.500),MESSING(x,46,69,58,81),2.8);
 x.restore();
};

/* gefalteter Zettel (idee) */
OBJ.zettel=x=>{
 x.save();drehen(x,-9);
 const b=P('M46 42L154 36L162 160L52 168Z');wurf(x,b,.3,8,11);koerper(x,b,'#f7f3e8',{d:2,blur:4});
 fuell(x,P('M46 42L100 39L107 164L52 168Z'),'rgba(150,132,96,.1)');weich(x,P('M100 39L107 164'),'rgba(100,82,50,.4)',4,0,0,2);weich(x,P('M104 40L111 163'),'rgba(255,255,252,.9)',3,0,0,2.4);weich(x,P('M49 104L158 97'),'rgba(100,82,50,.34)',4,0,0,2);weich(x,P('M50 108L159 101'),'rgba(255,255,252,.9)',3,0,0,2.4);
 for(const p of['M62 62q8-9 13 0t13-2 11 1','M64 80q10-5 20 0t24-3','M65 122q9-7 16 0t18-2 14 1t16-2','M67 140q12-6 24-1t20-1'])strich(x,P(p),'#5c604f',1.8);
 koernung(x,b,700,'rgba(255,255,255,.5)','rgba(120,100,60,.16)');
 const k=rund(84,26,44,22,2);x.save();drehen(x,7,106,37);wurf(x,k,.18,2,3);fuell(x,k,'rgba(194,89,58,.72)');x.restore();x.restore();
};

/* Karteikarte mit Büroklammer (idee) */
OBJ.klammer=x=>{
 x.save();drehen(x,8);
 x.save();drehen(x,-9);const u=rund(34,52,134,108,4);wurf(x,u,.26,6,9);koerper(x,u,'#cfd4c4',{d:2,blur:3});x.restore();
 const k=rund(32,48,134,104,4);wurf(x,k,.3,7,10);koerper(x,k,'#f8f4ea',{d:2,blur:4});
 strich(x,P('M32 74H166'),'rgba(194,89,58,.6)',1.2);for(let y=90;y<150;y+=15)strich(x,P(`M40 ${y}H158`),'rgba(110,125,110,.35)',.8);
 for(const p of['M46 66q9-9 15 0t14-2 12 1','M46 87q10-6 18 0t22-2 16 0','M46 102q8-5 15 0t17-2'])strich(x,P(p),'#55594a',1.8);
 koernung(x,k,600,'rgba(255,255,255,.5)','rgba(120,100,60,.14)');
 const kl=P('M128 62V34a11 11 0 0 1 22 0V78a8 8 0 0 1-16 0V40a3.500 3.500 0 0 1 7 0V70');wurfStrich(x,kl,4);strich(x,kl,MESSING(x,128,22,154,86),4);x.restore();
};

/* Kopfhörer (flug) */
OBJ.hoerer=x=>{
 x.save();drehen(x,-14);
 const buegel=P('M46 120C28 8 172 8 154 120');weich(x,buegel,'rgba(44,34,22,.34)',6,9,13,16);strich(x,buegel,'#a98761',17);strich(x,buegel,'rgba(255,236,208,.6)',1,[3,3]);
 weich(x,P('M50 76C60 42 82 32 100 32'),'rgba(255,238,210,.5)',4,0,0,4);
 for(const[px,m]of[[46,1],[154,-1]]){
  const st=rund(px-6,96,12,34,5);wurf(x,st,.3,4,5);koerper(x,st,MESSING(x,px-6,0,px+6,0),{d:2,blur:3});
  const polster=rund(px+m*6-18,112,36,66,17);wurf(x,polster,.36,9,12);koerper(x,polster,'#8f9984',{d:6,blur:10,hell:'rgba(250,255,240,.4)'});
  const s=rund(px-m*5-23,108,46,74,22);wurf(x,s,.3,5,8);koerper(x,s,lin(x,px-24,108,px+24,182,'#f6f1e4','#d8cfba'),{d:7,blur:13});
  strich(x,rund(px-m*5-14,119,28,52,13),'rgba(150,132,96,.5)',1.2);fuell(x,kreis(px-m*5,145,4),'#b39455');
 }
 x.restore();
};

/* Kompassgehäuse, die Nadel dreht die Oberfläche */
OBJ.kompass=x=>{
 const oese=kreis(100,17,13);wurfStrich(x,oese,6);strich(x,oese,MESSING(x,87,4,113,30),6);
 const g=kreis(100,108,82);wurf(x,g,.36,10,14);koerper(x,g,MESSING(x,30,40,170,180),{d:5,blur:9});
 const z=kreis(100,108,68);fuell(x,z,'#f6f2e6');hohl(x,z,'rgba(80,60,25,.45)',10,6,8);
 x.save();x.translate(100,108);for(let i=0;i<60;i++){x.rotate(Math.PI/30);strich(x,P(`M0 -62V${i%15===14?-48:-56}`),i%15===14?'#4a4d40':'rgba(74,77,64,.45)',i%15===14?2.2:1)}x.restore();
 fuell(x,P('M100 49l6 11h-12z'),'#c2593a');strich(x,kreis(100,108,30),'rgba(150,132,96,.35)',1);
};

/* ---------- Fertigbilder mit langem, zartem Schatten ---------- */
const BILD={};
function bildVon(id){
 if(BILD[id])return BILD[id];
 const[c,x]=neu();OBJ[id](x);
 const o=document.createElement('canvas');o.width=o.height=200*PX;const y=o.getContext('2d');
 const k=.84,s=c.width*k,v=(o.width-200*PX*k)/2-6*PX-RAND*PX*k;   /* etwas Luft für den Schatten */
 const schatten=(dx,dy,blur,a)=>{y.save();y.shadowColor=`rgba(52,42,28,${a})`;y.shadowBlur=blur*PX;y.shadowOffsetX=WEG+dx*PX;y.shadowOffsetY=dy*PX;y.drawImage(c,v-WEG,v,s,s);y.restore()};
 schatten(10,15,14,.24);schatten(3,4,5,.24);
 y.drawImage(c,v,v,s,s);
 return BILD[id]=o;
}
