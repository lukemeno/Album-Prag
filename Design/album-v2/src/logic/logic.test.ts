// Vor dem Code aufgeschrieben: so kann die Logik scheitern.
// Abstimmung: Stimme verändert den alten Stand (geteilter Zustand); eigene Stimme überschreibt Mias Stimme;
//   Match schon bei einer einzigen Ja-Stimme; ein Nein zählt trotzdem als Match; der Stapel zeigt bereits
//   entschiedene Ideen; Zähler zählen fremde Stimmen mit; Rückgängig lässt die Idee verschwunden; unbekannte Idee stürzt ab.
// Tagesfilter: Fortschritt teilt durch 0; Fortschritt zählt Stopps anderer Tage; nächster Stopp ist schon besucht;
//   Index außerhalb der Reise wirft.
// Besucht: zweimal umschalten ergibt nicht den Ausgangszustand; Umschalten verändert das alte Set;
//   kaputter Speicher führt zum Absturz statt zum Standard.
// Wurfphysik: kleiner, langsamer Zug wirft trotzdem; schneller Wisch mit kleinem Weg wird ignoriert;
//   nach unten wird als Stimme gewertet; Diagonale nimmt die falsche Achse; Gummiband wächst linear weiter;
//   genau 500 px/s gilt schon als Wurf; ein Gegenschwung gegen den Weg wirft trotzdem in die alte Richtung.
// Abriss: negativer Zug ergibt negativen Fortschritt; Länge 0 teilt durch 0; Fortschritt über 1 reißt mehr Löcher
//   als es gibt; bei exakt voller Länge bleibt das letzte Loch ganz; ungerissene Karte bekommt schon eine Zackenkante;
//   die Zackenkante enthält NaN.
// Text: Bindestrich wird fälschlich als Gedankenstrich gemeldet.
import { describe, expect, it } from 'vitest'
import { DAYS, INITIAL_VOTES, IDEAS } from '../data/trip'
import { castVote, clearVote, deckFor, ideaStatus, tally } from './votes'
import { clampDayIndex, dayProgress, focusStop, stopsForDay } from './days'
import { parseStored, toggleVisited } from './visited'
import { decideSwipe, rubberband } from './physics'
import { tearClip, tearProgress, tornHoles } from './tear'
import { findDashes } from './text'

describe('Abstimmung', () => {
  it('verändert den alten Stand nicht', () => {
    const before = structuredClone(INITIAL_VOTES)
    castVote(INITIAL_VOTES, 'certovka', 'Alex', 'ja')
    expect(INITIAL_VOTES).toEqual(before)
  })

  it('behält Mias Stimme, wenn Alex abstimmt', () => {
    const book = castVote(INITIAL_VOTES, 'certovka', 'Alex', 'nein')
    expect(book.certovka).toEqual({ Mia: 'ja', Alex: 'nein' })
  })

  it('Match erst, wenn beide ja sagen', () => {
    expect(ideaStatus(INITIAL_VOTES, 'certovka')).toBe('wartet')
    const book = castVote(INITIAL_VOTES, 'certovka', 'Alex', 'ja')
    expect(ideaStatus(book, 'certovka')).toBe('match')
  })

  it('ein Nein verwirft die Idee', () => {
    const book = castVote(INITIAL_VOTES, 'petrin', 'Alex', 'nein')
    expect(ideaStatus(book, 'petrin')).toBe('verworfen')
  })

  it('Offen bleibt offen, auch wenn Mia ja sagt', () => {
    const book = castVote(INITIAL_VOTES, 'petrin', 'Alex', 'offen')
    expect(ideaStatus(book, 'petrin')).toBe('offen')
  })

  it('der Stapel zeigt nur Ideen ohne eigene Stimme, in fester Reihenfolge', () => {
    const book = castVote(INITIAL_VOTES, 'alchemie', 'Alex', 'ja')
    const deck = deckFor(IDEAS, book, 'Alex').map((idea) => idea.id)
    expect(deck).not.toContain('alchemie')
    expect(deck[0]).toBe('certovka')
    expect(deck).toHaveLength(IDEAS.length - 1)
  })

  it('zählt nur die eigenen Stimmen und echte Matches', () => {
    let book = castVote(INITIAL_VOTES, 'certovka', 'Alex', 'ja')
    book = castVote(book, 'strahov', 'Alex', 'ja')
    book = castVote(book, 'geister', 'Alex', 'offen')
    book = castVote(book, 'trdelnik', 'Alex', 'nein')
    expect(tally(book, 'Alex')).toEqual({ ja: 2, nein: 1, offen: 1, matches: 1 })
  })

  it('Rückgängig legt die Idee zurück in den Stapel', () => {
    const voted = castVote(INITIAL_VOTES, 'certovka', 'Alex', 'ja')
    const undone = clearVote(voted, 'certovka', 'Alex')
    expect(deckFor(IDEAS, undone, 'Alex')[0]?.id).toBe('certovka')
    expect(undone.certovka).toEqual({ Mia: 'ja' })
  })

  it('ignoriert unbekannte Ideen ohne Absturz', () => {
    expect(() => castVote(INITIAL_VOTES, 'gibtsnicht', 'Alex', 'ja')).not.toThrow()
    expect(ideaStatus(INITIAL_VOTES, 'gibtsnicht')).toBe('wartet')
  })
})

