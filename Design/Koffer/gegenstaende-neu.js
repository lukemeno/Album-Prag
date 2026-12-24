/* Weitere Gegenstände in derselben Zeichenart: matt, senkrecht von oben, Tageslicht von links oben. */

/* Schale mit Stäbchen (essen) */
OBJ.schale=x=>{
 const a=kreis(96,104,82);wurf(x,a,.32,9,13);koerper(x,a,lin(x,20,30,170,180,'#7f8d86','#64726c'),{d:5,blur:10,hell:'rgba(235,250,240,.45)'});koernung(x,a,1500,'rgba(255,255,255,.16)','rgba(20,30,25,.16)',.9);
 strich(x,kreis(96,104,79),'rgba(240,230,205,.6)',1.6);
 const i=kreis(96,104,69);fuell(x,i,'#e9e2d2');hohl(x,i,'rgba(60,45,25,.5)',10,7,9);
 const b=kreis(97,106,61);fuell(x,b,rad(x,97,106,66,['#dcb27c','#c08a50','#93602f']));
 x.save();x.clip(b);
 for(let k=0;k<13;k++){const r=12+k*3.3,w=-.5+k*.41,q=new Path2D();q.arc(84+(k%3)*4,108+(k%4)*3,r,w,w+2.5+(k%3)*.5);weich(x,q,'rgba(80,45,15,.4)',2,1,1.6,3.4);strich(x,q,k%2?'#f3dfb4':'#e9cf9b',3.2)}
 x.restore();
 const ei=kreis(124,92,19,16,.4);wurf(x,ei,.34,3,4);koerper(x,ei,'#faf5e8',{d:2.5,blur:4});const d=kreis(124,92,9.500,8.500,.4);koerper(x,d,rad(x,124,92,12,['#f6b956','#e18a2c']),{d:1.5,blur:3});
 for(const[px,py,w]of[[78,142,.3],[92,150,-.5],[108,146,.8],[122,136,-.2],[70,130,1.1]]){const r=new Path2D();r.ellipse(px,py,5.4,3.6,w,0,7);wurf(x,r,.3,1.5,2);koerper(x,r,'#7f9a5c',{d:1,blur:2});strich(x,r,'rgba(235,245,205,.6)',.9)}
 for(const[a1,b1]of[[150,162],[160,172]]){const s=P(`M${a1-4} 14L${b1-1} 188L${b1+4} 188L${a1+3} 13Z`);wurf(x,s,.4,6,7);koerper(x,s,lin(x,a1-6,0,b1+6,0,'#8d5e3d','#b98357','#7a4f32'),{d:1.6,blur:2.5});strich(x,P(`M${a1-2} 40h6M${a1-1.500} 46h6`),'#d8bd86',1.4)}
};

/* Eis in der Waffel (essen) */
OBJ.eis=x=>{
 x.save();drehen(x,24,100,100);
 const w=P('M64 92L136 92L104 192Q100 198 96 192Z');wurf(x,w,.34,8,11);koerper(x,w,lin(x,64,92,136,150,'#e3b878','#c08e4f'),{d:4,blur:8,hell:'rgba(255,236,200,.6)'});
 x.save();x.clip(w);for(let i=-10;i<16;i++){strich(x,P(`M${40+i*11} 88l60 120`),'rgba(120,74,26,.38)',1.4);strich(x,P(`M${40+i*11} 208l60 -120`),'rgba(120,74,26,.38)',1.4);strich(x,P(`M${41.500+i*11} 88l60 120`),'rgba(255,238,200,.4)',.7)}x.restore();
 const kugel=(cx,cy,r,f)=>{const k=new Path2D();for(let i=0;i<=26;i++){const a=i/26*Math.PI*2,q=r*(1+Math.sin(a*7+cx)*.022+Math.sin(a*3+cy)*.02);k[i?'lineTo':'moveTo'](cx+Math.cos(a)*q,cy+Math.sin(a)*q*.94)}k.closePath();wurf(x,k,.34,5,7);koerper(x,k,rad(x,cx,cy,r*1.25,f),{d:6,blur:11,dunkel:'rgba(90,40,30,.28)'});koernung(x,k,520,'rgba(255,255,255,.4)','rgba(120,60,40,.14)',1.3);weich(x,P(`M${cx-r*.55} ${cy-r*.2}Q${cx-r*.3} ${cy-r*.7} ${cx+r*.2} ${cy-r*.68}`),'rgba(255,255,250,.75)',5,0,0,5)};
 kugel(122,72,33,['#f7efdc','#ecdcb8','#d3bb8b']);kugel(78,70,34,['#efc6b8','#dca393','#bd7f6f']);kugel(100,38,32,['#dfe3c9','#c3cba3','#9da67c']);
 x.restore();
};

