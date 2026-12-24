
(()=>{
const palette=[
 [480,'776ba8 b2b0e6 f7c7b1 fff1cf 9796b4 71799f 435777 252e52 172340'],
 [600,'2787c1 7ac7ec fde1b8 fff4ca 86a7ad 527f94 345775 1b4058 142941'],
 [885,'185999 72badd c1eafa fffff0 7fabbf 417e8c 305c78 1d4358 152b46'],
 [1095,'5658a1 e3907e ffc582 ffe3ae de8064 ac5854 754055 352943 191b32'],
 [1170,'1b2451 835492 fc9280 ffce95 b9647a 804774 4b315e 241f42 11182d'],
 [1320,'0f1642 2b3268 5a4a99 a58eb9 494379 463676 2b2e5a 1c1e39 0e1028']
].map(([m,c])=>[m,c.split(' ').map(v=>v.match(/../g).map(x=>parseInt(x,16)))])
function lightAt(minute){
 let i=Math.max(1,palette.findIndex(([m])=>m>=minute))
 if(minute>1320)i=palette.length-1
 const [t,a]=palette[i-1],[u,b]=palette[i],mix=Math.min(1,Math.max(0,(minute-t)/(u-t)))
 return a.map((v,k)=>'rgb('+v.map((c,n)=>Math.round(c+(b[k][n]-c)*mix)).join(',')+')')
}
function updateLight(el,minute){
 lightAt(minute).forEach((v,i)=>el.style.setProperty('--tone'+i,v))
 el.style.setProperty('--skyMix',.06+Math.max(0,minute-840)/850)
 const offset=(minute-480)/840
 el.querySelector('.sunlight').setAttribute('transform','translate('+(offset*110-55)+' '+(-30*Math.sin(Math.PI*offset))+')')
}

let artID=0;
  const mins = t => { const [h, m] = t.split(":").map(Number); return h * 60 + m; };
  function rng(seed) { let a = 0; for (const c of seed) a = (a * 31 + c.charCodeAt(0)) | 0;
    return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

  // Symbolische Stadtsilhouetten, aus Ortskennung, Umgebung und Tageszeit gezeichnet.
  function art(seed, time, { river=false, park=false, trace=false }={}) {
    const serial=++artID;const key=seed.slice(0,2), r=rng(key), minute=mins(time);
    const palette=lightAt(minute),tones=palette.map((v,i)=>'var(--tone'+i+','+v+')')
    const sky=tones.slice(0,4), ink=tones.slice(4)
    const grad=(id,colors)=>`<linearGradient id="${id}-${seed}-${serial}" x2="0" y2="1">${colors.map((c,i)=>`<stop offset="${i/(colors.length-1)}" stop-color="${c}"/>`).join("")}</linearGradient>`;
    const path=(d,c,o=1)=>`<path d="${d}" fill="${c}" opacity="${o}"/>`;
    const circle=(x,y,n,c,o=1)=>`<circle cx="${x}" cy="${y}" r="${n}" fill="${c}" opacity="${o}"/>`;
    const sx=seed.endsWith("timed")?150:minute<600?97:park?105:188,sy=minute>=1140?109:121;
    let scene='<g class="sunlight">'+circle(sx,sy,62,sky[3],.09)+circle(sx,sy,44,sky[3],.14)+circle(sx,sy,29,"#fff4c9")+'</g>';
    for(let i=0;i<32;i++)scene+=circle(r()*300,r()*100,r()*.85,"#fff",.2+r()*.55);
    for(let i=0;i<8;i++){
      const x=r()*330-50, y=57+r()*76;
      scene+=path(`M${x} ${y}q14 -3 32 -2l44 3h-83Z`,sky[3],.1+r()*.17);
    }
    for(let i=0;i<4;i++){
      const x=88+i*9,y=95-r()*10;
      scene+=`<path d="M${x} ${y}q2 -1 4 1q2 -3 4 -3" fill="none" stroke="${ink[3]}" stroke-width=".95"/>`;
    }
    const skyline=(base,fill,level)=>{
      let s='';
      for(let x=-6;x<300;){
        const w=Math.round(5+r()*14),h=7+r()*16,y=base-h+Math.sin(x*.025)*6;
        s+=path(`M${x} 236V${y}l${w/2} -${w*.45}l${w/2} ${w*.45}V236Z`,fill);
        for(let j=0;j<3;j++)if(r()>.55)s+=`<rect x="${x+2+r()*(w-4)}" y="${y+2+r()*13}" width="1.45" height="2.4" fill="#ffce87" opacity="${level}"/>`;
        x+=w-.5;
      }
      return s;
    };
    const tower=(x,y,h,w,col,dome=false)=>`<g transform="translate(${x} ${y}) scale(${w/20} ${h/80})">
      ${path('M-8 1V-45H8V1Z M-10 -45H10V-48H-10Z',col)}
      ${path(dome?'M-10 -47Q-12 -61 -2 -67V-71H2V-67Q12 -61 10 -47Z':'M-10 -47L-7 -56 -6 -52 0 -75 6 -52 7 -56 10 -47Z',col)}
      <path d="M0 -80v13M-2 -77h4" stroke="${col}" stroke-width="1"/>
      <path d="M-4 -41v6M0 -41v6M4 -41v6" stroke="#ffd99e" stroke-width="1.7" opacity=".8"/></g>`;
    scene+=path('M0 128 Q58 152 116 149 T220 137 T300 123V224H0Z',ink[0])+skyline(170,ink[1],.3);
    scene+=tower(244,178,61,14,ink[1])+tower(257,178,63,14,ink[1])+tower(137,175,41,12,ink[1],true);
    scene+=skyline(189,ink[2],.55);
    scene+=tower(55,185,85,32,ink[2],true)+tower(32,185,73,14,ink[2])+tower(85,188,57,14,ink[2])+tower(219,192,49,12,ink[2]);
    if(river){
      scene+=`<rect x="0" y="185" width="300" height="216" fill="url(#water-${seed}-${serial})"/>`;
      for(let j=0;j<100;j++){
        const x=j<55?sx+(r()-.5)*(25+j*1.6):r()*300,y=188+r()*82;
        scene+=path(`M${x} ${y}h${r()*19+1}l-4 1.3h-18Z`,j<55?"#ffe69c":ink[2],r()*.65);
      }
      let bridge='M-10 176H320V209';
      for(let x=320;x>0;x-=55)bridge+='h-5c0 -28 -50 -28 -50 0';
      scene+=path(bridge+'Z',ink[3])+tower(108,182,54,23,ink[3]);
      for(let j=2;j<300;j+=23)scene+=path(`M${j} 178v-6h1v-5h1v5h1v6Z`,ink[3])+circle(j+1.5,167,1.3,"#ffe195");
      scene+=path("M0 199Q47 205 87 243L300 308V400H0Z",ink[3]);
    }else if(park){
      scene+=path("M0 215Q93 222 162 169T300 168V400H0Z",ink[3]);
      for(let j=0;j<70;j++){const x=r()*300;scene+=circle(x,219-63*Math.sin(x/155-0.1)**3,4+r()*8,ink[3])}
      scene+=`<path d="M195 161Q211 141 212 80Q214 142 230 161M202 140h21M207 116h11M209 92h6" fill="none" stroke="${ink[4]}" stroke-width="3"/>`;
    }else scene+=skyline(215,ink[3],.72)+tower(191,205,107,24,ink[3])+tower(169,207,104,24,ink[3])+skyline(245,ink[4],.65);
    const crop=trace?'0 26 300 345':'0 0 300 400';
    return `<svg class="art" viewBox="${crop}" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
      <defs>${grad('sky',[...sky,ink[1],ink[4]])}${grad('water',[sky[2],ink[2],ink[3],ink[4]])}</defs>
      <rect width="300" height="400" fill="${ink[4]}"/><rect width="300" height="257" fill="url(#sky-${seed}-${serial})"/>${scene}</svg>`;
  }

function landscape(city,seed,minute,variant=0){
 const r=rng(seed.slice(0,2)+city),id='view'+(++artID)
 let g=''
 const path=(d,c,o=1)=>'<path d="'+d+'" fill="'+c+'" opacity="'+o+'"/>'
 const rect=(x,y,w,h,c,o=1)=>'<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" fill="'+c+'" opacity="'+o+'"/>'
 const dot=(x,y,rad,c,o=1)=>'<circle cx="'+x+'" cy="'+y+'" r="'+rad+'" fill="'+c+'" opacity="'+o+'"/>'
 const far=city===2
 const stops=far?['#498cbb','#a3daea','#f9e3bc','#62b9ba','#0e5969']:['#ed8052','#ffbd76','#ffe7a7','#529caa','#25445d']
 const blend=minute<650?.06:minute<900?.14:minute<1120?.23:.49
 const shade=lightAt(minute)
 const def=(key,c)=>'<linearGradient id="'+id+key+'" x2="0" y2="1">'+c.map((v,i)=>'<stop offset="'+i/(c.length-1)+'" stop-color="'+v+'"/>').join('')+'</linearGradient>'
 g+='<defs>'+def('sky',stops.slice(0,3))+def('water',stops.slice(3))+def('tint',[0,2,1,6,8].map(i=>'var(--tone'+i+','+shade[i]+')'))+'</defs>'
 g+=rect(0,0,320,228,'url(#'+id+'sky)')
 const sun=far?209:211
 g+='<g class="sunlight">'+dot(sun,108,49,'#fff6ce',.18)+dot(sun,108,34,'#fff9d9',.29)+dot(sun,108,24,'#fff9e2')+'</g>'
 for(let i=0;i<13;i++)g+=path(`M${r()*345-40} ${54+r()*78}q8 -3 19 -3l37 3z`,'#fffae5',r()*.5)
 if(far){
   g+=path('M0 148L58 112 72 118 140 70 151 81 164 83 218 140 275 106 302 133V206H0Z','#7eacc5')
   g+=path('M57 147L140 70 153 83 165 83 202 123 161 105 145 121 131 103 110 127 101 122Z','#f3f5ef')
   g+=path('M140 70L155 84 164 83 219 141 193 129 163 103 156 108 146 86 134 114Z','#b7d1dc')
   g+=path('M45 178L105 135 137 113 165 142 184 134 202 147 258 115 308 131V195Z','#6193a8')
   g+=path('M0 85L37 92 62 122 85 134 107 155 169 178 234 154 261 134 310 116V205H0Z','#367e89')
   g+=path('M-3 109Q25 123 66 155T153 181L220 175 302 141V201H-3Z','#20636e')
   g+=rect(0,182,300,222,'url(#'+id+'water)')
   g+=path('M0 184H297L233 190 205 198 180 189 156 201 138 188 83 195 66 208 51 203Z','#267f8e',.52)
   for(let i=0;i<52;i++){
     let x=2+r()*105,y=184-r()*5,h=4+r()*14
     g+=path(`M${x} ${y}v-${h}l5 -4 5 4v${h}z`,['#ffe9cb','#efbe84','#b7ddd5'][i%3])
     g+=path(`M${x-1} ${y-h}l6 -5 6 5Z`,'#933f3b')
   }
   g+=path('M70 185V152H78V185Z','#ffecda')+path('M69 153L74 125 79 153Z','#263e51')+dot(74,157,2.4,'#423744')
   for(let i=0;i<21;i++){
     const x=251+r()*55,y=184-r()*4,h=12+r()*41
     g+=path(`M${x} ${y}l9 -${h} 9 ${h}Z`,i%3?'#145868':'#124752')
   }
   g+=path('M0 210L0 189 72 185 115 190 53 198Z','#174e5d')
 }else{
   g+=path('M0 114Q53 96 114 142T232 152L300 126V205H0Z','#bb6c69')
   const houses=['#ed8561','#f8c46e','#fff1d2','#e1b1a2','#f6e1aa','#96bfc0','#ffda94']
   for(let j=0;j<3;j++){
    for(let x=-5;x<302;){
     const w=10+Math.round(r()*12),h=19+Math.round(r()*22),y=126+22*j+Math.min(62,x*.46)-Math.max(0,x-183)*.29
     g+=rect(x,y-h,w,h,houses[Math.floor(r()*houses.length)])+rect(x+w-4,y-h,4,h,'#7a3254',.32)
     g+=path(`M${x-1} ${y-h}l${w*.22} -5h${w*.65}l${w*.13+2} 5z`,j===2?'#9c3837':'#ba4a3c')
     for(let row=0;row<Math.floor(h/8);row++)for(let col=0;col<2;col++)g+=rect(x+2+col*(w-5)/2,y-h+3+row*8,2.6,4.6,'#513644',.89)
     x+=w-.5
    }
   }
   g+=rect(46,102,13,38,'#f9d99f')+rect(44,100,17,5,'#fff1c8')+rect(47,88,11,13,'#fff4d7')+rect(50,91,5,8,'#8a5960')
   g+=path('M45 90L48 86 52 68 57 86 60 90Z','#604050')
   g+=rect(0,194,300,208,'url(#'+id+'water)')+rect(0,190,300,6,'#503545')
   g+='<g stroke="#3b363e" fill="none" stroke-width="2.2"><path d="M92 191Q198 98 315 184M92 197Q198 110 315 192M78 151H308M78 147H308M92 191H320"/>'
   for(let x=102;x<300;x+=9){const h=147+Math.max(0,(x-202)**2*.0042);g+=`<path d="M${x} 149V${h}" stroke-width="1.5"/>`}
   g+='</g>'
 }
 for(let i=0;i<112;i++)g+=rect(r()*300,197+r()*75,r()*24,1.1,i%4?'#ffeac5':'#0a425e',r()*.4)
 const x=variant===1?184:variant===2?96:138
 g+=`<g transform="translate(${x} 218)"><path d="M-19 0H19L13 5H-11Z" fill="#1e3341"/><path d="M1 -32V-2H16Z" fill="#fff5df"/><path d="M-1 -26V-2H-13Z" fill="#ffcd88"/><path d="M0 -34V0" stroke="#1b3645" stroke-width="1"/></g>`
 for(let j=0;j<4;j++)g+=`<path d="M${115+10*j} ${89+Math.sin(j)*4}q3 -2 5 1q2 -4 6 -3" fill="none" stroke="#273850" stroke-width="1"/>`
 g+=`<rect width="300" height="400" fill="url(#${id}tint)" style="opacity:var(--skyMix,${blend})"/>`
 return `<svg class="art" viewBox="0 26 300 345" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${g}</svg>`
}

const $=q=>document.querySelector(q), $$=q=>[...document.querySelectorAll(q)]
const paths={home:"M4 4h16v16H4zM8 4v16M11 9h6",ideas:"M5 18L2 6l12-3 .8 3M7 8l13-1 1 13-13 1z",day:"M3 5l6-2 6 3 6-2v15l-6 2-6-3-6 2zM9 3v15M15 6v15",album:"M4 4h16v16H4zM4 16l5-6 6 6 3-3 2 2M15 8h.1",next:"M9 6l6 6-6 6",back:"M20 12H4M11 5l-7 7 7 7",up:"M12 20V4m-7 7 7-7 7 7",check:"M4 12l5 5L20 6",cash:"M3 6l14-3v4M3 7h18v13H3zM21 11h-7v5h7",clock:"M12 3a9 9 0 1 1-.01 0M12 7v5l3 2",plus:"M12 4v16M4 12h16",pin:"M20 10c0 5-8 12-8 12S4 15 4 10a8 8 0 1 1 16 0M15 10a3 3 0 1 1-6 0 3 3 0 1 1 6 0",expand:"M14 4h6v6M20 4l-7 7M10 20H4v-6m0 6 7-7",undo:"M9 4l-6 6 6 6M3 10h11q7 0 7 8",heart:"M12 20L4 12C-2 4 8 1 12 7c4-6 14-3 8 5Z",sun:"M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1"}
const ico=(k,n=22)=>`<svg width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${paths[k]}"/></svg>`
const btn=(a,t,c='action',label='')=>`<button class="${c}" data-a="${a}" ${label?'aria-label="'+label+'"':''}>${t}</button>`
const face=i=>`<span class="face"><svg viewBox="0 0 64 64" aria-hidden="true">
<rect width="64" height="64" fill="${['#ffd19d','#b2dacc','#d0baff'][i]}"/>
<path d="M12 54V30C6 3 53 -3 52 26L56 55Z" fill="${['#6d352b','#201a2a','#20233e'][i]}"/>
<path d="M8 66Q8 47 32 47T56 66" fill="${['#dd5746','#3a4593','#227667'][i]}"/>
<path d="M18 23q12 4 17-8 0 6 12 9v12q-1 14-15 14T18 36Z" fill="${['#ffb287','#d6895a','#ffc993'][i]}"/>
<path d="M25 29v3m14-3v3m-12 7q5 5 10 0" fill="none" stroke="#262031" stroke-width="2.2" stroke-linecap="round"/>
${i===1?'<path d="M16 25Q3 16 19 13 22 2 29 9 42 -2 43 11 59 12 48 25Q34 14 16 25" fill="#201a2a"/><path d="M17 35Q32 57 47 35Q46 51 31 51T17 35" fill="#201a2a"/>':i===2?'<path d="M14 24Q14 5 33 5T51 24Z" fill="#ee784a"/><rect x="12" y="19" width="41" height="6" rx="3" fill="#ff9564"/>':''}</svg></span>`
const people=['Lena','Marek','Du']
const faces=()=>btn('3','<span class="faces">'+[0,1,2].map(face).join('')+'<b>Zu dritt</b></span>','row','Reisegruppe')
const views=['Reise','Ideen','Tagesplan','Gruppe','Reisekasse','Auswahl','Einplanen','Stadtplan','Ort','Rückblick','Moment','Titelbild','Reisen','Reisetage','Notiz']
// Ergänzungen zum Prototyp Album-Reisen. Die Nummern sind stabile Ziele für die Navigation.
const groups = [
 ['Erste Reise',15,16,17,18],
 ['Reisen',19,20,12,21,0,22,53,54],
 ['Ideen',1,23,5,24,25,26],
 ['Sammlung',27,28,29,30],
 ['Tagesplan',2,13,6,7,8,31,55,56],
 ['Album',9,32,33,10,14,11,57],
 ['Gruppe',3,34,35,36],
 ['Unterlagen',37,38,39,40,41],
 ['Ausgaben',42,4,43,44],
 ['Reisehilfe',45,46,47],
 ['Profil',48,49,50,51,52]
]
const sections=groups.map(g=>g.slice(1)), titles=groups.map(g=>g[0])
views[9]='Album'
views.push('Reise ohne Datum','Erste Idee','Tag ohne Datum','Erstes Foto','Erster Start','Neue Reise','Reise mit Datum','Reisemenü',
 'Alle angesehen','Idee hinzufügen','Orte entdecken','Vorschläge','Sammlung','Neuer Beitrag','Beitrag','Aussortiert','Ort bearbeiten',
 'Kamera und Fotos','Rückblick','Einladen','Einladung öffnen','Dein Name','Unterlagen','Flug','Unterkunft','PDF importieren','Angaben prüfen',
 'Erste Ausgabe','Ausgabe hinzufügen','Aufteilung','Reisehilfe','Gespräch','Vorlieben','Profil','Papierkorb','Konto löschen','Reise bearbeiten','Reise entfernen','Schnellaktionen','Zeitvorschau','Tag bearbeiten','Karte ohne Orte','Fotoansicht')
Object.assign(paths,{
 calendar:'M4 5h16v16H4zM4 10h16M8 3v4m8-4v4',
 sparkle:'M10 3Q10 12 2 12Q10 12 10 21Q10 12 18 12Q10 12 10 3M19 3v6m-3-3h6',
 menu:'M5 12h.2M12 12h.2M19 12h.2',person:'M12 3a9 9 0 1 1-.01 0M12 7a3 3 0 1 1-.01 0M5 18q7-7 14 0',
 camera:'M3 7h5l2-3h4l2 3h5v13H3zM12 10a3.5 3.5 0 1 1-.01 0',close:'M5 5l14 14M5 19L19 5',
 file:'M5 2h9l5 5v15H5zM14 2v6h5M9 12h6M9 16h6', inbox:'M3 14l4-9h10l4 9v5H3zM3 14h6l1 2h4l1-2h6'
})
let demo={}
const groupFor=id=>sections.findIndex(g=>g.includes(id))
const heading=(name,back,right='')=>'<div class="introHead">'+btn(back,ico('back',20),'round','Zurück')+'<h1>'+name+'</h1>'+right+'</div>'
const primary=(a,title,icon='')=>btn(a,(icon?ico(icon,19):'')+title,'action')
const me=()=>btn(3,'<i>Du</i>','me','Reisegruppe')
const caption=(actionId,title,icon)=>btn(actionId,ico(icon,19)+'<b>'+title+'</b>'+ico('next',16),'inside')
const imageFor=()=>({prag:'ReisePrag',luzern:'ReiseLuzern',porto:'ReisePorto',paris:'StudioParis'}[(demo.city||'Paris').toLowerCase()]||'ReiseSee')
const titleCity=()=>escapeText(demo.city||'Paris')
const shortDate=()=>demo.date||'22. bis 26. Dezember'
function intro(id){
 const dated=id===21, cityName=titleCity()
 const back=btn(12,ico('back',19),'round','Reisen')
 const home='<div class="introHead">'+back+'<div><h2>'+cityName+'</h2><small>'+(dated?shortDate():'Reisedaten noch offen')+'</small></div>'+me()+btn(22,ico('menu'),'round','Mehr')+'</div>'
 const crumb=btn(12,cityName+ico('next',13),'citylink')
 const heads={
  16:'<div class="spread"><h1>Ideen</h1>'+me()+'</div><div class="spread">'+crumb+action(27,ico('inbox',17)+' Sammlung')+'</div>',
  17:'<div class="spread">'+btn(12,ico('back',15)+cityName,'row')+me()+'</div><h1>Tagesplan</h1>',
  18:heading('Album',12)
 }
 const defaults=['Was möchtest du sehen?',dated?'Alle fünf Tage sind noch frei.':'Sammle Orte, die dir gefallen.',dated?'':caption(51,'Zeitraum festlegen','calendar'),primary(24,'Idee hinzufügen','plus')]
 const [title,sub,link,cta]=({
   16:['Deine erste Idee','Merke dir Orte und Links für deine Reise.',caption(25,'Orte entdecken','sparkle'),primary(24,'Erste Idee hinzufügen','plus')],
   17:['Wann geht’s los?','Mit einem Zeitraum kannst du deine Ideen auf die Reisetage verteilen.','',primary(51,'Zeitraum festlegen','calendar')],
   18:['Platz für Erinnerungen','Hier findest du deine Fotos und besuchten Orte nach Reisetag.',caption(56,'Karte öffnen','day'),primary(32,'Erstes Foto hinzufügen','album')]
 })[id]||defaults
 const img=imageFor(), suffix=img==='StudioParis'?({16:'Soir',17:'Nuit'}[id]||''):''
 const from=new Date((demo.start||'2026-12-22')+'T12:00:00Z'),to=new Date((demo.end||'2026-12-26')+'T12:00:00Z')
 const total=Math.max(1,Math.min(3660,Math.round((to-from)/86400000)+1||5))
 const dates=Array.from({length:total},(_,i)=>new Date(+from+i*86400000))
 const strip=dated?'<div class="weekday">'+dates.map((v,i)=>btn('weekday'+i,v.toLocaleDateString('de-DE',{weekday:'short'})+'<b>'+v.getUTCDate()+'</b>',i===(demo.day||0)?'sel':'')).join('')+'</div>':''
 return '<div class="intro">'+(heads[id]||home)+'<div class="portrait '+(img==='StudioParis'?'':'wide')+'" style="--art:url(assets/'+img+suffix+'.png)"><div><h2>'+title+'</h2><p>'+(dated?(total===1?'Dein Reisetag ist noch frei.':'Alle '+total+' Tage sind noch frei.'):sub)+'</p>'+link+'</div></div>'+strip+cta+'</div>'
}
const cell=(id,title,sub='',icoName='pin')=>line(id,'<i class="token">'+ico(icoName,20)+'</i>',title,sub)
const input=(label,key,example,type='text')=>'<label class="field">'+label+'<input autocomplete="off" type="'+type+'" data-key="'+key+'" value="'+escapeText(demo[key]||'').replaceAll('"','&quot;')+'" placeholder="'+example+'"></label>'
const hero=(img,title,sub='')=>'<div class="miniArt" style="background-image:linear-gradient(transparent 25%,#0b1021c9),url(assets/'+img+'.png)"><strong>'+title+'</strong>'+sub+'</div>'
const panel=(title,back,body,cta='',extra='')=>'<div class="panel">'+heading(title,back,extra)+'<div class="panelBody">'+body+'</div>'+cta+'</div>'
const note=t=>'<p class="blurb">'+t+'</p>'
const list=(...rows)=>'<div class="sheetList">'+rows.join('')+'</div>'
const sampleChoices=(items)=>items.map((v,i)=>btn('topic'+i,v,demo['topic'+i]?'chip chosen':'chip')).join('')
function more(id){
 switch(id){
 case 15:case 16:case 17:case 18:case 21:return intro(id)
 case 19:return '<div class="panel"><div class="spread"><h1>Reisen</h1>'+btn(48,ico('person',27),'round','Profil')+'</div>'+note('Noch keine Reise')+'<div class="panelBody">'+btn(12,hero('ReisePrag','Prag','Beispielreisen ansehen  ›'),'demoTrip')+'</div>'+action(35,'Einladung öffnen')+primary(20,'Reise erstellen','plus')+'</div>'
 case 20:case 51:return panel(id===20?'Neue Reise':'Reise bearbeiten',id===20?19:15,
 hero(imageFor(),id===20?'Wohin geht’s?':titleCity())+input('Reiseziel','city','Paris')+
 '<h3>Zeitraum</h3><div class="dateChoice">'+btn('setDates','Mit Daten',demo.openDate?'':'sel')+btn('openDates','Weiß ich noch nicht',demo.openDate?'sel':'')+'</div>'+
 (demo.openDate?'':input('Von','start','', 'date')+input('Bis','end','', 'date')),primary('create',id===20?'Reise erstellen':'Speichern'))
 case 22:return panel('Reise',15,hero(imageFor(),titleCity())+list(cell(34,'Einladen','','person'),cell(37,'Unterlagen','','file'),cell(4,'Ausgaben','','cash'),cell(32,'Fotos','','camera'),cell(45,'Reisehilfe','','sparkle'),cell(51,'Reise bearbeiten','','calendar'),cell(52,'Reise löschen','','close')))
 case 23:return panel('Ideen',12,'<div class="finished"><img src="assets/ReisePrag.png" alt=""><h2>Alle Ideen angesehen</h2>'+note('Du kannst deine Auswahl jederzeit ändern.')+'</div>',primary(5,'Auswahl öffnen')+action('undo','Letzte Stimme zurücknehmen'))
 case 24:case 31:return panel(id===24?'Neue Idee':'Ort bearbeiten',id===24?16:8,hero('ReisePrag',id===24?'Neuer Ort':data[detail][0])+input('Ort','place',id===24?'Wo möchtest du hin?':data[detail][0])+input('Kategorie','category','Sehenswürdigkeit')+input('Notiz','comment','Was macht den Ort besonders?')+input('Link','url','https://','url'),primary('storeIdea','Speichern'))
 case 25:return panel('Entdecken',16,input('Stadt','search','Paris')+'<h2>Was interessiert dich?</h2><div class="chips">'+sampleChoices(['Architektur','Kunst','Parks','Aussicht','Geschichte','Museen','Märkte','Cafés'])+'</div>',primary(26,'Orte anzeigen','sparkle'))
 case 26:return panel('Vorschläge',25,hero('StudioParisSoir','Paris')+list(...['Musée d’Orsay','Jardin du Luxembourg','Montmartre','Pont Neuf'].map((p,i)=>cell('suggest'+i,p,['Kunst','Park','Aussicht','Architektur'][i]))),primary(25,'Themen ändern'))
 case 27:return panel('Sammlung',16,note('Links und Notizen zur Reise')+list(cell(29,escapeText(demo.post||'Ein Abend an der Moldau'),'Lena · Notiz','file'),cell(29,'Prager Gärten','Marek · Link','pin')),primary(28,'Beitrag hinzufügen','plus'))
 case 28:return panel('Neuer Beitrag',27,input('Link','source','https://','url')+input('Notiz','post','Was möchtest du dir merken?'),primary(27,'Speichern'))
 case 29:return panel('Beitrag',27,hero('ReisePrag','Moldau')+note(escapeText(demo.post||'Lass uns zum Sonnenuntergang am Fluss entlanggehen.'))+'<h2>Orte</h2>'+cell(8,'Karlsbrücke','Kleinseite')+input('Kommentar','reply','Dein Kommentar'),primary(27,'Fertig'))
 case 30:return panel('Aussortiert',5,list(...[4,5].map(i=>line('restore'+i,thumb(i),data[i][0],'Zurückholen',ico('undo')))))
 case 32:return panel('Fotos',18,hero('StudioParis','Dein erstes Foto')+note('Den Ort kannst du auch später ergänzen.'),primary('cameraDemo','Foto aufnehmen','camera')+btn('photoDemo','Aus Mediathek wählen','action soft'))
 case 33:if(!vis.length)return more(18);return '<div class="panel"><div class="story">'+picture(recall,'full',tm[recall])+'<div class="spread">'+btn(9,ico('close'),'round','Schließen')+'<b>'+(vis.indexOf(recall)+1)+' / '+vis.length+'</b></div><div class="storyCopy"><h1>'+data[recall][0]+'</h1><p>'+escapeText(notes[recall]??data[recall][3])+'</p></div></div><div class="spread">'+action('prevSlide','‹ Zurück')+action('nextSlide','Weiter ›')+'</div></div>'
 case 34:return panel('Einladen',3,hero('ReisePrag',trip().name)+note('Wer den Link erhält, kann der Reise beitreten.')+list(cell(3,'Reisegruppe','Lena, Marek und du','person')),primary('inviteDemo','Einladungslink erstellen'))
 case 35:return panel('Einladung',19,input('Einladungslink','invite','Link einsetzen')+note('Füge den Link aus deiner Einladung ein.'),primary(36,'Reise beitreten'))
 case 36:return panel('Dein Name',35,input('Name','name','Wie heißt du?')+note('So sehen dich die anderen auf der Reise.'),primary(3,'Weiter'))
 case 37:return panel('Unterlagen',22,list(cell(38,'Flug nach Prag','Do, 7. Oktober · 08:40','file'),cell(39,'Hotel Josef','7. bis 10. Oktober','home'),cell(41,'Buchung.pdf','PDF · 2 Seiten','file')),primary(40,'Unterlage hinzufügen','plus'))
 case 38:return panel('Flug',37,hero('ReisePrag','BER → PRG','7. Oktober')+input('Flugnummer','flight','AB 104')+input('Abflug','depart','08:40')+input('Ankunft','arriveAt','09:45'),primary(37,'Speichern'))
 case 39:return panel('Unterkunft',37,input('Name','hotel','Hotel Josef')+input('Adresse','address','Rybná 20, Prag')+input('Check-in','in','15:00')+input('Check-out','out','11:00'),primary(37,'Speichern'))
 case 40:return panel('PDF importieren',37,hero('ReiseSee','Reiseunterlagen')+note('Übernimm Flugzeiten und Unterkunft aus einer Buchungsbestätigung.'),primary(41,'Beispiel-PDF öffnen','file'))
 case 41:return panel('Angaben prüfen',37,note('Buchung.pdf')+list(cell(38,'Flug','Berlin → Prag · 08:40','file'),cell(39,'Hotel Josef','3 Nächte','home')),primary(37,'Übernehmen'))
 case 42:return panel('Ausgaben',22,hero('ReisePorto','Reisekasse')+note('Hier kannst du gemeinsame Kosten aufteilen.'),primary(43,'Erste Ausgabe eintragen','plus'))
 case 43:return panel('Neue Ausgabe',4,input('Wofür?','item','Abendessen')+input('Betrag in €','sum','63,00','number')+list(cell(44,'Aufteilen','Zu gleichen Teilen','cash'),cell(3,'Bezahlt von','Du','person')),primary('saveExpense','Ausgabe speichern'))
 case 44:return panel('Aufteilung',43,note('Wer teilt sich die Kosten?')+people.map((p,i)=>line('split'+i,face(i),p,'',ico(demo['split'+i]?'plus':'check'))).join(''),primary(43,'Übernehmen'))
 case 45:return panel('Reisehilfe',22,note('Was möchtest du planen?')+list(cell(46,'Was geht bei Regen?','','sparkle'),cell(46,'Zeit für eine Pause','','clock'),cell(47,'Vorlieben','','heart')),primary(46,'Frage stellen'))
 case 46:return panel('Gespräch',45,'<p class="chat self">'+escapeText(demo.question||'Was geht bei Regen?')+'</p><p class="chat">Das Nationalmuseum liegt direkt am Wenzelsplatz. Danach passt eine Kaffeepause in der Altstadt.</p>'+cell(24,'Als Idee merken','','plus')+input('Deine Frage','question','Nachricht'),primary('askDemo','Senden'))
 case 47:return panel('Vorlieben',45,note('Die Reisehilfe fragt dich, bevor sie sich etwas merkt.')+'<div class="chips">'+sampleChoices(['Zu Fuß','Kurze Wege','Museen','Vegetarisch'])+'</div>',primary(45,'Fertig'))
 case 48:return panel('Profil',12,input('Dein Name','name','Du')+list(cell('theme','Darstellung',demo.dark?'Dunkel':'Hell','sun'),cell(49,'Papierkorb','','file'),cell(50,'Konto löschen','','close')),primary(12,'Fertig'))
 case 49:return panel('Papierkorb',48,hero('ReiseSee','Papierkorb')+note('Entfernte Reisekopien bleiben hier, bis du den Papierkorb leerst.'),primary(48,'Fertig'))
 case 50:return panel('Konto löschen',48,note('Deine eigenen Gruppenreisen werden auch für alle Mitreisenden gelöscht.')+list(cell(3,'Prag','Eigene Gruppenreise','person'),cell(3,'Porto','Mitglied','person'))+note('In dieser Vorschau bleiben alle Daten erhalten.'),primary('deleteDemo','Löschung prüfen')+action(48,'Abbrechen'))
 case 53:return panel('Hinzufügen',0,list(cell(24,'Idee','','ideas'),cell(32,'Fotos','','camera'),cell(43,'Ausgabe','','cash'),cell(40,'Unterlage','','file'),cell(45,'Reisehilfe','','sparkle')),primary(0,'Schließen'))
 case 54:return panel('Zeitvorschau',0,hero('ReisePrag',days[day],labelDate(day))+input('Uhrzeit','clock','10:45','time')+list(...ordered().map(i=>line('loc'+i,thumb(i),data[i][0],tm[i]))),primary(0,'Zum Reiseplan'))
 case 55:return panel('Tag bearbeiten',2,note(labelDate(day))+list(...ordered().map(i=>line('choose'+i,thumb(i),data[i][0],tm[i])))+action(5,'Aus Ideen wählen'),primary(2,'Fertig'))
 case 56:return panel('Karte',18,hero('ReiseParis',titleCity())+'<h2>Noch keine Orte</h2>'+note('Orte mit Reisetag stehen hier. Ideen siehst du als Punkte auf der Karte.'),primary(24,'Ort hinzufügen','plus'))
 case 57:return panel('Foto',9,'<div class="story" style="height:100%">'+picture(recall,'full',tm[recall])+'<div class="storyCopy"><h1>'+data[recall][0]+'</h1></div></div>',primary(9,'Fertig'))
 case 52:return panel('Reise löschen',22,hero(imageFor(),titleCity())+note('Wenn du diese Gruppenreise löschst, verlieren alle den Zugriff.'),primary('deleteDemo','Reise löschen')+action(22,'Abbrechen'))
 }
}

const data=[
 ['Karlsbrücke','08:40','Kleinseite','Vor neun war es fast still auf der Brücke. Dann kam das erste Boot.','river',212,101,0],
 ['St. Nikolaus','10:45','Malá Strana','Vom Turm aus sehen wir bis zur Teynkirche.','city',108,65,1],
 ['Lokál','13:00','Kleinseite','Ein langer Tisch direkt am Fenster.','park',150,134,2],
 ['An der Moldau','19:30','Flussufer','Wie wär’s mit einem Spaziergang, wenn die Lichter angehen?','river',288,152,0],
 ['Petřín','18:15','Aussichtspunkt','Schaffen wir es zum Sonnenuntergang auf den Hügel?','park',40,109,1],
 ['Über den Dächern','11:30','Altstadt','Von hier kann man die ganze Altstadt sehen.','city',268,59,1],
 ['Kampa','17:45','Park','Unser erster Abend im Grünen.','park',144,164,1],
 ['Josefov','14:15','Altstadt','Nach dem Regen kam die Sonne zurück.','city',245,40,0],
 ['Früh am Fluss','09:30','Moldau','Ein letztes Frühstück am Wasser.','river',179,89,2]
]
const trips=[
 {name:'Prag',country:'Tschechien',start:7,month:'Oktober',short:'Okt.',temp:'14°',weather:'Abends klar',land:['MALÁ STRANA','STARÉ MĚSTO','Moldau']},
 {name:'Porto',country:'Portugal',start:12,month:'August',short:'Aug.',temp:'24°',weather:'Sonnig',land:['RIBEIRA','GAIA','Douro']},
 {name:'Luzern',country:'Schweiz',start:10,month:'Juni',short:'Juni',temp:'18°',weather:'Leichte Brise',land:['ALTSTADT','NEUSTADT','Reuss']}
]
const details=[null,[
 ['Ponte Luís I','Douro','Der erste Blick über den Douro.'],
 ['Sé do Porto','Altstadt','Von hier sehen wir die roten Dächer.'],
 ['Mercado do Bolhão','Markthalle','Die frischen Feigen sind ein Traum.'],
 ['Ribeira','Uferpromenade','Wie wär’s mit einem Abend am Wasser, direkt an der Brücke?'],
 ['Jardim do Morro','Aussicht','Von der Wiese aus geht die Sonne über Porto unter.'],
 ['São Bento','Bahnhof','Schauen wir uns die blauen Fliesen an?'],
 ['Virtudes','Park','Eine Pause unter den Bäumen.'],
 ['Clérigos','Baixa','Von oben sah der Weg so kurz aus.'],
 ['Foz do Douro','Atlantik','Kaffee am Meer zum Abschied.']
],[
 ['Kapellbrücke','Reuss','Am Morgen war die Brücke noch fast leer.'],
 ['Museggmauer','Altstadt','Von der Mauer aus sieht man den See.'],
 ['Weinmarkt','Altstadt','Ein Tisch im Schatten des Brunnens.'],
 ['Am See','Seeufer','Wollen wir zum Abendlicht noch eine Runde am See drehen?'],
 ['Gütsch','Aussicht','Von da sehen wir die ganze Stadt.'],
 ['Hofkirche','Altstadt','Treffen wir uns auf der Treppe?'],
 ['Inseli','Park','Ein Nachmittag am Wasser.'],
 ['Jesuitenkirche','Reuss','Der Fluss spiegelte die Türme.'],
 ['Nationalquai','Promenade','Das letzte Schiff war schon unterwegs.']
]]
const basePlaces=structuredClone(data)
let city=0,store=[],planDay=2,notes={},drafts={}
const trip=()=>trips[city]
const date=t=>t.start+'. bis '+(t.start+3)+'. '+t.month
const labelDate=(d)=>days[d]+', '+(trip().start+d)+'. '+trip().month
function saveTrip(){
 store[city]={votes,vis,stops,tm,day,chosen,recall,cover,clock,mode,detail,history,member,expense,notes,drafts,planDay}
}
function switchTrip(i){
 saveTrip();city=i
 for(const [idx,d] of basePlaces.entries()){
   data[idx]=d.slice()
   if(i){const [name,kind,note]=details[i][idx];data[idx][0]=name;data[idx][2]=kind;data[idx][3]=note}
 }
 if(store[i])({votes,vis,stops,tm,day,chosen,recall,cover,clock,mode,detail,history,member,expense,notes,drafts,planDay}=store[i])
 else{resetTrip()}
}
function resetTrip(){
 votes={};vis=[6,7,0];stops=[[6],[7],[0,1,2],[8]];tm=data.map(d=>d[1]);chosen=3;day=2;recall=0;cover=0;clock=1170;detail=1;mode=0;history=[];member=-1;expense=-1;notes={};drafts={};planDay=2
}
function tripList(){
 return `<div class="spread triptitle"><h1>Reisen</h1>${initials()}</div><p class="sub">Mit Lena und Marek</p><div class="triplist">${trips.map((t,i)=>{
 const cv=(city===i?cover:store[i]?.cover)??0
 const hour=(city===i?tm:store[i]?.tm)?.[cv]??basePlaces[cv][1]
 const pic=i?landscape(i,'i'+cv+'list',mins(hour)):art('i'+cv+'list',hour,{river:basePlaces[cv][4]==='river',park:basePlaces[cv][4]==='park',trace:true})
 return btn('trip'+i,`<span class="panorama">${pic.replace("0 26 300 345","0 70 300 150")}</span><span class="citytext"><strong>${t.name}</strong><span>${date(t)}</span></span><i>${ico(i===city?'check':'next',16)}</i>`,'stripcard '+(city===i?'current':''),'Reise nach '+t.name+' öffnen')
 }).join('')}</div>`
}
const initials=()=>btn('3','<span class="initials"><i>L</i><i>M</i><i>Du</i></span>','row','Lena, Marek und du')
function phoneHead(title,sub,right){
 return `<div class="phoneHead"><div><h1>${title}</h1>${btn('12',sub+' '+ico('next',13),'citylink','Reise wechseln')}</div>${right}</div>`
}
function dayView(){
 const memory=mode===1,entries=ordered().filter(i=>vis.includes(i))
 const head=phoneHead(days[day],(trip().start+day)+'. '+trip().month+' · Tag '+(day+1)+' von 4',btn('13','<b>'+trip().temp+'</b>'+trip().weather,'forecast','Reisetag auswählen'))
 const seg=`<div class="switch"><i style="translate:${memory?'100%':'0'} 0"></i>${btn('route','Route','').replace('<button','<button aria-pressed="'+!memory+'"')}${btn('memories','Erinnerung','').replace('<button','<button aria-pressed="'+memory+'"')}</div>`
 const list=ordered().map((i,k)=>{
 const isNext=i===next(),arrived=vis.includes(i)
 return `<div class="stop ${isNext?'current':''}"><span class="time">${tm[i]}</span><i class="rail ${arrived?'seen':''}"></i><div class="rbody">${btn('loc'+i,data[i][0],'placename')}<small>${arrived?'Besucht · '+data[i][2]:isNext?'Als Nächstes · '+data[i][2]:data[i][2]}</small>${isNext?btn('arrived'+i,'Angekommen'):''}</div></div>`
 }).join('')
 const journal=entries.map(i=>btn('mem'+i,picture(i,'memory',tm[i])+'<span><small>'+tm[i]+' Uhr</small><b class="serif">'+data[i][0]+'</b></span>','memo gap')+'<p class="excerpt">'+escapeText(notes[i]||data[i][3])+'</p>').join('')
 return head+seg+`<div class="switchview">${memory?journal||'<div class="block push"><h2>Ein freier Tag</h2><p class="sub">Wenn ihr einen Ort besucht, beginnt hier euer Rückblick.</p>'+action('route','Route öffnen')+'</div>':map()+'<div class="routes">'+list+'</div>'}${btn('13','Anderen Tag wählen','action soft gap')}</div>`
}
const escapeText=s=>s.replaceAll('&','&amp;').replaceAll('"','&quot;').replaceAll("'","&#39;").replaceAll('<','&lt;').replaceAll('>','&gt;')
function chooseDay(){
 return top(trip().name,'',2)+'<h1>Vier Tage</h1><p class="sub">'+date(trip())+'</p>'+stops.map((ids,i)=>btn('pick'+i,thumb(ids[0])+'<div><h3>'+days[i]+', '+(trip().start+i)+'.</h3><small>'+ids.length+(ids.length===1?' Halt':' Halte')+' · '+ids.filter(j=>vis.includes(j)).length+' besucht</small></div>'+(i===day?ico('check'):ico('next')),'line')).join('')+btn('5','Ein Ziel hinzufügen','action push')
}
function editor(){
 return top('Moment','',10)+`<h1>Deine Notiz</h1><p class="sub">${data[recall][0]} · ${tm[recall]} Uhr</p><div class="postcard">${picture(recall,'write',tm[recall])}</div><textarea aria-label="Deine Notiz" placeholder="Was möchtest du behalten?" maxlength="240">${escapeText(drafts[recall]??notes[recall]??data[recall][3])}</textarea><div class="spread">${action('clear','Notiz leeren')}${btn('save','Speichern','action save')}</div>`
}
function planner(){
 const t=data[chosen]
 return `<div class="detail bleed">${picture(chosen,'timed',time(clock))}${top(btn('1',ico('back'),'round','Zurück zu Ideen'),'<span class="pill">'+trip().name+'</span>')}</div>
 <div class="sheet"><h1 class="serif">${t[0]}</h1><p class="sub">${votes[chosen]==='r'?'Du bist dafür · ':''}${people[t[7]]}s Vorschlag</p>
 <div class="daystrip">${days.map((d,k)=>btn('slot'+k,d.slice(0,2)+'<b>'+(trip().start+k)+'</b>',k===planDay?'active':'')).join('')}</div>
 <div class="spread"><h2>Uhrzeit</h2><strong data-clock class="amount">${time(clock)}</strong></div>
 <input aria-label="Uhrzeit" type="range" min="480" max="1320" step="15" value="${clock}"><div class="spread"><small>08:00</small><small>22:00</small></div>
 <div class="gap">${btn('plan',days[planDay]+' um '+time(clock)+' einplanen')}</div>
 <div class="spread">${action('5','Zur Auswahl')}${action('revise','Neu bewerten')}</div></div>`
}

const days=['Donnerstag','Freitag','Samstag','Sonntag']
const picture=(i,s='pic',t=data[i][1])=>city?landscape(city,'i'+i+s,mins(t),i%3):art('i'+i+s,t,{river:data[i][4]==='river',park:data[i][4]==='park',trace:true})
const thumb=i=>`<span class="illo">${picture(i,'thumb')}</span>`
const top=(text,right='',back=null)=>`<div class="top">${back===null?'<span class="row">'+text+'</span>':btn(back,ico('back',20)+text,'row')}${right}</div>`
const line=(a,first,title,sub,extra=ico('next',17))=>btn(a,first+`<div><h3>${title}</h3><small>${sub}</small></div>`+extra,'line')
let pages,chapter,votes,vis,stops,tm,day,chosen,recall,cover,clock,mode,detail,history,member,expense,speed=1,big=false
const time=m=>String(Math.floor(m/60)).padStart(2,'0')+':'+String(m%60).padStart(2,'0')
function init(){
 city=0;store=[];basePlaces.forEach((v,i)=>data[i]=v.slice());resetTrip();chapter=0;pages=sections[0].slice();big=false;demo={start:"2026-12-22",end:"2026-12-26"}
}
const stack=()=>[3,4,5].filter(n=>!votes[n])
const ordered=()=>stops[day].slice().sort((a,b)=>tm[a].localeCompare(tm[b]))
const next=()=>ordered().find(n=>!vis.includes(n))
const action=(a,t)=>btn(a,t,'link')
let mapID=0;function map(bigview=false){
 const ids=ordered(),pts=ids.map(i=>data[i].slice(5,7).join(',')).join(' ')
 let svg=`<svg viewBox="0 0 330 196" preserveAspectRatio="none" aria-hidden="true">          <defs>
            <pattern id="district${++mapID}" width="57" height="46" patternTransform="rotate(-21)" patternUnits="userSpaceOnUse">
              <path d="M1 1h19v16H1zM24 1h31v16H24zM1 20h33v24H1zM38 20h17v24H38z" fill="#dfdcd6"/>
              <path d="M6 4h9v9H6zM28 5h20v7H28zM7 25h18v13H7zM42 25h9v13h-9z" fill="#eeeae5"/>
            </pattern>
          </defs>
          <rect width="330" height="196" fill="#faf9f4"/><rect width="330" height="196" fill="url(#district${mapID})"/>
          <path d="M-5 138Q35 122 42 100T86 128L126 220H0M0 0H82L74 28 12 60H0M123 0H246L224 21Q154 40 123 0" fill="#bccfb7"/>
          <g stroke="#fffdf8" stroke-linecap="round" fill="none" stroke-width="5">
            <path d="M5 118L108 65 142 96 186 122 317 98 344 117M92 0L119 76 162 210M0 56L108 65 204 29 273 71 297 0M18 224L47 100 149 143 174 205M173 0L164 47 142 96 174 132 189 200M313 0L271 68 331 127M344 22L256 117 302 173 347 154M10 151L147 133 226 153 300 139"/>
          </g>
          <path d="M273 -10C250 39 202 45 212 99S270 152 233 215" fill="none" stroke="#90bfd2" stroke-width="34"/>
          <path d="M205 118Q210 149 229 144L224 125Z" fill="#aac6a4"/>
          <path d="M178 109L258 91M215 17L276 50M196 181L289 161" stroke="#fffdf8" stroke-width="6"/>
          <g fill="#615f63" font-size="9" font-weight="600" letter-spacing="1.3"><text x="21" y="34">${trip().land[0]}</text><text x="238" y="123">${trip().land[1]}</text></g>
          <text x="230" y="45" transform="rotate(-52 230 45)" fill="#315f73" font-size="10" font-style="italic">${trip().land[2]}</text>

 <polyline points="${pts}" stroke="#30205a" stroke-dasharray="2 7" stroke-width="3.6" fill="none" stroke-linecap="round"/></svg>`
 const marks=ids.map((i,k)=>`<span style="display:grid;place-items:center;position:absolute;top:${data[i][6]/1.96}%;left:${data[i][5]/3.3}%;transform:translate(-50%,-50%);width:44px;height:44px">${btn('loc'+i,vis.includes(i)?ico('check',18):k+1,'round','Zum Ort '+data[i][0]).replace('class="round"',`class="round" style="width:32px;min-height:32px;height:32px;background:${vis.includes(i)?'#246b53':i===next()?'#5435ce':'#fff'};color:${vis.includes(i)||i===next()?'white':'#211942'};font-weight:680;box-shadow:0 0 0 2px #fff,0 4px 8px #1113"`)}</span>`).join('')
 return `<div class="map ${bigview?'bigmap':''}">${svg}<span class="label">${ids.length} ${ids.length===1?'Halt':'Halte'} · Skizze</span>${marks}${!bigview?btn('7',ico('expand',18),'round','Karte vergrößern'):''}</div>`
}
function card(i,back=false){
 const p=data[i]
 return `<div class="poster ${back?'behind':''}" ${back?'aria-hidden="true"':'tabindex="0" role="group" aria-label="Idee '+p[0]+'. Mit den Pfeiltasten rechts zustimmen, links ablehnen, oben aufschieben."'}>${picture(i,'swipe')}
 <div class="intro spread"><span class="pill author"><b>${people[p[7]][0]}</b>Von ${people[p[7]]}</span><span class="pill">${4-stack().length} von 3</span></div>
 <div class="info"><span class="cap">${p[2]} · ${p[1]}</span><h2 class="serif">${p[0]}</h2><p>„${p[3]}“</p><div class="tag"><i class="yes"></i><i class="${i===4?'yes':''}"></i><i></i>${i===4?'Lena und Marek sind':people[p[7]]+' ist'} dafür</div></div><div class="feedback"><b></b></div></div>`
}
function screen(id){
 if(id>=15)return more(id)
 if(id===1&&!stack().length)return more(23)
 const found=next()??ordered()[0],p=data[detail],m=data[recall]
 switch(id){
 case 0:return '<div class="introHead">'+btn(12,ico('back',19),'round','Reisen')+'<div><h2>'+trip().name+'</h2><small>'+date(trip())+'</small></div>'+initials()+btn(22,ico('menu'),'round','Mehr')+'</div>'+
 btn('loc'+found,picture(found,'focus',tm[found])+'<strong>'+data[found][0]+'</strong>'+tm[found]+' Uhr · '+(next()===undefined?'Besucht':'Als Nächstes'),'focusStop')+
 '<div class="spread"><b>'+labelDate(day)+'</b>'+action(54,ico('clock',16)+(demo.clock||'10:06'))+'</div><div class="weekday">'+days.map((d,i)=>btn('focusday'+i,d.slice(0,2)+'<b>'+(trip().start+i)+'</b>',day===i?'sel':'')).join('')+'</div>'+
 '<div class="spread push"><h2>Reiseplan</h2>'+action(55,'Bearbeiten')+'</div>'+
 ordered().filter(i=>i!==found).map(i=>line('loc'+i,thumb(i),data[i][0],tm[i]+' Uhr')).join('')+
 list(cell(37,'Unterlagen','','file'),cell(4,'Ausgaben','','cash'),cell(45,'Reisehilfe','','sparkle'))+primary(53,'Hinzufügen','plus')
 case 12:return tripList()
 case 13:return chooseDay()
 case 14:return vis.length?editor():screen(9)
 case 1:{const a=stack();return phoneHead('Ideen',trip().name+' · '+date(trip()),history.length?btn('undo',ico('undo',19)+' Zurück','row'):initials())+(a.length?`<div class="deck">${a[1]?card(a[1],true):''}${card(a[0])}</div><div class="spread legend"><span>← Dagegen</span><span>↑ Später</span><span>Dafür →</span></div>`:`<div class="block push">${thumb(chosen)}<h2 class="push">Alle Ideen angesehen</h2><p class="sub">Ihr könnt eure Auswahl jederzeit ändern.</p>${btn('5','Auswahl öffnen')}${action('undo','Letzte Stimme zurücknehmen')}</div>`)}
 case 2:return dayView()
 case 3:return top(trip().name,'',0)+`<h1>Zu dritt</h1><p class="sub">${date(trip())} · ${trip().name}</p><div class="groupArt">${[0,1,2].map(face).join('')}</div><h2>Wer plant mit?</h2>${people.map((n,i)=>line('person'+i,face(i),n,member===i?data.filter(d=>d[7]===i).map(d=>d[0]).slice(0,2).join(' · '):i===2?'Reise erstellt':'Mit dabei',ico(member===i?'check':'next',17))).join('')}${action('4','Gemeinsame Ausgaben →')}`
 case 4:return top(trip().name,faces(),0)+`<h1>Reisekasse</h1><div class="donut"><div><small>Zusammen</small><b class="amount">187,50 €</b><small>62,50 € pro Kopf</small></div></div><h2>Ausgaben</h2>${['Unterkunft','Essen','Bahn'].map((n,i)=>line('cost'+i,`<span style="background:${['#6346df','#fc9e59','#9ad9c0'][i]};width:13px;height:13px;border-radius:6px"></span>`,n,expense===i?['29,00 €','21,00 €','12,50 €'][i]+' pro Person':'Bezahlt von '+['Lena','Marek','dir'][i],'<b>'+['87,00 €','63,00 €','37,50 €'][i]+'</b>')).join('')}`
 case 5:return top('Ideen','',1)+`<h1>Eure Auswahl</h1><p class="sub">Eine Stimme plant noch keinen Ort ein.</p>${[3,4,5].map(i=>line('choose'+i,thumb(i),data[i][0],stops.flat().includes(i)?'Im Plan · '+tm[i]:({r:'Du bist dafür',l:'Du bist dagegen',u:'Für später'}[votes[i]]||'Noch offen'))).join('')}<div class="block push"><h3>Noch mal überlegen?</h3><p class="sub">Öffne eine Idee, um sie einzuplanen oder erneut zu bewerten.</p>${action('1','Zum Stapel →')}</div>`
 case 6:return planner()
 case 7:return top('Tagesplan',days[day],2)+map(true)+`<div class="sheet"><h2>${next()===undefined?'Zuletzt besucht':'Als Nächstes'}</h2>${line('loc'+found,thumb(found),data[found][0],tm[found]+' Uhr')}${action('2','Alle Halte anzeigen')}</div>`
 case 8:return `<div class="detail bleed">${picture(detail,'place',tm[detail])}${top(btn('2',ico('back'),'round','Zum Tagesplan'),'<span class="pill">'+tm[detail]+' Uhr</span>')}</div><div class="sheet"><h1 class="serif">${p[0]}</h1><p class="sub">${p[2]} · ${days[day]}</p><div class="row">${face(p[7])}<p>${p[3]}</p></div><div class="push">${btn(vis.includes(detail)?'mem'+detail:'arrive',vis.includes(detail)?'Erinnerung öffnen':'Angekommen')}</div><div class="spread">${action('7','Auf der Karte')}${vis.includes(detail)?action('reverse','Besuch aufheben'):action('2','Tagesplan')}</div></div>`
 case 9:if(!vis.length)return top(trip().name,action('11','Titelbild'))+'<h1>Unser Album</h1><p class="sub">Noch kein Besuch. Markiere einen Halt, wenn ihr da seid.</p>'+btn('2','Zum Tag');return top(trip().name,action('11','Titelbild'))+`<h1>Unser Album</h1><p class="sub">${vis.length} gemeinsame Momente</p>${btn('mem'+vis.at(-1),picture(vis.at(-1),'album',tm[vis.at(-1)])+'<span class="serif">'+data[vis.at(-1)][0]+'</span>','memo')}<h2 class="push">Erinnerungen</h2>${vis.slice().reverse().map(i=>line('mem'+i,thumb(i),data[i][0],days[stops.findIndex(a=>a.includes(i))]+' · '+tm[i])).join('')}`
 case 10:if(!vis.length)return screen(9);return `<div class="view">${picture(recall,'full',tm[recall])}${top(btn('9',ico('back'),'round','Zum Album'),'<span class="pill">'+tm[recall]+' Uhr</span>')}<div class="viewtext"><h1 class="serif">${m[0]}</h1><p>${escapeText(notes[recall]??m[3])}</p><div class="row">${face(m[7])}${people[m[7]]}</div></div></div><div class="spread push">${action('previous','← Vorheriger')}${action('14','Notiz bearbeiten')}${action('next','Nächster →')}</div>`
 case 11:return top('Album','',9)+`<h1>Titelbild</h1><p class="sub">Wähle ein Motiv für deine Reise.</p>${btn('0',picture(cover,'selected',tm[cover])+'<span class="serif">'+trip().name+'</span>','memo')}<div class="row push" style="overflow-x:auto;padding:5px">${[...new Set([3,6,0,...vis])].map(i=>btn('cover'+i,thumb(i),'row',data[i][0]).replace('class="row"','class="row" style="border-radius:15px;outline:'+(i===cover?'3px solid #5639d2':'none')+'"')).join('')}</div><div class="push">${btn('0','Reise ansehen')}</div>`
 }
}
const status=`<div class="status" aria-hidden="true">10:24<i></i><svg width="68" height="13" viewBox="0 0 70 13" fill="currentColor"><path d="M0 8h3v4H0zM4 6h3v6H4zM8 4h3v8H8zM12 2h3v10h-3zM23 4Q31 -2 39 4L37 6Q31 1 25 6ZM26 7Q31 3 36 7l-2 2q-3-2-6 0zm3 3q2-2 4 0l-2 2z"/><rect x="45" y="1" width="21" height="11" rx="3" fill="none" stroke="currentColor" opacity=".45"/><rect x="47" y="3" width="15" height="7" rx="1"/><path d="M68 4q3 2 0 5Z"/></svg></div>`
function dayTransition(k,dir){
 const phone=$$('.phone')[k]
 animate(phone.querySelector('.switch i'),[{transform:'translateX('+dir*100+'%)'},{transform:'none'}],260)
 animate(phone.querySelector('.switchview'),[{opacity:.25,translate:(dir*-12)+'px 0'},{opacity:1,translate:'0 0'}],230)
}
function chooseCity(i){
 const origin=document.querySelector('[data-a="trip'+i+'"]')?.getBoundingClientRect()
 const changed=city!==i
 if(changed)switchTrip(i)
 pages=[0];chapter=1;big=true
 build()
 const hero=document.querySelector('.cover')
 if(hero&&origin){
  const to=hero.getBoundingClientRect(),scale=to.width/360
  animate(hero,[{transformOrigin:'top left',transform:'translate('+((origin.left-to.left)/scale)+'px,'+((origin.top-to.top)/scale)+'px) scale('+(origin.width/to.width)+','+(origin.height/to.height)+')',borderRadius:'26px'},{transformOrigin:'top left',transform:'none',borderRadius:'0px'}],410)
  animate(hero.nextElementSibling,[{opacity:0,translate:'0px 12px'},{opacity:1,translate:'0 0'}],240,130)
 }
 animate(document.querySelector('.poster:not(.behind)'),[{opacity:.25,transform:'translateY(18px)'},{opacity:1,transform:'none'}],300,30)
}
const openPlanner=i=>{chosen=i;planDay=stops.findIndex(ids=>ids.includes(i));if(planDay<0)planDay=day;clock=mins(tm[i])}

const reduced=matchMedia('(prefers-reduced-motion: reduce)'),narrow=matchMedia('(max-width:654px)')
const factor=()=>reduced.matches?0:speed
const ease='cubic-bezier(.22,.78,.2,1)'
function animate(el,frames,duration=260,delay=0){
 if(!el||!factor())return
 return el.animate(frames,{duration:duration*factor(),delay:delay*factor(),easing:ease,fill:'backwards'})
}
const cat=id=>id===57?3:[55,56].includes(id)?2:id>=15?([16,23,24,25,26,27,28,29,30].includes(id)?1:id===17?2:[18,32,33].includes(id)?3:0):[0,3,4,12].includes(id)?0:[1,5,6].includes(id)?1:[2,7,8,13].includes(id)?2:3
function render(k,old,fx=''){
 const slot=$$('.slot')[k],phone=slot.firstChild,id=pages[k],index=cat(id)
 const former=phone.querySelector('.screen'),sy=former?.scrollTop||0

 let html=screen(id)
 if(id===12)html+=primary(20,'Reise erstellen','plus')+action(48,'Profil')
 if(id===2)html+=action(55,'Tag bearbeiten')
 if(id===3)html+=primary(34,'Einladen','plus')
 if(id===4)html+=(demo.item?cell(43,escapeText(demo.item),escapeText(demo.sum||'0')+' €','cash'):'')+primary(43,'Ausgabe hinzufügen','plus')
 if(id===5)html+=action(30,'Aussortiert')+action(27,'Sammlung')
 if(id===8)html+=action(31,'Ort bearbeiten')
 if(id===9)html='<div class="albumPage"><div class="panelBody">'+html+'</div>'+(vis.length?primary(33,'Rückblick ansehen'):'')+btn(32,'Kamera und Fotos','action soft')+'</div>'
 const base=`<section class="screen" data-id="${id}" aria-label="${views[id]}">${html}</section>`
 phone.innerHTML=base+status+`<nav aria-label="Album"><i class="track" style="transform:translateX(${100*index}%)"></i>${[0,1,2,9].map((x,j)=>btn([15,16,17,18,21].includes(id)?[demo.dated||id===21?21:15,16,17,18][j]:(j===0&&(id===0||id===12)?12:x),ico(['home','ideas','day','album'][j],23)+['Reise','Ideen','Tag','Album'][j]+(j===1&&id<15&&stack().length?'<small>'+stack().length+'</small>':''),'').replace('<button','<button '+(j===index?'aria-current="page"':''))).join('')}</nav>`
 setCaption(k,id)
 phone.classList.toggle('dark',!!demo.dark)
 const active=phone.firstChild
 phone.style.setProperty('--snappy',160*factor()+'ms');phone.style.setProperty('--move',260*factor()+'ms')
 if(old===id&&fx!=='day'&&id!==2)active.scrollTop=sy
 if(old!==undefined&&old!==id){
  animate(phone.querySelector('.track'),[{transform:'translateX('+100*cat(old)+'%)'},{transform:'translateX('+index*100+'%)'}],260)
  const isScene=[6,8,10].includes(id)
  animate(active,[{opacity:.3,transform:'translateY(9px)'},{opacity:1,transform:'none'}],210)
  if(isScene)animate(active.querySelector('.sheet,.viewtext'),[{transform:'translateY(44px)',opacity:.4},{transform:'none',opacity:1}],330,55)
  if(isScene)animate(active.querySelector('.art'),[{transform:'scale(1.13)'},{transform:'scale(1)'}],420)
  if(id===7||old===7&&id===2){
   const el=active.querySelector('.map')
   if(el){
    const from=id===7?'translateY(117px) scale(.89,.51)':'translateY(-117px) scale(1.13,1.96)'
    animate(el,[{transform:from,transformOrigin:'top center',borderRadius:id===7?'26px':'0px'},{transform:'none',transformOrigin:'top center',borderRadius:id===7?'0px':'24px'}],420)
   }
  }
  if(id===3)active.querySelectorAll('.groupArt .face').forEach((el,j)=>animate(el,[{scale:'.78',opacity:0},{scale:'1',opacity:1}],290,j*48))
  if(id===4)animate(active.querySelector('.donut'),[{clipPath:'circle(0% at 50% 50%)'},{clipPath:'circle(74% at 50% 50%)'}],340)
 }
 if(fx==='day')active.querySelectorAll('.stop').forEach((e,j)=>animate(e,[{opacity:0,translate:'0 9px'},{opacity:1,translate:'0 0'}],200,35*j))
 if(fx==='cover'||fx==='next')animate(active.querySelector('.memo .art,.view .art'),[{clipPath:'circle(0% at 50% 65%)'},{clipPath:'circle(120% at 50% 65%)'}],400)
 if(fx==='undo')animate(active.querySelector('.poster:not(.behind)'),[{transform:'translateX(-22%)',opacity:.3},{transform:'none',opacity:1}])
 const poster=active.querySelector('.poster:not(.behind)')
 if(poster)bindSwipe(poster,k)
 const field=active.querySelector('textarea')
 if(field){const noteId=recall;field.oninput=()=>{drafts[noteId]=field.value}}
 const slider=active.querySelector('input[type=range]')
 if(slider)updateLight(active.querySelector(".detail .art"),clock);
 if(slider)slider.oninput=()=>{
    clock=+slider.value;active.querySelector('[data-clock]').textContent=time(clock)
    const el=active.querySelector('.detail .art')
    updateLight(el,clock)
    active.querySelector('[data-a="plan"]').textContent=days[planDay]+' um '+time(clock)+' einplanen'
    slider.setAttribute('aria-valuetext',time(clock)+' Uhr')
 }
 if(id===2&&fx==='planned'){
   const target=active.querySelector('.routes [data-a="loc'+chosen+'"]')
   if(target){
     const y=(target.getBoundingClientRect().bottom-active.getBoundingClientRect().top)/(slot.clientWidth/360)
     active.scrollTop+=Math.max(0,y-625)
     animate(target,[{background:'#dacffd'},{background:'transparent'}],620)
   }
 }
}
function toast(k,msg,a,title='Zurück'){
 const phone=$$('.phone')[k]
 phone.querySelector('.toast')?.remove()
 const el=document.createElement('div')
 el.className='toast';el.setAttribute('role','status');el.textContent=msg
 if(a)el.insertAdjacentHTML('beforeend',btn(a,title,''))
 phone.append(el)
 animate(el,[{opacity:.1,translate:'0 10px'},{opacity:1,translate:'0 0'}],190)
 setTimeout(()=>el.remove(),4000)
}
function go(k,id,fx='',all=false){
 const old=pages[k]
 pages[k]=id
 render(k,old,fx)
 if(all)pages.forEach((v,j)=>{if(j!==k&&$$('.phone')[j])render(j,v,fx)})
 if(k===0&&(big||narrow.matches))$('#select').value=id
}
function bindSwipe(el,k){
 let point=null,busy=false
 const feedback=el.querySelector('.feedback'),behind=el.parentElement.querySelector('.behind')
 const dirs={r:['Dafür','#164e43aa'],l:['Dagegen','#861e42a8'],u:['Später','#2315519c']}
 function move(e){
   const scale=el.closest('.slot').clientWidth/360,dx=(e.clientX-point.x)/scale,dy=(e.clientY-point.y)/scale
   const dir=Math.abs(dx)>Math.abs(dy)*1.45?dx>0?'r':'l':-dy>Math.abs(dx)*1.45?'u':null
   const t=dir?Math.min(1,(dir==='u'?-dy:Math.abs(dx))/88):0
   if(factor())el.style.transform='translate('+dx+'px,'+(dir==='u'?dy:dy*.22)+'px) rotate('+dx*.025+'deg)'
   if(behind&&factor())behind.style.transform='translateY('+12*(1-t)+'px) scale('+(.96+t*.04)+')'
   feedback.style.opacity=t;feedback.style.background=dirs[dir]?.[1]||'';feedback.firstChild.textContent=dirs[dir]?.[0]||''
   return t>=1?dir:null
 }
 async function end(dir){
   if(busy)return
   point=null
   if(!dir){
     for(const node of [el,behind])if(node){const before=node.style.transform||'none';node.style.transform='';animate(node,[{transform:before},{transform:getComputedStyle(node).transform}],225)}
     feedback.style.opacity=0;return
   }
   busy=true
   const i=stack()[0],target={r:'translateX(132%)',l:'translateX(-132%)',u:'translateY(-124%)'}[dir]
   const anim=animate(el,[{transform:el.style.transform||'none'},{transform:target}],200)
   if(anim)await anim.finished.catch(()=>{})
   if(!el.isConnected||i!==stack()[0])return
   history.push(i);votes[i]=dir
   if(dir==='r'){openPlanner(i);go(k,6,'',true)}
   else {go(k,1,'',true);toast(k,dir==='u'?'Für später gemerkt':'Stimme gespeichert','undo')}
 }
 el.onpointerdown=e=>{if(e.button||!e.isPrimary||busy||point)return;point={x:e.clientX,y:e.clientY,id:e.pointerId};el.setPointerCapture(e.pointerId)}
 el.onpointermove=e=>{if(point?.id===e.pointerId)move(e)}
 el.onpointerup=e=>{if(point?.id===e.pointerId)end(move(e))}
 el.onpointercancel=el.onlostpointercapture=e=>{if(point?.id===e.pointerId)end(null)}
 el.onkeydown=e=>{const d={ArrowLeft:'l',ArrowRight:'r',ArrowUp:'u'}[e.key];if(d&&!e.repeat&&!point){e.preventDefault();end(d)}}
}
function act(k,a){
 const n=Number(a.replace(/\D/g,'')),id=pages[k]
 if(extraAction(k,a,n,id))return
 if(/^\d+$/.test(a)){if(n===2)mode=0;go(k,n);return}
 if(a.startsWith('trip')){chooseCity(n);return}
 if(a.startsWith('slot')){planDay=n;go(k,6);return}
 if(a==='clear'){drafts[recall]='';$$('.screen')[k].querySelector('textarea').value='';return}
 if(a==='save'){
  const value=$$('.screen')[k].querySelector('textarea').value.trim()
  delete drafts[recall];if(value)notes[recall]=value;else delete notes[recall]
  go(k,10,'',true);toast(k,value?'Notiz gespeichert':'Originaltext wiederhergestellt');return
 }
 if(a==='memories'||a==='route'){
  const selected=+(a==='memories')
  if(mode===selected)return
  mode=selected;go(k,2,'',true);dayTransition(k,mode?-1:1);return
 }
 if(a.startsWith('pick')){day=n;mode=0;go(k,2,'day',true);return}
 if(a.startsWith('arrived')){detail=n;act(k,'arrive');return}
 if(a==='undo'){if(history.length)delete votes[history.pop()];go(k,1,'undo',true);return}
 if(a==='revise'){history=history.filter(i=>i!==chosen);delete votes[chosen];go(k,1,'undo',true);return}
 if(a==='plan'){
   if(vis.includes(chosen)){toast(k,'Schon besucht','loc'+chosen,'Ansehen');return}
   tm[chosen]=time(clock);stops=stops.map(ids=>ids.filter(i=>i!==chosen));stops[planDay].push(chosen)
   day=planDay;mode=0
   if(!big&&!narrow.matches&&pages[1-k]===2){
    go(k,1,'planned',true)
   }else go(k,2,'planned',true)
   toast(k,days[day]+' um '+tm[chosen]+' Uhr','choose'+chosen,'Ändern');return
 }
 if(a==='arrive'){
   if(!vis.includes(detail))vis.push(detail);recall=detail;go(k,10,'',true);toast(k,'Im Album gespeichert','revert'+detail);return
 }
 if(a==='reverse'||a.startsWith('revert')){
   if(a!=='reverse')detail=n
   day=stops.findIndex(ids=>ids.includes(detail))
   vis=vis.filter(i=>i!==detail);recall=vis.at(-1)??0;mode=0;go(k,2,'day',true);return
 }
 if(a==='next'||a==='previous'){recall=vis[(vis.indexOf(recall)+(a==='next'?1:-1)+vis.length)%vis.length];go(k,10,'next',true);return}
 if(a.startsWith('day')){day=n;go(k,2,'day',true)}
 if(a.startsWith('loc')){detail=n;day=stops.findIndex(s=>s.includes(n));go(k,8,'',true)}
 if(a.startsWith('mem')){recall=n;go(k,10,'',true)}
 if(a.startsWith('cover')){cover=n;go(k,11,'cover',true)}
 if(a.startsWith('cost')){expense=expense===n?-1:n;go(k,id)}
 if(a.startsWith('person')){member=member===n?-1:n;go(k,id)}
 if(a.startsWith('choose')){openPlanner(n);go(k,6,'',true)}
}
function extraAction(k,a,n,id){
 if(a.startsWith('focusday')){day=n;go(k,0,'day')}
 else if(a==='create'){
   if(!demo.city?.trim())demo.city='Paris'
   if(!demo.openDate){
     const dt=v=>new Date(v+'T12:00:00')
     const from=dt(demo.start),to=dt(demo.end)
     if(!Number.isFinite(+from)||!(to>=from)){toast(k,'Prüfe den Zeitraum.');return true}
     const fmt=d=>d.toLocaleDateString('de-DE',{day:'numeric',month:'long'})
     demo.date=fmt(from)+(demo.start===demo.end?'':' bis '+fmt(to))
     demo.day=0;demo.dated=true
   }else demo.dated=false
   go(k,demo.dated?21:15)
 }else if(a==='setDates'||a==='openDates'){
   demo.openDate=a==='openDates';go(k,id)
 }else if(a.startsWith('weekday')){demo.day=n;go(k,21)}
 else if(a.startsWith('topic')||a.startsWith('split')){demo[a]=!demo[a];go(k,id)}
 else if(a.startsWith('suggest')){demo.place=['Musée d’Orsay','Jardin du Luxembourg','Montmartre','Pont Neuf'][n];go(k,24)}
 else if(a==='storeIdea'){
   const i=id===24?3:detail
   if(!demo.place?.trim()&&id===24){toast(k,'Gib einen Ort ein.');return true}
   if(demo.place)data[i][0]=escapeText(demo.place)
   if(demo.comment)data[i][3]=escapeText(demo.comment)
   if(demo.category)data[i][2]=escapeText(demo.category)
   delete votes[i];history=history.filter(v=>v!==i)
   go(k,id===24?1:8,'',true)
 }else if(a==='theme'){demo.dark=!demo.dark;go(k,48)}
 else if(a==='saveExpense'){go(k,4);toast(k,'Ausgabe als Beispiel gespeichert.')}
 else if(a.startsWith('restore')){delete votes[n];go(k,1)}
 else if(a==='nextSlide'||a==='prevSlide'){recall=vis[(vis.indexOf(recall)+(a==='nextSlide'?1:-1)+vis.length)%vis.length];go(k,33)}
 else if(a.endsWith('Demo')){
   const msg={deleteDemo:'Vorschau · Es wird nichts gelöscht.',cameraDemo:'Kamera nur in der iPhone-App verfügbar.',photoDemo:'Beispielfoto geöffnet.',inviteDemo:'Vorschau · Keine Einladung versendet.',askDemo:'Beispielantwort · Kein Live-Chat.'}
   if(a==='photoDemo')go(k,57)
   if(a==='askDemo')go(k,46)
   toast(k,msg[a])
 }else return false
 return true
}
function size(){
 $$('.slot').forEach(el=>{const ratio=el.clientWidth/360;el.style.height=754*ratio+'px';el.firstChild.style.transform='scale('+ratio+')'})
}
function setCaption(k,id){
 const label=$$('.zoom')[k]
 label.innerHTML='<span>'+String(id+1).padStart(2,'0')+'</span>'+views[id]+ico('expand',16)
 label.onclick=()=>big?changeChapter(groupFor(id)):single(id)
 if(big||narrow.matches)$('#select').value=id
}
function build(){
 const ids=big||narrow.matches?[pages[0]]:pages
 $('.stage').style.gridTemplateColumns=ids.length===1?'minmax(0,390px)':''
 $('.stage').style.justifyContent='center'
 $('.stage').innerHTML=ids.map((_,k)=>'<article><button class="zoom"></button><div class="slot"><div class="phone" data-k="'+k+'"></div></div></article>').join('')
 ids.forEach((_,k)=>render(k))
 size()
 $('#select').value=big||narrow.matches?pages[0]:'all'
 $('#chapters').innerHTML=titles.map((t,i)=>'<button data-c="'+i+'" aria-pressed="'+(chapter===i)+'">'+t+'</button>').join('')
}
function changeChapter(i){chapter=i;big=false;pages=[...sections[i]];build()}
function single(id){big=true;chapter=groupFor(id);pages=[id];build()}
$('.stage').onclick=e=>{
 const b=e.target.closest('button[data-a]');if(!b)return
 const k=+b.closest('.phone').dataset.k
 act(k,b.dataset.a)
}
$('.stage').addEventListener('input',e=>{if(e.target.dataset.key)demo[e.target.dataset.key]=e.target.value})
$('#chapters').onclick=e=>{const b=e.target.closest('button');if(b)changeChapter(+b.dataset.c)}
$('#select').innerHTML='<option value="all">Alle '+views.length+' Ansichten</option>'+sections.map((g,i)=>'<optgroup label="'+titles[i]+'">'+g.map(j=>'<option value="'+j+'">'+views[j]+'</option>').join('')+'</optgroup>').join('')
$('#select').onchange=e=>e.target.value==='all'?changeChapter(chapter):single(+e.target.value)
$('#reset').onclick=()=>{init();build()}
narrow.addEventListener('change',build)
window.addEventListener('resize',size)
init();build()
})();
