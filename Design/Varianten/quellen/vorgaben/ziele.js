// Beweis, dass die Gestaltung mit JEDEM Reiseziel funktioniert. Prag aus daten.js ist nur ein Beispiel.
// ZIELE: was die Zielsuche im Prototyp vorschlägt. Freitext ist ebenfalls erlaubt und muss funktionieren (dann ort:null).
const ZIELE=[{titel:'Kyoto',land:'Japan',ort:[35.0050,135.7650]},{titel:'Lofoten',land:'Norwegen',ort:[68.15,13.75]},{titel:'Lissabon',land:'Portugal',ort:[38.72,-9.14]},{titel:'Marrakesch',land:'Marokko',ort:[31.63,-7.99]},{titel:'Mexiko-Stadt',land:'Mexiko',ort:[19.43,-99.13]},{titel:'Bali',land:'Indonesien',ort:[-8.45,115.2]},{titel:'Südtirol',land:'Italien',ort:[46.5,11.35]},{titel:'Prag',land:'Tschechien',ort:[50.0866,14.4130]}];
// Zweite Reise: gerade erst angelegt, keine Fotos, andere Weltgegend.
const REISE2={titel:'Kyoto',von:'Berlin',datum:'3. bis 5. April 2028',tage:['Montag','Dienstag','Mittwoch'],kurz:['Mo, 3. April','Di, 4. April','Mi, 5. April'],leute:['Du','Mila'],ort:[35.0050,135.7650],start:[52.52,13.405]};
const ORTE2=[
{id:'ryokan',n:'Unser Ryokan',art:'unterkunft',tag:0,t:'15:00',s:'Higashiyama',g:[34.9990,135.7780],von:'Du',quelle:'gebucht',dafuer:['Du','Mila'],ticket:'Buchungsbestätigung'},
{id:'nishiki',n:'Nishiki-Markt',art:'essen',tag:0,t:'17:00',s:'einmal quer probieren',g:[35.0050,135.7649],von:'Mila',quelle:'TikTok',dafuer:['Du','Mila']},
{id:'fushimi',n:'Fushimi Inari',art:'sehen',tag:1,t:'07:30',s:'früh, bevor es voll wird',g:[34.9671,135.7727],von:'Mila',quelle:'Instagram',dafuer:['Du','Mila']},
{id:'kiyomizu',n:'Kiyomizu-dera',art:'aussicht',tag:1,t:'16:30',s:'Terrasse über der Stadt',g:[34.9949,135.7850],von:'Du',quelle:'Link',dafuer:['Du','Mila']},
{id:'arashiyama',n:'Arashiyama',art:'sehen',tag:-1,vorschlag:2,t:'09:00',s:'Bambuswald',g:[35.0170,135.6713],von:'Mila',quelle:'TikTok',dafuer:['Mila']},
{id:'philosophenweg',n:'Philosophenweg',art:'aussicht',tag:-1,vorschlag:2,t:'14:00',s:'am Kanal entlang',g:[35.0270,135.7945],von:'Du',quelle:'Link',dafuer:['Du']}];