/* Glas mit Orangenscheibe (essen, abends) */
OBJ.glas=x=>{
 const u=rund(26,30,148,148,10);x.save();drehen(x,8);wurf(x,u,.26,8,12);koerper(x,u,'#cfd3c2',{d:3,blur:6});gewebe(x,u,.2,1.8);strich(x,rund(33,37,134,134,6),'rgba(255,255,246,.75)',1,[3,3]);x.restore();
 const g=kreis(98,100,60);weich(x,g,'rgba(168,70,30,.30)',16,13,18);wurf(x,g,.3,7,10);fuell(x,g,'rgba(244,244,238,.88)');hohl(x,g,'rgba(70,70,60,.35)',6,-3,-4);
 const f=kreis(98,100,51);fuell(x,f,rad(x,98,100,58,['#eb8f52','#d56a35','#a9431f']));hohl(x,f,'rgba(80,20,5,.5)',8,5,6);
 for(const[px,py,w,s]of[[78,86,.3,26],[116,118,-.5,24]]){x.save();x.translate(px,py);x.rotate(w);const e=rund(-s/2,-s/2,s,s,6);weich(x,e,'rgba(80,20,5,.4)',4,3,4);fuell(x,e,lin(x,-s/2,-s/2,s/2,s/2,'rgba(255,236,220,.75)','rgba(240,170,130,.42)','rgba(255,240,226,.6)'));strich(x,rund(-s/2+3,-s/2+3,s-6,s-6,4),'rgba(255,252,246,.65)',1.2);x.restore()}
 x.save();x.translate(122,78);x.rotate(.5);const o=kreis(0,0,27);wurf(x,o,.35,4,5);koerper(x,o,'#e58a2f',{d:2,blur:4});fuell(x,kreis(0,0,23.500),'#f8e2b9');for(let i=0;i<9;i++){x.save();x.rotate(i*Math.PI*2/9);const s=P('M0 -3L6.500 -18Q0 -23 -6.500 -18Z');fuell(x,s,lin(x,0,-22,0,-3,'#f0a044','#f7bf6c'));x.restore()}x.restore();
 strich(x,g,'rgba(255,255,252,.9)',2);weich(x,P('M50 82Q60 56 90 48'),'rgba(255,255,255,.95)',3,0,0,3.4);weich(x,P('M144 122Q136 144 112 151'),'rgba(255,255,255,.6)',3,0,0,2.4);
 const h=P('M60 176L152 30');wurfStrich(x,h,4);strich(x,h,'#efe9da',5);strich(x,h,'#b9573c',5,[7,11]);strich(x,P('M59 174L150 29'),'rgba(255,255,255,.55)',1.2);
};