describe('Tagesfilter', () => {
  const day = DAYS[1]!
  it('liefert nur die Stopps des Tages', () => {
    expect(stopsForDay(DAYS, 'd2').map((stop) => stop.id)).toEqual(day.stops.map((stop) => stop.id))
    expect(stopsForDay(DAYS, 'nix')).toEqual([])
  })

  it('Fortschritt zählt nur Stopps dieses Tages', () => {
    const visited = new Set(['ring', 'savoy', 'letna'])
    expect(dayProgress(day, visited)).toEqual({ done: 1, total: 4, ratio: 0.25 })
  })

  it('Fortschritt ohne Stopps ist 0 statt NaN', () => {
    expect(dayProgress({ ...day, stops: [] }, new Set()).ratio).toBe(0)
  })

  it('der Fokus springt auf den ersten unbesuchten Stopp', () => {
    expect(focusStop(day, new Set(['ring']))?.id).toBe('tyn')
    expect(focusStop(day, new Set(day.stops.map((stop) => stop.id)))?.id).toBe(day.stops.at(-1)?.id)
  })

  it('Tagesindex bleibt innerhalb der Reise', () => {
    expect(clampDayIndex(-3)).toBe(0)
    expect(clampDayIndex(99)).toBe(DAYS.length - 1)
    expect(clampDayIndex(2.6)).toBe(3)
  })
})

describe('Besucht', () => {
  it('zweimal umschalten ergibt den Ausgangszustand, ohne das Set zu verändern', () => {
    const start = new Set(['ring'])
    const once = toggleVisited(start, 'tyn')
    const twice = toggleVisited(once, 'tyn')
    expect(start).toEqual(new Set(['ring']))
    expect(once.has('tyn')).toBe(true)
    expect(twice).toEqual(start)
  })

  it('kaputter Speicher ergibt den Standard', () => {
    expect(parseStored('{kaputt')).toBeNull()
    expect(parseStored(JSON.stringify({ visited: 'nein' }))).toBeNull()
    expect(parseStored(null)).toBeNull()
    const ok = parseStored(JSON.stringify({ visited: ['ring'], votes: { certovka: { Alex: 'ja' } }, night: true, checkedIn: [] }))
    expect(ok?.visited).toEqual(['ring'])
    expect(ok?.night).toBe(true)
  })
})

