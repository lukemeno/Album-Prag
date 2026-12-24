function rect(x,y,w,h,c,r=0){g.fillStyle=c;g.beginPath();g.roundRect(x,y,w,h,r);g.fill()}
function dot(x,y,r,c){g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,Math.PI*2);g.fill()}
function ring(x,y,r,c,w=2){g.strokeStyle=c;g.lineWidth=w;g.beginPath();g.arc(x,y,r,0,Math.PI*2);g.stroke()}
function text(s,x,y,size,c=ink,font='Georgia',align='center',weight=600){g.font=weight+' '+size+'px '+font;g.textAlign=align;g.textBaseline='middle';g.fillStyle=c;g.fillText(s,x,y)}
function line(d,c,w=2){g.lineWidth=w;g.strokeStyle=c;g.stroke(new Path2D(d))}
function local(x,y,r,fn){g.save();g.translate(x,y);g.rotate(r);fn();g.restore()}
function shadow(v){g.shadowColor='#210f0744';g.shadowBlur=v;g.shadowOffsetY=v*.55}
function photo(x,y,w,h,X=x,Y=y,W=w,H=h){g.drawImage(ref,x*ref.width/1600,y*ref.height/2000,w*ref.width/1600,h*ref.height/2000,X,Y,W,H)}
function grad(x,y,X,Y,...cs){let f=g.createLinearGradient(x,y,X,Y);cs.forEach((v,j)=>f.addColorStop(j/(cs.length-1),v));return f}
function glow(x,y,r,c){let f=g.createRadialGradient(x,y,0,x,y,r);f.addColorStop(0,c);f.addColorStop(1,c.slice(0,7)+'00');dot(x,y,r,f)}
function mask(x,y,w,h,f){g.save();g.beginPath();g.rect(x,y,w,h);g.clip();f();g.restore()}
function draw(p){
 let [x,y,w,h]=bounds[n-1]
 g.setTransform(cv.width/w,0,0,cv.height/h,-cv.width*x/w,-cv.height*y/h)
 g.save();photo(x,y,w,h)
 const q=Math.sin(Math.PI*p),r=clip((p-.74)/.26),d=p<.5?1:2
 switch(n){
 case 1:{
 rect(454,1105,692,326,'#f8eed8')
 text('05   /   OKTOBER',838,1150,25,ink,'Arial');text('Karlsbrücke',838,1207,46)
 local(842,1324,-.14,()=>{g.globalAlpha=r;g.scale(1.3-.3*r,1.3-.3*r);g.strokeStyle=a;g.lineWidth=5;g.strokeRect(-164,-50,328,100);g.lineWidth=1.5;g.strokeRect(-156,-42,312,84);text('BESUCHT  ·  05 OKT',0,1,29,a,'Arial')})
 const X=629+p*567
 photo(454,1115,174,280)
 local(X,1116,.065*q,()=>{shadow(16*q);rect(0,0,524,278,'#fffae9');shadow(0);photo(628,1116,518,278,0,0);text('PRAG',252,99,36,ink);text('05   /   OKTOBER',252,144,21,ink,'Arial');for(let j=0;j<20;j++){dot(0,j*14,5,paper);if(j>p*22&&p>0)line('M0 '+j*14+'l-10 3',paper,3)}})
 for(let j=0;j<18;j++)dot(627,1138+j*14,4.7,j<p*18?'#a69877':'#f9f0da')
 break}
 case 2:{
 mask(469,525,662,572,()=>{for(let j=0;j<106;j++){let X=470+j*139%665,Y=520+(j*59+p*240)%610;line('M'+X+' '+Y+'l-5 24','#cee3ff4a',1.8)}})
 for(let j=0;j<2;j++){
 let X=620+j*80,k=j?p:1-p
 rect(X-39,1112,78,130,'#292725',8)
 glow(X,1177,96,'#ffb53b'+Math.floor(k*100).toString(16).padStart(2,'0'))
 rect(X-36,1117,72,123,'#151616',10)
 rect(X-32,1121,64,115,grad(0,1121,0,1236,'#393636','#161614'),7)
 text(5+j,X,1182,76,'#b8976b','Arial')
 if(j===1)local(X,1178,0,()=>{g.scale(1,Math.cos(p*Math.PI));mask(-33,-56,66,56,()=>{rect(-33,-56,66,56,'#493e30');text(6,0,4,76,a,'Arial')})})
 g.save();g.globalAlpha=k;g.strokeStyle=a;g.lineWidth=4;g.beginPath();g.roundRect(X-35,1119,70,119,8);g.stroke();g.restore()
 rect(X-36,1176,72,4,'#0e0e0f')
 }
 if(p>.5){g.save();g.globalAlpha=clip((p-.5)*3);rect(647,1290,318,421,'#14202d',14);days[2].forEach((v,j)=>text(v,663,1344+149*j,34,ink,'Arial','left'));g.restore()}
 glow(620,1250+390*r,51,'#ffc973d4');break}
 case 3:{
 rect(454,1239,515,337,paper)
 const Y=1274+p*149
 for(let j=0;j<3;j++){
 let yy=1274+149*j
 line('M490 '+yy+'h611','#c6c1bb')
 }
 const f=grad(454,0,995,0,'#ff4a9d','#ff8ebc','#fffaf200')
 rect(454,Y,548,146,f)
 for(let j=0;j<70;j++)for(let v=0;v<19;v++)dot(456+j*8,Y+v*8,2.1*(1-j/70),'#df07689a')
 ;['Karlsbrücke','Prager Burg'].forEach((v,j)=>{rect(485,1301+j*149,1,2,ink);text(j?'11:00':'09:00',492,1350+j*149,36,'#151326','Arial','left',400);text(v,628,1350+j*149,40,'#151326','Arial','left')})
 g.save();g.globalAlpha=.5*q;g.globalCompositeOperation='multiply';photo(489,618,617,498,489+q*18,618);g.restore()
 g.globalAlpha=1
 g.save();g.globalCompositeOperation='multiply';g.globalAlpha=q*.55;photo(489,439,396,176,489+q*10,439);g.restore();break}
 case 4:{
 const lift=274*p
 mask(468,508,664,351,()=>{local(826,880-lift,0,()=>{
 shadow(16);rect(-126,87,244,170,'#8e6242');shadow(0)
 for(let j=-1;j<=1;j++){
 let X=j*81,Y=Math.abs(j)*40
 rect(X-35,Y+74,70,171,j?'#dca16a':'#eedab5')
 shadow(7);g.fillStyle=j?'#995039':'#427265';g.fill(new Path2D('M'+(X-42)+' '+(Y+78)+'l42 -91 42 91Z'));shadow(0)
 for(let m=-1;m<=1;m++)rect(X+17*m-4,Y+95,9,37,'#54392c',5)
 }
 })})
 mask(457,755,686,342,()=>{g.globalAlpha=p;photo(458,751,684,342,458,754);g.globalAlpha=1})
 for(let j=0;j<4;j++)line('M'+(480+j*165-40*p)+' '+(1051+j%2*34)+'q38 -12 73 0t72 0','#bedaaf99',4)
 rect(468,1402,666,158,'#f3e7d0',14)
 local(-91*p,0,0,()=>{shadow(12*q);photo(485,1410,643,143)})
 if(p>.1){g.globalAlpha=p;rect(1006,1424,119,106,a,8);text('✓',1065,1476,53,paper,'Arial');g.globalAlpha=1}
 break}
 case 5:{
 rect(706,1111,424,458,grad(715,1111,1127,1555,'#dfc8a4','#ebd8b8'))
 photo(510,1141,198,251);photo(517,1454,187,115)
 local(940,1300,-.08,()=>{shadow(7);rect(-144,-94,310,210,'#fff5d8');shadow(0);text('Dienstag',9,-37,37,a,'Georgia');text('15:00 · Café Louvre',10,26,27,a);line('M-110 54q127 -8 241 -3',a,3)})
 let scale=1-.81*p
 local(921-229*p,1320-347*p,.19-.3*p,()=>{
 g.scale(scale,scale);shadow(9+20*q);rect(-160,-186,320,372,'#fffcf4');shadow(0)
 g.save();g.beginPath();g.rect(-143,-169,286,267);g.clip();g.rotate(-.19);photo(713,1118,406,422,-205,-205);g.restore()
 text('15:00  Café Louvre',0,140,29,'#211d1a')
 rect(-66,-207,132,42,'#e9d8b4b8')
 })
 if(p>.65){g.globalAlpha=clip((p-.65)*4);ring(694,1055,38,a,5);rect(584,1019,70,75,'#f3e6cf');text('5',619,1054,40,ink);g.globalAlpha=1}
 break}
 case 6:{
 const trail='M572 1361 C446 1398 659 1440 566 1531'
 const curve=document.createElementNS('http://www.w3.org/2000/svg','path');curve.setAttribute('d',trail)
 let len=curve.getTotalLength(),pt=curve.getPointAtLength(p*len)
 g.save();g.lineCap='round'
 for(let j=0;j<15;j++)local(7*Math.sin(j),4*Math.cos(j),0,()=>{g.globalAlpha=.085;g.setLineDash([p*len,400]);line(trail,a,7+j*1.35)})
 g.restore();glow(pt.x,pt.y,41,'#2c78a7b3');dot(pt.x,pt.y,13,a);dot(pt.x-4,pt.y-5,4,'#fff9')
 ring(566,1525,53*r,'#3475a0a9',5)
 for(let j=0;j<14;j++)dot(566+Math.cos(j*11)*61,1525+Math.sin(j*11)*58,r*(j%5),'#24678d99')
 break}
 case 7:{
 rect(478,1096,644,55,grad(0,1096,0,1151,'#eee0bd00',paper))
 mask(478,270,644,828,()=>{
 const f=grad(0,270,0,1148,'#12195675','#39275894','#111441c4')
 g.globalAlpha=p;rect(478,270,644,878,f);g.globalAlpha=1
 
 for(let j=0;j<39;j++){
 let X=520+205*p+Math.sin(j*39+p*3)*31,Y=927+j*3
 rect(X,Y,(j*7)%45+8,2,'#ffdea4a0')
 }
 glow(792,960,44,'#ffad49'+Math.floor(r*226).toString(16).padStart(2,'0'))
 })
 rect(458,1090,684,261,grad(0,1090,0,1151,'#fff0d600',paper));rect(458,1149,684,204,paper)
 for(let j=0;j<6;j++)text(4+j,515+j*85,1195,32,j===1?ink:'#827464','Arial','center',j===1?700:400)
 text('Oktober',1052,1196,29,ink,'Arial')
 line('M537 1310 Q800 1208 1063 1310','#b79f7a',5)
 for(let j=0;j<10;j++){let z=j/9;rect(537+526*z,1291-204*z*(1-z),3,18,ink)}
 const X=537+526*p,Y=1310-204*p*(1-p)
 glow(X,Y,84,'#ffc051ee');dot(X,Y,22,'#ffb03d');ring(X,Y,23,'#fff9e0',4)
 shadow(8);dot(X,Y-56,60,'#fffae5d9');shadow(0);ring(X,Y-56,60,'#827459',4);ring(X,Y-56,55,'#fff',3)
 text(num(9+Math.round(9*p))+':00',X,Y-55,32,ink,'Georgia')
 const j=p<1.5/9?0:p<5.5/9?1:2
 rect(475,1370+j*154,7,111,a,4);break}
 case 8:{
 rect(565,1360,492,108,'#fff')
 line('M565 1415 H1057','#ccc')
 line('M603 1320 V1513','#161616',5)
 const path='M603 1321 V1366 Q603 1394 632 1394 H948 A22 22 0 0 1 948 1438 H633 Q603 1438 603 1468 V1511'
 const curve=document.createElementNS('http://www.w3.org/2000/svg','path');curve.setAttribute('d',path)
 let len=curve.getTotalLength(),pt=curve.getPointAtLength(p*len)
 g.save();g.lineCap='round';line(path,'#ece8df',13);g.setLineDash([len*p,1500]);line(path,grad(0,1393,0,1440,'#e73813','#fabb12'),13);g.restore()
 dot(pt.x,pt.y,20,'#131313');dot(pt.x,pt.y,11,'#ffffff')
 ring(603,1511,21+13*r,'#e59c0e',3*r+.1)
 break}
 case 9:{
 rect(429,1000,742,804,'#faf2df')
 for(let j=0;j<72;j++)line('M430 '+(1002+11*j)+'q94 -19 182 0t190 0t194 0t195 0','#dbc4a94f',1)
 text('6   Oktober',497,1114,48,ink,'Georgia','left')
 days[2].forEach((v,j)=>{text(['09:00','11:00','15:00'][j],502,1303+j*155,31,a,'Arial','left');text(v,502,1353+j*155,44,ink,'Arial','left')})
 local(991,1140,-.17,()=>{g.globalAlpha=.4+.6*r;ring(0,0,100,a,4);ring(0,0,92,a);text('PRAHA',0,-32,34,a);text('06 OKT',0,18,37,a);text('✦',0,59,25,a)})
 const X=1170-741*p,W=181*q
 if(p<1)mask(429,1000,X-429,806,()=>photo(429,1000,741,803))
 if(W>1)local(X,1000,0,()=>{
 shadow(18);g.fillStyle=grad(-W,0,0,0,'#c9b797','#fff9ec','#fff6da','#ab906c')
 g.fill(new Path2D('M0 0 Q'+(-W*1.6)+' 370 '+(-W)+' 804 L0 804 Z'));shadow(0)
 if(W>100){g.globalAlpha=.24;ring(-W*.46,516,37,a,3);text('05',-W*.46,516,25,a)}
 })
 if(p>0){g.save();g.beginPath();g.arc(1040,1689,88,0,7);g.clip();photo(945,1590,205,202);g.restore()}
 break}
 case 10:{
 const u=p*5,day=Math.round(u)
 rect(440,1003,720,815,grad(0,1000,0,1810,'#1a2848','#0b1027'))
 for(let j=0;j<147;j++)dot(440+(j*331)%721,1020+(j*113)%786,1+j%3*.55,'#f8eaca84')
 for(let j=0;j<7;j++)ring(800,1920,730-j*82,'#a9b5d633')
 for(let j=0;j<13;j++)local(800,1920,(j-6)*.15,()=>line('M0 0V-752','#a9b5d633'))
 for(let rr of [748,754,892,901])ring(800,1918,rr,a,3)
 for(let j=0;j<26;j++)local(800,1918,(j-12.5)*.028,()=>rect(-1,-776,2,j%5?10:21,'#ead196'))
 for(let j=0;j<6;j++)local(800,1918,(j-2.5)*.14,()=>text(j+4,0,-833,58,ink))
 local(800,1918,(u-2.5)*.14,()=>{
 glow(0,-833,98,'#ffcf6e52');ring(0,-833,68,grad(-62,-888,61,-773,'#fff8cc','#9a6636','#ffdb83'),13);text('◆',0,-898,31,a)
 })
 text('Oktober',800,1141,28,ink,'Arial')
 const coords=[[565+Math.sin(u*2)*31,1306],[1005+Math.cos(u*2)*42,1450],[596+Math.sin(u)*39,1642]]
 for(let j=0;j<3;j++){
 let [X,Y]=coords[j];let before=coords[j-1]
 if(before)line('M'+before.join(' ')+'L'+X+' '+Y,a,2)
 glow(X,Y,55,'#ffd57f98');text('✦',X,Y,54,ink)
 const side=j===1?-1:1
 text(['09:00','11:00','15:00'][j],X+side*48,Y-21,31,a,'Arial',j===1?'right':'left')
 text(days[day][j],X+side*48,Y+21,30,ink,'Arial',j===1?'right':'left')
 }
 g.save();g.beginPath();g.arc(1052,1686,73,0,7);g.clip();photo(978,1608,159,153);g.restore()
 let stars=[[495,587],[561,494],[654,590],[756,562],[871,601],[994,466],[1091,592],[935,671]]
 let pick=[day%3,(day+2)%4+2,day%3+5]
 line('M'+pick.map(j=>stars[j].join(' ')).join('L'),'#fff3c9cc',2)
 for(let j of pick){glow(...stars[j],42,'#ffdc82ac');text('✦',...stars[j],28,ink)}
 break}
 }
 g.restore()
}