/* Brot auf Papier (essen) */
OBJ.hoernchen=x=>{
 x.save();drehen(x,-10);const p=P('M30 48L168 36L174 160L40 172Z');wurf(x,p,.24,7,10);koerper(x,p,'#f3ecdc',{d:2,blur:4});weich(x,P('M98 42L108 166M34 108L171 98'),'rgba(120,100,60,.28)',3,0,0,1.6);x.restore();
 const k=P('M26 128C18 84 58 44 102 46C148 48 184 88 174 134C171 146 160 146 156 136C150 116 134 104 114 102C90 100 66 110 52 134C46 146 30 144 26 128Z');
 wurf(x,k,.4,9,12);koerper(x,k,rad(x,96,84,110,['#edc27c','#d1934a','#9d6126']),{d:9,blur:15,dunkel:'rgba(80,38,8,.45)',hell:'rgba(255,238,196,.7)'});
 x.save();x.clip(k);for(const q of['M50 60Q66 84 58 128','M74 44Q86 72 78 118','M102 40Q104 70 102 112','M130 46Q120 74 126 116','M156 66Q138 86 146 128']){weich(x,P(q),'rgba(94,46,10,.6)',5,2.500,2,5);weich(x,P(q),'rgba(255,232,180,.75)',4,-2.500,-1,2.600)}x.restore();
 koernung(x,k,900,'rgba(255,240,205,.3)','rgba(100,50,10,.2)',1.1);
};

/* Zwei Eintrittskarten (sehen) */
OBJ.karten=x=>{
 const karte=(w,f,band)=>{x.save();drehen(x,w);const k=P('M22 66H178V88A11 11 0 0 0 178 110V134H22V110A11 11 0 0 0 22 88Z');wurf(x,k,.32,7,9);koerper(x,k,f,{d:2,blur:4});koernung(x,k,900,'rgba(255,255,255,.4)','rgba(100,80,40,.14)');
  strich(x,P('M136 68V132'),'rgba(70,60,40,.5)',1.2,[2.4,4]);
  if(band){fuell(x,rund(34,78,88,4,1),'#a8462e');for(const[y,l]of[[92,72],[101,84],[110,58]])strich(x,P(`M36 ${y}h${l}`),'rgba(60,62,50,.55)',1.7);strich(x,P('M36 122h40'),'rgba(60,62,50,.35)',1.3);x.save();x.translate(157,100);x.rotate(Math.PI/2);fuell(x,rund(-24,-9,48,18,1),'rgba(255,255,255,0)');for(let i=0;i<20;i++)fuell(x,rund(-22+i*2.2,-8,(i*7%3)*.5+.6,16,0),'#4b4d42');x.restore()}
  strich(x,P('M27 71H132M27 129H132'),'rgba(168,70,46,.35)',.8);x.restore()};
 karte(17,'#cbd0bf',false);karte(-9,'#f6efde',true);
};

/* Gefalteter Stadtplan, ohne echten Ort (sehen) */
OBJ.plan=x=>{
 x.save();drehen(x,-6);
 const t=[[18,40],[58,32],[98,40],[138,32]];const ganz=P('M18 40L58 32L98 40L138 32L182 40V160L138 152L98 160L58 152L18 160Z');wurf(x,ganz,.34,9,12);koerper(x,ganz,'#efe9d8',{d:2,blur:4});
 x.save();x.clip(ganz);fuell(x,P('M18 118C54 96 78 130 108 112S150 92 184 104V126C152 112 130 134 106 134S58 122 18 142Z'),'#b9cbd0');fuell(x,P('M122 40q30 6 46 26q-16 18-40 12t-6-38z'),'#c3cdb0');fuell(x,P('M24 52q18-4 26 8t-6 22q-18 2-22-8z'),'#c3cdb0');
 for(const p of['M18 74L184 58','M40 30L62 164','M92 30L84 164','M128 30L146 164','M18 98L116 84L184 92','M106 84L110 166','M18 148L70 142'])strich(x,P(p),'#fffdf6',4.200),strich(x,P(p),'rgba(150,132,96,.32)',.7);
 strich(x,P('M50 92C62 84 66 72 86 70S118 78 128 88'),'#a8462e',2.400,[5,4]);x.restore();
 for(const[a,b]of[[58,1],[98,-1],[138,1]]){x.save();x.clip(ganz);weich(x,P(`M${a} 30V164`),b>0?'rgba(255,255,250,.95)':'rgba(90,74,44,.5)',4,-2,0,2.400);weich(x,P(`M${a} 30V164`),b>0?'rgba(90,74,44,.42)':'rgba(255,255,250,.8)',5,3,0,2.400);x.restore()}
 x.save();x.clip(ganz);weich(x,P('M18 98L58 92L98 100L138 92L184 100'),'rgba(90,74,44,.35)',4,0,1,1.800);x.restore();
 const n=P('M128 88c-9-12-12-17-12-23a12 12 0 0 1 24 0c0 6-3 11-12 23z');wurf(x,n,.36,3,4);koerper(x,n,'#b9573c',{d:2,blur:3});fuell(x,kreis(128,65,4.400),'#f7f1e2');x.restore();
};

