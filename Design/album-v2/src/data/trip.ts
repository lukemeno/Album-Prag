// Reisedaten für den Prototyp. Übernommen aus der SwiftUI-App (Models.swift, BoardingPass.swift, VisitedTrack.swift)
// und dem Gemini-Prototyp: Reisetage So 4. bis Fr 9. Oktober 2026, Stopps mit echten Koordinaten, Ideen mit Stimmen.
// Statt Fotos trägt jeder Ort ein generiertes Plakat (Motiv, zwei Druckfarben, Variante).

export type Category = 'Aussicht' | 'Sehenswert' | 'Essen & Trinken' | 'Shopping' | 'Idee'

/** Bildmotive der Plakate. Jeder Ort bekommt ein geometrisches Motiv statt eines Fotos. */
export type Motif =
  | 'bridge' | 'towers' | 'dome' | 'castle' | 'roofs' | 'sunset' | 'lamp' | 'cup'
  | 'clock' | 'boat' | 'letter' | 'vinyl' | 'lattice' | 'spiral'

/** Zwei Druckfarben auf einem Papier, wie bei einem Risographen. */
export type Palette = 'sonne' | 'ziegel' | 'nacht' | 'moldau' | 'kupfer'

export interface Art {
  motif: Motif
  palette: Palette
  /** Variiert die Komposition (Lage der Sonne, Anzahl Türme). */
  seed: number
  /** Großer Buchstabe für das Motiv 'letter'. */
  glyph?: string
}

const art = (motif: Motif, palette: Palette, seed = 0, glyph?: string): Art => ({ motif, palette, seed, glyph })

export type Person = 'Alex' | 'Mia'
export const ME: Person = 'Alex'
export const PARTNER: Person = 'Mia'
export const TRAVELERS: Person[] = [ME, PARTNER]

export interface Stop {
  id: string
  title: string
  time: string
  category: Category
  note: string
  art: Art
  lat: number
  lng: number
  /** Fußweg zum Stopp in Minuten. */
  walk: number
  openUntil?: string
  handwritten?: string
}

export interface FlightLeg {
  direction: 'hin' | 'rueck'
  number: string
  airline: string
  from: string
  fromCity: string
  to: string
  toCity: string
  departure: string
  arrival: string
  boarding: string
  gate: string
  seat: string
  bookingCode: string
  date: string
}

export interface TripDay {
  id: string
  index: number
  weekday: string
  weekdayLong: string
  date: number
  dateLabel: string
  title: string
  weather: string
  km: string
  cover: Art
  flight?: FlightLeg
  stops: Stop[]
}

export const FLIGHTS: Record<'hin' | 'rueck', FlightLeg> = {
  hin: {
    direction: 'hin', number: 'EW 4241', airline: 'Eurowings', from: 'CGN', fromCity: 'Köln', to: 'PRG', toCity: 'Prag',
    departure: '08:10', arrival: '09:20', boarding: '07:40', gate: 'B14', seat: '14A', bookingCode: 'K7Q2LM', date: '04.10.2026',
  },
  rueck: {
    direction: 'rueck', number: 'EW 4242', airline: 'Eurowings', from: 'PRG', fromCity: 'Prag', to: 'CGN', toCity: 'Köln',
    departure: '18:40', arrival: '19:55', boarding: '18:05', gate: 'C3', seat: '11F', bookingCode: 'K7Q2LM', date: '09.10.2026',
  },
}

export const HOTEL = { name: 'Hotel Urban Crème', checkIn: '14:00', checkOut: '11:00' }

const s = (id: string, title: string, time: string, category: Category, artwork: Art, lat: number, lng: number, walk: number, note: string, extra: Partial<Stop> = {}): Stop => ({
  id, title, time, category, art: artwork, lat, lng, walk, note, ...extra,
})