describe('Wurfphysik', () => {
  const size = { width: 340, height: 460 }
  it('kleiner, langsamer Zug federt zurück', () => {
    expect(decideSwipe({ x: 40, y: 10 }, { x: 50, y: 0 }, size)).toBeNull()
  })
  it('mehr als die halbe Breite wirft: rechts ja, links nein, oben offen', () => {
    expect(decideSwipe({ x: 171, y: 0 }, { x: 0, y: 0 }, size)).toBe('ja')
    expect(decideSwipe({ x: -171, y: 20 }, { x: 0, y: 0 }, size)).toBe('nein')
    expect(decideSwipe({ x: 10, y: -231 }, { x: 0, y: 0 }, size)).toBe('offen')
  })
  it('knapp unter der Hälfte und unter 500 px/s federt zurück', () => {
    expect(decideSwipe({ x: 169, y: 0 }, { x: 499, y: 0 }, size)).toBeNull()
    expect(decideSwipe({ x: 120, y: 0 }, { x: 500, y: 0 }, size)).toBeNull()
  })
  it('über 500 px/s wirft auch mit kurzem Weg', () => {
    expect(decideSwipe({ x: 50, y: 0 }, { x: 501, y: 40 }, size)).toBe('ja')
    expect(decideSwipe({ x: -30, y: 0 }, { x: -900, y: 0 }, size)).toBe('nein')
    expect(decideSwipe({ x: 0, y: -40 }, { x: 0, y: -700 }, size)).toBe('offen')
  })
  it('Gegenschwung gegen den Weg bricht den Wurf ab', () => {
    expect(decideSwipe({ x: 200, y: 0 }, { x: -800, y: 0 }, size)).toBeNull()
  })
  it('nach unten ist keine Stimme', () => {
    expect(decideSwipe({ x: 0, y: 260 }, { x: 0, y: 900 }, size)).toBeNull()
  })
  it('bei Diagonale gewinnt die dominante Achse', () => {
    expect(decideSwipe({ x: 190, y: -120 }, { x: 0, y: 0 }, size)).toBe('ja')
  })
  it('Gummiband folgt (1 - 1 / (x * 0.55 / d + 1)) * d', () => {
    const d = 400
    for (const x of [10, 120, 800]) expect(rubberband(x, 0, d)).toBeCloseTo((1 - 1 / ((x * 0.55) / d + 1)) * d)
    expect(rubberband(30, 100, 400)).toBe(30)
    const far = rubberband(100000, 100, 400)
    expect(far).toBeLessThan(500)
    expect(rubberband(-1000, 100, 400)).toBeCloseTo(-rubberband(1000, 100, 400))
  })
})

describe('Abriss', () => {
  it('Fortschritt ist Zugweg durch Abschnittshöhe, begrenzt auf 0 bis 1', () => {
    expect(tearProgress(46, 92)).toBe(0.5)
    expect(tearProgress(-30, 92)).toBe(0)
    expect(tearProgress(400, 92)).toBe(1)
    expect(tearProgress(20, 0)).toBe(0)
    expect(tearProgress(Number.NaN, 92)).toBe(0)
  })
  it('reißt Loch für Loch und nie mehr Löcher als vorhanden', () => {
    expect(tornHoles(0, 7)).toBe(0)
    expect(tornHoles(0.5, 7)).toBe(3)
    expect(tornHoles(1, 7)).toBe(7)
    expect(tornHoles(3, 7)).toBe(7)
    expect(tornHoles(0.5, 0)).toBe(0)
  })
  it('ungerissen bleibt die Kante gerade, gerissen wird sie gezackt', () => {
    expect(tearClip('start', 0, 7, 92)).toBe('none')
    const half = tearClip('start', 3, 7, 92)
    const full = tearClip('end', 7, 7, 92)
    for (const clip of [half, full]) {
      expect(clip.startsWith('polygon(')).toBe(true)
      expect(clip).not.toContain('NaN')
    }
    expect(full.split(',').length).toBeGreaterThan(half.split(',').length)
  })
})

describe('Text', () => {
  it('findet Gedankenstriche, nicht aber Bindestriche', () => {
    expect(findDashes('Letná-Park')).toEqual([])
    expect(findDashes('Prag – Tag 1')).toEqual(['–'])
    expect(findDashes('a—b')).toEqual(['—'])
  })
})