/* Ansichtskarte ohne Ortsbezug (aussicht) */
OBJ.postkarte=x=>{
 x.save();drehen(x,9);const h=rund(28,56,144,100,3);wurf(x,h,.3,6,9);koerper(x,h,'#d9c9a8',{d:2,blur:3});x.restore();
 x.save();drehen(x,-7);const k=rund(24,50,150,104,3);wurf(x,k,.34,8,11);koerper(x,k,'#f8f4e9',{d:2,blur:3});
 const b=rund(31,57,136,90,1);x.save();x.clip(b);fuell(x,b,lin(x,0,57,0,147,'#e9d3b6','#eadfc9','#cfd8d2'));fuell(x,kreis(126,82,11),'#d9764a');
 fuell(x,P('M31 112C52 86 70 82 88 100S124 88 140 96S160 88 167 92V150H31Z'),'#a9b8b1');fuell(x,P('M31 124C60 104 84 112 104 122S150 108 167 118V150H31Z'),'#84958c');fuell(x,P('M31 136C64 124 96 138 122 132S156 132 167 130V150H31Z'),'#5f7168');x.restore();
 koernung(x,k,700,'rgba(255,255,255,.35)','rgba(90,70,40,.12)');strich(x,b,'rgba(110,94,60,.25)',.6);x.restore();
};

/* Jakobsmuschel (wasser) */
OBJ.muschel=x=>{
 const m=P('M100 178C92 178 86 172 84 164C46 158 16 124 20 84C24 44 60 20 100 20S176 44 180 84C184 124 154 158 116 164C114 172 108 178 100 178Z');
 const w=new Path2D();const N=11;for(let i=0;i<=N;i++){const a=Math.PI*(1.12+(i/N)*.76)+0,rx=80,ry=80;const x0=100+Math.cos(a)*rx,y0=100+Math.sin(a)*ry;if(!i)w.moveTo(x0,y0);else{const am=Math.PI*(1.12+((i-.5)/N)*.76);w.quadraticCurveTo(100+Math.cos(am)*90,100+Math.sin(am)*90,x0,y0)}}
 const s=new Path2D();s.moveTo(82,168);const pts=[];for(let i=0;i<=12;i++){const a=-Math.PI*(1.10)+ (i/12)*Math.PI*1.20;pts.push([100+Math.cos(a)*82,98+Math.sin(a)*80,a])}
 s.lineTo(pts[0][0],pts[0][1]);for(let i=1;i<pts.length;i++){const am=(pts[i][2]+pts[i-1][2])/2;s.quadraticCurveTo(100+Math.cos(am)*94,98+Math.sin(am)*92,pts[i][0],pts[i][1])}s.lineTo(118,168);s.closePath();
 const fuss=P('M68 156Q100 148 132 156L128 178Q100 186 72 178Z');wurf(x,fuss,.32,7,9);koerper(x,fuss,'#d9a98f',{d:3,blur:6});
 wurf(x,s,.36,9,12);koerper(x,s,rad(x,100,150,150,['#f4dccb','#eec3ab','#d99a80']),{d:7,blur:13,dunkel:'rgba(120,60,40,.35)'});
 x.save();x.clip(s);for(let i=0;i<=12;i++){const p=pts[i];weich(x,P(`M100 170L${p[0]} ${p[1]}`),'rgba(140,72,48,.42)',3,1.400,1,2);weich(x,P(`M100 170L${p[0]} ${p[1]}`),'rgba(255,246,236,.85)',3,-3,-1,2.400)}
 for(const r of[46,66,82])strich(x,P(`M${100-r} ${168-r*.55}A${r} ${r} 0 0 1 ${100+r} ${168-r*.55}`),'rgba(170,96,70,.16)',2.400);x.restore();koernung(x,s,700,'rgba(255,255,255,.35)','rgba(130,70,50,.12)');
};