export const DAYS: TripDay[] = [
  {
    id: 'd1', index: 0, weekday: 'So', weekdayLong: 'Sonntag', date: 4, dateLabel: '4. Oktober', title: 'Ankommen',
    weather: '18° sonnig', km: '3,1', cover: art('bridge', 'moldau', 0), flight: FLIGHTS.hin,
    stops: [
      s('savoy', 'Café Savoy', '11:05', 'Essen & Trinken', art('lamp', 'nacht', 1), 50.0806, 14.4072, 11, 'Wiener Kaffeehaus mit Kassettendecke. Erst einmal ankommen.', { openUntil: '22:00', handwritten: 'erster Kaffee!' }),
      s('karlsbruecke', 'Karlsbrücke', '13:30', 'Sehenswert', art('bridge', 'moldau', 0), 50.0865, 14.4114, 9, '30 Statuen, und am Mittag schon voller Musik.', { handwritten: 'Statue 8 berühren' }),
      s('letna', 'Letná-Park', '17:45', 'Aussicht', art('sunset', 'sonne', 0), 50.0955, 14.4166, 18, 'Sonnenuntergang über allen Brücken der Moldau.', { handwritten: 'Sonnenuntergang' }),
    ],
  },
  {
    id: 'd2', index: 1, weekday: 'Mo', weekdayLong: 'Montag', date: 5, dateLabel: '5. Oktober', title: 'Altstadt',
    weather: '16° klar', km: '2,4', cover: art('clock', 'ziegel', 0),
    stops: [
      s('ring', 'Altstädter Ring', '09:30', 'Sehenswert', art('clock', 'ziegel', 0), 50.087, 14.4208, 7, 'Die Astronomische Uhr schlägt zur vollen Stunde.', { handwritten: 'Uhr um 10' }),
      s('tyn', 'Teynkirche', '11:00', 'Sehenswert', art('towers', 'moldau', 0), 50.0878, 14.4227, 3, 'Zwei Türme wie aus einem Märchenbuch.'),
      s('kafka', 'Franz Kafka Museum', '14:30', 'Idee', art('letter', 'ziegel', 2, 'K'), 50.0886, 14.41, 12, 'In der Herget-Ziegelei, direkt am Wasser.', { openUntil: '18:00' }),
      s('jazz', 'Jazz Republic', '20:30', 'Essen & Trinken', art('vinyl', 'nacht', 0), 50.0849, 14.4199, 10, 'Live-Jazz, keine Reservierung nötig.', { handwritten: 'Jazz!' }),
    ],
  },
  {
    id: 'd3', index: 2, weekday: 'Di', weekdayLong: 'Dienstag', date: 6, dateLabel: '6. Oktober', title: 'Burgberg',
    weather: '17° mild', km: '4,2', cover: art('castle', 'sonne', 0),
    stops: [
      s('burg', 'Prager Burg', '09:45', 'Sehenswert', art('castle', 'sonne', 0), 50.0909, 14.4005, 15, 'Früh da sein, bevor die Gruppen kommen.', { handwritten: 'früh hin' }),
      s('nikolaus', 'Nikolauskirche', '12:15', 'Sehenswert', art('dome', 'kupfer', 0), 50.088, 14.4034, 8, 'Grüne Kuppel über der Kleinseite.'),
      s('kleinseite', 'Kleinseite', '14:00', 'Aussicht', art('roofs', 'ziegel', 0), 50.085, 14.408, 6, 'Rote Dächer, kleine Gassen, keine Eile.'),
      s('letka', 'Café Letka', '16:30', 'Essen & Trinken', art('cup', 'sonne', 0), 50.0757, 14.447, 22, 'Kuchen, Licht und eine Lampe namens Relax.', { openUntil: '21:00' }),
    ],
  },
  {
    id: 'd4', index: 3, weekday: 'Mi', weekdayLong: 'Mittwoch', date: 7, dateLabel: '7. Oktober', title: 'Moldau',
    weather: '15° wolkig', km: '3,6', cover: art('boat', 'moldau', 0),
    stops: [
      s('morgenbruecke', 'Karlsbrücke am Morgen', '07:30', 'Aussicht', art('bridge', 'sonne', 1), 50.0862, 14.4112, 9, 'Um halb acht gehört die Brücke euch.', { handwritten: 'leer!' }),
      s('turm', 'Altstädter Brückenturm', '08:30', 'Aussicht', art('towers', 'kupfer', 1), 50.0862, 14.4136, 2, '138 Stufen, dann der beste Blick.'),
      s('naplavka', 'Náplavka', '12:00', 'Essen & Trinken', art('boat', 'moldau', 1), 50.0705, 14.414, 25, 'Markt am Ufer, Mittag auf den Stufen.'),
      s('vysehrad', 'Vyšehrad', '16:00', 'Aussicht', art('castle', 'kupfer', 1), 50.0645, 14.4182, 14, 'Die alte Festung über dem Fluss.'),
    ],
  },
  {
    id: 'd5', index: 4, weekday: 'Do', weekdayLong: 'Donnerstag', date: 8, dateLabel: '8. Oktober', title: 'Treiben lassen',
    weather: '17° sonnig', km: '2,9', cover: art('towers', 'kupfer', 2),
    stops: [
      s('josefov', 'Josefov', '10:00', 'Sehenswert', art('towers', 'ziegel', 2), 50.0899, 14.4185, 8, 'Das jüdische Viertel mit seinen Synagogen.'),
      s('savoy2', 'Café Savoy', '13:00', 'Essen & Trinken', art('cup', 'ziegel', 1), 50.0806, 14.4072, 16, 'Zweiter Besuch, diesmal Torte.', { openUntil: '22:00', handwritten: 'Torte' }),
      s('biergarten', 'Letná Biergarten', '18:00', 'Essen & Trinken', art('sunset', 'kupfer', 1), 50.096, 14.4205, 20, 'Ein Bier unter Kastanien mit Blick auf die Stadt.'),
    ],
  },
  {
    id: 'd6', index: 5, weekday: 'Fr', weekdayLong: 'Freitag', date: 9, dateLabel: '9. Oktober', title: 'Abschied',
    weather: '14° Schauer', km: '1,8', cover: art('sunset', 'nacht', 2), flight: FLIGHTS.rueck,
    stops: [
      s('fruehstueck', 'Frühstück im Savoy', '09:30', 'Essen & Trinken', art('lamp', 'sonne', 0), 50.0806, 14.4072, 11, 'Ein letztes Mal Kassettendecke.'),
      s('abschied', 'Abschiedsblick', '12:00', 'Aussicht', art('roofs', 'nacht', 1), 50.0955, 14.4166, 19, 'Noch einmal über alle Dächer schauen.', { handwritten: 'wiederkommen' }),
    ],
  },
]

