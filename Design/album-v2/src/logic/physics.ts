import type { Vote } from '../data/trip'

export interface Vec { x: number; y: number }

/** Wie weit die Karte mit ihrem Schwung noch fliegen würde (Projektion wie bei iOS, Abklingrate 0.998). */
export function project(velocity: number, decelerationRate = 0.998): number {
  return ((velocity / 1000) * decelerationRate) / (1 - decelerationRate)
}

/** Abwurf, sobald der Weg mehr als die Hälfte der Karte ist oder die Loslass-Geschwindigkeit über 500 px/s liegt. */
export const SWIPE = { distance: 0.5, velocity: 500 } as const

/**
 * Entscheidet einen Wurf aus Weg und Loslass-Geschwindigkeit (px/s). Die Achse wählt, wer weiter oder schneller
 * unterwegs ist. Ein schneller Gegenschwung gegen einen deutlichen Weg bricht ab. Nach unten ist keine Stimme.
 */
export function decideSwipe(offset: Vec, velocity: Vec, size: { width: number; height: number }): Vote | null {
  const horizontal = Math.abs(offset.x) + Math.abs(velocity.x) * 0.1 >= Math.abs(offset.y) + Math.abs(velocity.y) * 0.1
  if (horizontal) return throwDirection(offset.x, velocity.x, size.width) === 1 ? 'ja' : throwDirection(offset.x, velocity.x, size.width) === -1 ? 'nein' : null
  return throwDirection(offset.y, velocity.y, size.height) === -1 ? 'offen' : null
}

function throwDirection(offset: number, velocity: number, size: number): -1 | 0 | 1 {
  const fast = Math.abs(velocity) > SWIPE.velocity
  const far = Math.abs(offset) > size * SWIPE.distance
  if (fast && Math.sign(velocity) !== Math.sign(offset) && Math.abs(offset) > size * 0.15) return 0
  if (!fast && !far) return 0
  return (fast ? Math.sign(velocity) : Math.sign(offset)) > 0 ? 1 : -1
}

/** Gummiband jenseits einer Grenze: wächst gegen limit + dimension, nie darüber (Formel aus UIScrollView). */
export function rubberband(value: number, limit: number, dimension: number, constant = 0.55): number {
  const sign = Math.sign(value)
  const abs = Math.abs(value)
  if (abs <= limit) return value
  const over = abs - limit
  const eased = (1 - 1 / ((over * constant) / dimension + 1)) * dimension
  return sign * (limit + eased)
}
