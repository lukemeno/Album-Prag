// Abriss entlang einer Lochreihe. Der Fortschritt ist Zugweg durch Abschnittshöhe; gerissen wird Loch für Loch.

/** Zugweg durch Abschnittshöhe, auf 0 bis 1 begrenzt. Kaputte Eingaben ergeben 0. */
export function tearProgress(distance: number, length: number): number {
  if (!(length > 0) || !Number.isFinite(distance)) return 0
  return Math.min(1, Math.max(0, distance / length))
}

/** Wie viele Löcher schon durch sind. Erst bei vollem Fortschritt reißt das letzte. */
export function tornHoles(progress: number, holes: number): number {
  if (!(holes > 0) || !(progress > 0)) return 0
  return Math.min(holes, Math.floor(Math.min(progress, 1) * holes))
}

const TOOTH = 3.5

/**
 * clip-path für die Rissseite: 'start' ist die linke Kante des Abschnitts, 'end' die rechte Kante des Körpers.
 * Bis zum letzten gerissenen Loch wird die Kante gezackt, darunter bleibt sie gerade.
 */
export function tearClip(side: 'start' | 'end', torn: number, holes: number, height: number): string {
  if (!(torn > 0) || !(holes > 0) || !(height > 0)) return 'none'
  const pitch = height / holes
  const reach = Math.min(torn, holes) * pitch
  const teeth: Array<[number, number]> = []
  for (let step = 0; step <= Math.min(torn, holes) * 2; step += 1) teeth.push([step % 2 === 0 ? TOOTH : 0, (step * pitch) / 2])
  const px = (n: number) => `${Math.round(n * 10) / 10}px`
  if (side === 'start') {
    const edge = teeth.map(([x, y]) => `${px(x)} ${px(y)}`)
    return `polygon(${[...edge, `0 ${px(reach)}`, '0 100%', '100% 100%', '100% 0'].join(', ')})`
  }
  const edge = teeth.map(([x, y]) => `calc(100% - ${px(x)}) ${px(y)}`)
  return `polygon(${['0 0', ...edge, `100% ${px(reach)}`, '100% 100%', '0 100%'].join(', ')})`
}