/* Gerolltes Badetuch (wasser) */
OBJ.tuch=x=>{
 x.save();drehen(x,-22);const t=rund(22,62,156,76,20);wurf(x,t,.38,10,14);koerper(x,t,lin(x,0,62,0,138,'#f6f1e4','#efe7d6','#cfc4ac'),{d:7,blur:14});
 x.save();x.clip(t);for(const[a,b,f]of[[40,11,'#a8462e'],[56,4,'#a8462e'],[140,11,'#a8462e'],[132,4,'#a8462e']])fuell(x,rund(a,58,b,86,0),f);hohl(x,t,'rgba(70,50,25,.34)',14,-6,-9);
 weich(x,P('M24 84H176'),'rgba(255,255,250,.8)',8,0,0,8);weich(x,P('M22 116Q100 124 178 114'),'rgba(90,70,40,.38)',5,0,0,2.400);x.restore();gewebe(x,t,.2,2);koernung(x,t,2600,'rgba(255,255,255,.35)','rgba(110,90,55,.16)',1.4);
 const e=kreis(176,100,11,37);koerper(x,e,'#e9e0cc',{d:3,blur:6});x.save();x.clip(e);for(const r of[.78,.54,.3])strich(x,kreis(176,100,11*r,37*r),'rgba(120,98,60,.5)',1.500);x.restore();x.restore();
};

/* Sandalen (wasser) */
OBJ.sandalen=x=>{
 const eine=(dx,w,s)=>{x.save();x.translate(dx,0);drehen(x,w,50,100);if(s<0){x.translate(100,0);x.scale(-1,1)}
  const so=P('M34 40C34 16 74 14 78 44C81 68 72 84 74 112C77 146 74 182 54 184C32 186 30 152 34 122C38 90 32 66 34 40Z');wurf(x,so,.38,8,11);koerper(x,so,lin(x,34,20,78,184,'#d2ab82','#b98d63','#a47a52'),{d:4,blur:8});koernung(x,so,900,'rgba(255,240,215,.25)','rgba(80,48,18,.18)');
  strich(x,P('M38 42C39 22 70 20 74 45C77 68 68 84 70 112C73 144 70 178 54 180C36 182 34 152 38 122C42 90 36 66 38 42Z'),'rgba(255,240,215,.6)',.9,[3,3]);
  for(const p of['M32 62C46 40 68 44 82 70','M31 78C48 60 66 60 80 86','M36 138C48 128 62 128 74 140']){weich(x,P(p),'rgba(50,30,12,.42)',5,4,6,10);strich(x,P(p),'#7b5538',10);strich(x,P(p),'rgba(255,226,190,.4)',1,[3,3])}
  const r=kreis(76,136,5.500);strich(x,r,MESSING(x,70,130,82,142),2.600);x.restore()};
 eine(4,-7,1);eine(94,9,-1);
};

/* Päckchen mit Schnur (shopping) */
OBJ.paeckchen=x=>{
 x.save();drehen(x,-11);const p=rund(34,46,132,112,3);wurf(x,p,.38,11,15);koerper(x,p,lin(x,34,46,166,158,'#d9bd94','#c3a277'),{d:4,blur:8});koernung(x,p,2600,'rgba(255,244,220,.3)','rgba(100,68,28,.18)',1.2);
 weich(x,P('M34 74L58 46M166 128L140 158M34 132L62 158'),'rgba(90,60,25,.35)',4,0,0,2);weich(x,P('M36 78L62 48'),'rgba(255,246,226,.7)',4,0,0,2);
 for(const q of['M100 46V158','M34 100H166']){weich(x,P(q),'rgba(60,36,12,.45)',3,2,3,3.600);strich(x,P(q),'#f3ecdb',3.800);strich(x,P(q),'rgba(150,120,74,.55)',3.800,[1.200,4])}
 for(const q of['M100 100C76 70 58 78 66 92S90 102 100 100','M100 100C124 68 146 80 136 94S112 104 100 100','M100 100C94 114 82 124 74 134','M100 100C108 114 122 120 128 132']){weich(x,P(q),'rgba(60,36,12,.4)',4,3,5,4);strich(x,P(q),'#f3ecdb',4.200);strich(x,P(q),'rgba(150,120,74,.5)',4.200,[1.200,4.400])}
 const k=kreis(100,100,6);wurf(x,k,.3,2,3);koerper(x,k,'#e6dcc4',{d:1.500,blur:3});
 const e=P('M132 118l30 8-4 20-32-9z');wurf(x,e,.3,3,4);koerper(x,e,'#f7f2e6',{d:1.500,blur:3});strich(x,P('M136 126l18 5M135 131l12 3'),'rgba(70,72,58,.6)',1.300);x.restore();
};