export interface Idea {
  id: string
  title: string
  category: Category
  note: string
  art: Art
  author: Person
}

export type Vote = 'ja' | 'nein' | 'offen'
export type VoteBook = Record<string, Partial<Record<Person, Vote>>>

/** Ideen aus Models.swift (Prag-Vorschläge). Mias Stimmen stehen schon fest, Alex stimmt im Stapel ab. */
export const IDEAS: Idea[] = [
  { id: 'certovka', title: 'Čertovka Bootsfahrt', category: 'Idee', note: 'Durch die Kanäle von Klein-Venedig, unter der Karlsbrücke hindurch.', art: art('boat', 'moldau', 2), author: 'Mia' },
  { id: 'alchemie', title: 'Speculum Alchemiae', category: 'Sehenswert', note: 'Alchemie-Museum hinter einem Bücherregal in der Altstadt.', art: art('letter', 'nacht', 0, 'A'), author: 'Mia' },
  { id: 'geister', title: 'Geister- und Legenden-Tour', category: 'Idee', note: 'Abendspaziergang, Treffpunkt Kožná 6.', art: art('towers', 'nacht', 1), author: 'Mia' },
  { id: 'petrin', title: 'Petřín Aussichtsturm', category: 'Aussicht', note: 'Der kleine Eiffelturm über allen roten Dächern.', art: art('lattice', 'sonne', 0), author: 'Mia' },
  { id: 'strahov', title: 'Strahov Bibliothek', category: 'Sehenswert', note: 'Barocke Säle voller Globen und Fresken.', art: art('dome', 'ziegel', 1), author: 'Mia' },
  { id: 'trdelnik', title: 'Old Czech Chimney Cake', category: 'Essen & Trinken', note: 'Trdelník in der Karlova 25, warm aus dem Ofen.', art: art('spiral', 'sonne', 0), author: 'Mia' },
]

export const INITIAL_VOTES: VoteBook = {
  certovka: { Mia: 'ja' },
  alchemie: { Mia: 'ja' },
  geister: { Mia: 'offen' },
  petrin: { Mia: 'ja' },
  strahov: {},
  trdelnik: { Mia: 'ja' },
}

/** Abzüge eines Tages für Erinnerungen und Daumenkino: Tagesplakat plus alle Stopps. */
export interface Memory { id: string; art: Art; title: string; caption: string; numeral?: string }

export function memoriesForDay(day: TripDay): Memory[] {
  return [
    { id: `${day.id}-cover`, art: day.cover, title: `${day.weekdayLong}, ${day.dateLabel}`, caption: day.title, numeral: String(day.date) },
    ...day.stops.map((stop) => ({ id: stop.id, art: stop.art, title: stop.title, caption: `${day.weekday} ${day.date}. · ${stop.time}` })),
  ]
}

export const ALL_STOPS: Stop[] = DAYS.flatMap((day) => day.stops)

export function findStop(id: string): Stop | undefined {
  return ALL_STOPS.find((stop) => stop.id === id)
}

export function dayOfStop(id: string): TripDay | undefined {
  return DAYS.find((day) => day.stops.some((stop) => stop.id === id))
}
