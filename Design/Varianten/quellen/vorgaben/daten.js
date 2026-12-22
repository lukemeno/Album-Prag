// Gemeinsame Beispielreise. Namen, Zeiten und Texte NICHT ändern, nur gestalten.
const REISE={titel:'Prag',von:'Berlin',datum:'11. bis 13. Juni 2027',tage:['Freitag','Samstag','Sonntag'],kurz:['Fr, 11. Juni','Sa, 12. Juni','So, 13. Juni'],
 leute:['Du','Mila','Jonas'],unterkunft:'Zimmer in Malá Strana',jetzt:{tag:1,zeit:'14:05'},ort:[50.0866,14.4130],start:[52.52,13.405]};
// art: essen|sehen|aussicht|shopping|unterkunft|idee|flug · tag: 0..2 = eingeplant, -1 = noch offen · g: [lat,lon] · foto: Name in kit/photos (nur wo vorhanden)
// dafuer: wer zugestimmt hat · ticket: Unterlage vorhanden · wort: Erinnerung nach der Reise
const ORTE=[
{id:'zimmer',n:'Unser Zimmer',art:'unterkunft',tag:0,t:'15:00',s:'Malá Strana',g:[50.0880,14.4035],von:'Mila',quelle:'gebucht',dafuer:['Du','Mila','Jonas'],ticket:'Buchungsbestätigung',wort:'Drei Tage, Fenster zum Hof.'},
{id:'karlsbruecke',n:'Karlsbrücke',art:'sehen',tag:0,t:'17:30',s:'zu Fuß hinüber',g:[50.0865,14.4114],foto:'karlsbruecke',von:'Mila',quelle:'Instagram',dafuer:['Du','Mila','Jonas'],wort:'Einmal hin, einmal zurück.'},
{id:'lokal',n:'Lokál',art:'essen',tag:0,t:'19:30',s:'Tisch für drei',g:[50.0907,14.4252],foto:'lokal',von:'Jonas',quelle:'TikTok',dafuer:['Du','Mila','Jonas'],wort:'Der erste Abend.'},
{id:'savoy',n:'Café Savoy',art:'essen',tag:1,t:'09:30',s:'Frühstück',g:[50.0813,14.4073],von:'Mila',quelle:'TikTok',dafuer:['Du','Mila','Jonas'],wort:'Das lange Frühstück.'},
{id:'petrin',n:'Petřín',art:'aussicht',tag:1,t:'11:30',s:'Aussichtsturm',g:[50.0835,14.3951],foto:'petrin',von:'Jonas',quelle:'Link',dafuer:['Du','Mila','Jonas'],wort:'Oben war es windig.'},
{id:'strahov',n:'Kloster Strahov',art:'sehen',tag:1,t:'14:30',s:'Bibliothek',g:[50.0862,14.3892],foto:'strahov',von:'Du',quelle:'Link',dafuer:['Du','Mila','Jonas'],ticket:'Drei Tickets',wort:'Leise sein und nach oben schauen.'},
{id:'burg',n:'Prager Burg',art:'sehen',tag:1,t:'16:00',s:'Höfe und Dom',g:[50.0909,14.4005],foto:'burg',von:'Mila',quelle:'Instagram',dafuer:['Du','Mila','Jonas'],wort:'So viel Stein, so viel Himmel.'},
{id:'letna',n:'Letná',art:'aussicht',tag:1,t:'19:00',s:'Biergarten',g:[50.0957,14.4200],foto:'letna',von:'Jonas',quelle:'TikTok',dafuer:['Du','Mila','Jonas'],wort:'Bis es dunkel wurde.'},
{id:'naplavka',n:'Náplavka',art:'aussicht',tag:2,t:'10:00',s:'am Ufer entlang',g:[50.0717,14.4141],von:'Mila',quelle:'Instagram',dafuer:['Du','Mila','Jonas'],wort:'Kaffee am Wasser.'},
{id:'vysehrad',n:'Vyšehrad',art:'sehen',tag:2,t:'12:00',s:'Festung am Fluss',g:[50.0644,14.4178],foto:'vysehrad',von:'Du',quelle:'Link',dafuer:['Du','Mila','Jonas'],wort:'Der letzte Spaziergang.'},
{id:'flug',n:'Heimflug',art:'flug',tag:2,t:'17:40',s:'Flughafen Prag',g:[50.1008,14.2600],von:'Du',quelle:'gebucht',dafuer:['Du','Mila','Jonas'],ticket:'Drei Bordkarten',wort:'Bis zum nächsten Mal.'},
{id:'slavia',n:'Kavárna Slavia',art:'essen',tag:-1,vorschlag:1,t:'13:00',s:'Café an der Moldau',g:[50.0815,14.4135],von:'Mila',quelle:'TikTok',dafuer:['Mila','Jonas']},
{id:'riegrovy',n:'Riegrovy sady',art:'aussicht',tag:-1,vorschlag:0,t:'21:00',s:'Park mit Abendsonne',g:[50.0803,14.4437],von:'Jonas',quelle:'TikTok',dafuer:['Mila','Jonas']},
{id:'dox',n:'DOX',art:'sehen',tag:-1,vorschlag:2,t:'14:00',s:'Zentrum für Gegenwartskunst',g:[50.1067,14.4474],von:'Mila',quelle:'Link',dafuer:['Mila']},
{id:'tretboot',n:'Tretboot fahren',art:'idee',tag:-1,vorschlag:2,t:'13:30',s:'nur so eine Idee',g:[50.0790,14.4128],von:'Du',quelle:'notiert',dafuer:['Du']},
{id:'antiquariat',n:'Antiquariat',art:'shopping',tag:-1,vorschlag:0,t:'16:30',s:'alte Postkarten',g:[50.0850,14.4180],von:'Jonas',quelle:'Instagram',dafuer:['Mila','Jonas']}];
// kommt erst dazu, wenn man im Prototyp einen Link einwirft:
const NEU={id:'kampa',n:'Kampa',art:'aussicht',tag:-1,vorschlag:1,t:'13:15',s:'Insel an der Kleinseite',g:[50.0846,14.4079],von:'Du',quelle:'TikTok',dafuer:['Du']};
const ANDERE=[{titel:'Lissabon',datum:'März 2026',ort:[38.72,-9.14],orte:9},{titel:'Südtirol',datum:'Oktober 2025',ort:[46.5,11.35],orte:7}];
