from pathlib import Path
d=Path.home()/'Movies/Album-Moodboard/Atelier'
for name in ['I','II']:
 s=(d/(name+'.html')).read_text().replace('document.body.style.cssText','document.body.dataset.theme').replace('select(data.length===5&&data[0][0]===6?1:0)', '''document.querySelector("main").style.display="none"
document.body.style="display:grid;grid-template-columns:repeat(5,1fr);gap:3px"
let j=0
function test(){
 select(j);let callback=ref.onload
 ref.onload=()=>{callback();for(let x of [0,.5,1]){
 set(x);let c=document.createElement('canvas');c.width=400;c.height=880;c.getContext('2d').drawImage(cv,0,0,400,880);c.style.gridColumn=j+1;c.style.gridRow=1+x*2;document.body.append(c)
 }
 console.log(n,document.querySelectorAll('.triptych button').length)
 if(++j<data.length)test()}
}
test()''')
 (d/('test'+name+'.html')).write_text(s)
