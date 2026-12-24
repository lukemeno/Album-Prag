import type { Transition } from 'motion/react'

// Federn bewusst gewählt: knackig für Tasten, weich für Blätter, mit Nachschwingen für Stempel und Abzüge.
export const spring = {
  snappy: { type: 'spring', stiffness: 620, damping: 34, mass: 0.7 },
  ui: { type: 'spring', stiffness: 420, damping: 34 },
  sheet: { type: 'spring', stiffness: 260, damping: 32 },
  soft: { type: 'spring', stiffness: 160, damping: 22 },
  stamp: { type: 'spring', stiffness: 900, damping: 20, mass: 0.9 },
  print: { type: 'spring', stiffness: 190, damping: 19, mass: 1.1 },
  island: { type: 'spring', stiffness: 380, damping: 30, mass: 0.9 },
  /** Gemeinsames Element ins Detail: rund 450 ms bis zur Ruhe. */
  morph: { type: 'spring', stiffness: 250, damping: 25 },
  /** Abriss und Zurückschnappen an der Perforation. */
  tear: { type: 'spring', stiffness: 300, damping: 24 },
  /** Karte verlässt den Stapel. */
  exit: { type: 'spring', stiffness: 200, damping: 25 },
  /** Karte federt in den Stapel zurück. */
  back: { type: 'spring', stiffness: 400, damping: 40 },
} satisfies Record<string, Transition>

export const ease = {
  out: [0.22, 1, 0.36, 1] as const,
  inOut: [0.65, 0, 0.35, 1] as const,
  /** Dunkelkammer: schnell aus dem Grau, langsam in die volle Farbe. */
  develop: [0.22, 1, 0.36, 1] as const,
}

/** Kurzes Antippen spürbar machen, wo das Gerät es kann. */
export function haptic(pattern: number | number[] = 8) {
  if (typeof navigator !== 'undefined' && 'vibrate' in navigator) navigator.vibrate?.(pattern)
}
