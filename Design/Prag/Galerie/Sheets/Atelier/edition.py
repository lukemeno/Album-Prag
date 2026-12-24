from pathlib import Path
import base64,json
dest=Path.home()/'Movies/Album-Moodboard/Atelier'
dest.mkdir(exist_ok=True)
data=[]
for i,line in enumerate(Path('studies.txt').read_text().strip().splitlines(),1):
 fields=line.split('|')
 assert len(fields)==12,(i,len(fields))
 data.append([i,fields,base64.b64encode(Path(f'../../Art/{i:02}.jpeg').read_bytes()).decode()])
for name,rows in [('Prag',data),('I',data[:5]),('II',data[5:])]:
 out=Path('layout.html').read_text().replace('/*STUDIES*/',json.dumps(rows,ensure_ascii=False)).replace('/*DRAW*/',Path('art.js').read_text()).replace('/*CONTROLS*/',Path('controls.js').read_text())
 (dest/(name+'.html')).write_text(out)