/* Seidentuch (shopping) */
OBJ.halstuch=x=>{
 x.save();drehen(x,12);const t=P('M30 60C62 40 88 62 112 44S168 44 176 66C184 92 168 104 174 130C178 152 150 168 124 160S82 172 54 162S20 140 28 112S18 74 30 60Z');wurf(x,t,.32,9,13);koerper(x,t,lin(x,28,44,176,164,'#dcb3a2','#c68f7c','#b77d6b'),{d:7,blur:14,hell:'rgba(255,240,232,.6)',dunkel:'rgba(90,36,22,.35)'});
 x.save();x.clip(t);for(let i=0;i<5;i++)for(let j=0;j<5;j++){const px=38+i*30+(j%2)*15,py=54+j*26;strich(x,kreis(px,py,6),'rgba(255,246,236,.7)',1.400);fuell(x,kreis(px,py,2),'rgba(255,246,236,.8)')}
 for(const q of['M44 52C70 82 64 116 48 160','M92 46C108 78 96 122 112 164','M146 46C134 78 158 104 142 162']){weich(x,P(q),'rgba(96,38,22,.4)',9,3,2,7);weich(x,P(q),'rgba(255,240,230,.6)',8,-6,-2,6)}
 strich(x,t,'rgba(255,246,236,.85)',7);strich(x,t,'rgba(150,80,60,.35)',1);x.restore();x.restore();
};

/* Reisewecker (unterkunft) */
OBJ.wecker=x=>{
 x.save();drehen(x,-8);
 for(const px of[62,138]){const g=kreis(px,40,22,17);wurf(x,g,.3,4,6);koerper(x,g,MESSING(x,px-20,24,px+20,56),{d:3,blur:5})}
 const b=P('M84 30C90 14 110 14 116 30');wurfStrich(x,b,5);strich(x,b,'#b0935a',5);
 for(const[a,c]of[[52,172],[148,172]]){const f=kreis(a,c,8);wurf(x,f,.3,3,4);koerper(x,f,MESSING(x,a-8,c-8,a+8,c+8),{d:2,blur:3})}
 const g=kreis(100,110,72);wurf(x,g,.4,10,14);koerper(x,g,lin(x,40,50,160,180,'#97a18c','#7c8671'),{d:6,blur:11,hell:'rgba(245,255,232,.5)'});
 const z=kreis(100,110,58);fuell(x,z,'#f8f4e9');hohl(x,z,'rgba(60,52,30,.48)',9,5,7);
 x.save();x.translate(100,110);for(let i=0;i<12;i++){x.save();x.rotate(i*Math.PI/6);fuell(x,rund(-1.300,-52,2.600,i%3?6:11,1),'#474a3e');x.restore()}
 const zeiger=(w,l,b_,f)=>{x.save();x.rotate(w);const p=rund(-b_/2,-l,b_,l+7,b_/2);wurf(x,p,.3,2,3);fuell(x,p,f);x.restore()};zeiger(-1.02,30,4.400,'#34362d');zeiger(.94,43,3.200,'#34362d');zeiger(2.700,34,1.600,'#b9573c');x.restore();
 koerper(x,kreis(100,110,4.600),MESSING(x,95,105,105,115),{d:1,blur:2});weich(x,P('M56 92Q66 66 92 58'),'rgba(255,255,255,.75)',5,0,0,5);x.restore();
};

/* Gefaltete Decke (unterkunft) */
OBJ.decke=x=>{
 x.save();drehen(x,-9);
 const lagen=[['#a7b09c',38,128,40],['#efe8d8',36,96,40],['#a7b09c',34,62,42]];
 const g=rund(30,34,140,136,12);wurf(x,g,.4,11,15);
 koerper(x,rund(34,40,136,130,12),'#8c9581',{d:4,blur:8});koerper(x,rund(32,36,136,126,12),'#ddd4bf',{d:4,blur:7});
 const o=rund(28,30,138,122,12);wurf(x,o,.28,3,5);koerper(x,o,lin(x,28,30,166,152,'#b3bba8','#98a18c'),{d:7,blur:14,hell:'rgba(250,255,240,.55)'});gewebe(x,o,.24,2.600);
 x.save();x.clip(o);for(const[y,h]of[[104,16],[126,5]]){fuell(x,rund(20,y,160,h,0),'#efe8d8')}weich(x,P('M84 28V154'),'rgba(50,60,38,.3)',6,2,0,3);weich(x,P('M80 28V154'),'rgba(252,255,244,.5)',6,-2,0,3);x.restore();gewebe(x,o,.12,2.600);
 for(let i=0;i<22;i++){const px=32+i*6.200;const q=P(`M${px} 168q${(i%3)-1} 8 ${(i%2)*2-1} 15`);wurfStrich(x,q,1.600);strich(x,q,'#efe8d8',1.900)}x.restore();
};

/* Reisepass, ohne Land (anreise) */
OBJ.pass=x=>{
 x.save();drehen(x,10);const u=rund(48,24,108,152,[3,8,8,3]);wurf(x,u,.36,9,12);koerper(x,u,'#efe8d6',{d:2,blur:3});const p=rund(44,20,108,150,[4,8,8,4]);wurf(x,p,.26,2,4);koerper(x,p,lin(x,44,20,152,170,'#7f4a3c','#66382d'),{d:3,blur:6,hell:'rgba(255,220,200,.35)'});koernung(x,p,2200,'rgba(255,220,195,.13)','rgba(30,10,4,.24)',.9);
 strich(x,P('M54 22V168'),'rgba(30,10,4,.4)',1.300);x.save();x.translate(102,84);x.strokeStyle='#d8bd84';x.lineWidth=1.700;for(const e of[kreis(0,0,25),kreis(0,0,10,25),P('M-25 0H25M-21 -13H21M-21 13H21')])x.stroke(e);x.restore();
 fuell(x,rund(76,126,52,3.200,1.500),'#d8bd84');fuell(x,rund(86,136,32,2.600,1.300),'#d8bd84');fuell(x,rund(82,44,40,3,1.500),'#d8bd84');x.restore();
 x.save();drehen(x,-14,128,60);const l=rund(118,2,24,70,2);x.restore();
};

/* Bordkarte (anreise) */
OBJ.bordkarte=x=>{
 x.save();drehen(x,-15);const k=rund(16,54,168,92,8);wurf(x,k,.34,9,12);koerper(x,k,'#f8f5ec',{d:2,blur:4});x.save();x.clip(k);fuell(x,rund(16,54,168,20,0),'#93a08e');x.restore();hohl(x,k,'rgba(60,50,30,.2)',4,-2,-3);
 const fl=P('M-13 2L-4 -1L-9 -10H-5.500L3 -2.600L11 -4.600C14 -5.200 15 -2.400 12.500 -1.400L4 2L0 11H-3L-2.600 3.800L-9 6L-11 9H-13L-12.200 4.400Z');x.save();x.translate(76,101);x.scale(1.15,1.15);fuell(x,fl,'#a8462e');x.restore();
 strich(x,P('M28 92h24M28 100h18M100 92h24M100 100h18'),'rgba(54,56,46,.8)',2.200);strich(x,P('M28 122h40M28 130h28M82 122h42M82 130h22'),'rgba(54,56,46,.4)',1.400);strich(x,P('M136 76V144'),'rgba(70,60,40,.5)',1.200,[2.400,4]);
 x.save();x.translate(160,110);for(let i=0;i<9;i++)for(let j=0;j<11;j++)if((i*31+j*17+i*j*7)%5<2.500)fuell(x,rund(-14+i*3.200,-18+j*3.200,3,3,0),'#3c3e34');x.restore();koernung(x,k,500,'rgba(255,255,255,.4)','rgba(100,80,40,.1)');x.restore();
};

/* Briefumschlag (idee) */
OBJ.umschlag=x=>{
 x.save();drehen(x,7);const r=rund(26,54,148,98,3);wurf(x,r,.34,8,11);koerper(x,r,'#e9dfca',{d:2,blur:4});koernung(x,r,900,'rgba(255,255,255,.4)','rgba(110,86,44,.14)');
 weich(x,P('M26 152L82 104M174 152L118 104'),'rgba(100,78,40,.35)',3,0,0,1.400);const k=P('M26 56Q26 54 30 54H170Q174 54 174 56L106 110Q100 114 94 110Z');wurf(x,k,.24,1,4);koerper(x,k,'#f1e8d5',{d:2,blur:4});
 const s=kreis(100,108,13);wurf(x,s,.34,2,3);koerper(x,s,rad(x,100,108,16,['#c96a4c','#a8462e','#86341f']),{d:2.500,blur:4});strich(x,kreis(100,108,8),'rgba(255,220,200,.45)',1.100);x.restore();
};

/* Tannenzapfen und Blatt (natur) */
OBJ.blatt=x=>{
 x.save();drehen(x,28);const b=P('M100 14C138 44 152 92 132 138C124 156 112 164 100 168C88 164 76 156 68 138C48 92 62 44 100 14Z');const st=P('M100 40V192');wurfStrich(x,st,4);
 wurf(x,b,.32,8,11);koerper(x,b,lin(x,60,20,140,168,'#9fae83','#839368','#6d7d54'),{d:5,blur:10,hell:'rgba(240,250,215,.5)'});x.save();x.clip(b);
 for(let i=0;i<8;i++){const y=48+i*14,w=34-Math.abs(i-3)*3;for(const s of[-1,1]){const q=P(`M100 ${y+14}Q${100+s*w*.6} ${y+4} ${100+s*w*1.300} ${y-14}`);weich(x,q,'rgba(50,64,30,.45)',2,1,1.500,1.600);strich(x,q,'rgba(232,242,205,.55)',1.100)}}
 weich(x,P('M101 20V168'),'rgba(50,64,30,.5)',3,2,0,3);x.restore();strich(x,st,'#c9cfa8',3);koernung(x,b,900,'rgba(250,255,230,.2)','rgba(40,54,20,.16)');x.restore();
};

/* Wanderkarte mit Pfeife: kleines Fernlicht (natur) */
OBJ.lampe=x=>{
 x.save();drehen(x,38);const sch=P('M88 176C70 210 40 190 60 160');weich(x,sch,'rgba(44,34,22,.3)',4,4,6,4);strich(x,sch,'#a57e59',4.400);
 const k=rund(76,60,48,120,12),h=P('M66 14H134L128 62H72Z');const al=new Path2D(k);al.addPath(h);wurf(x,al,.38,10,13);koerper(x,k,lin(x,76,0,124,0,'#6f7a64','#96a189','#5a6450'),{d:4,blur:7});for(let i=0;i<12;i++)strich(x,P(`M80 ${92+i*6}H120`),'rgba(30,38,22,.3)',1.500);
 koerper(x,h,MESSING(x,66,0,134,0),{d:3,blur:5});const g=rund(64,8,72,10,5);wurf(x,g,.3,1,3);koerper(x,g,'#f7f0d8',{d:2,blur:3});const s=rund(92,66,16,18,6);wurf(x,s,.3,2,3);koerper(x,s,'#b9573c',{d:2,blur:3});x.restore();
};
