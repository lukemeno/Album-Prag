import { animate, motion, useMotionValue, useMotionValueEvent, useReducedMotion, useTransform, type PanInfo } from 'motion/react'
import { useLayoutEffect, useRef, useState, type RefObject } from 'react'
import { tearClip, tearProgress, tornHoles } from '../logic/tear'
import { haptic, spring } from '../motion'

/**
 * Abriss an einer senkrechten Lochreihe. Der Abschnitt wird nach unten gezogen: Fortschritt = Zugweg durch
 * Abschnittshöhe, die Kante reißt Loch für Loch (je ein kurzer Haptik-Tick). Bei vollem Weg reißt er ab, streckt
 * sich kurz auf scaleY 1.02 und fällt. Loslassen davor schnappt mit Feder 300/24 zurück; ein schneller Zug über
 * 500 px/s nach einem Drittel reißt durch. Mit reduzierter Bewegung bleibt nur ein Ausblenden von 150 ms.
 */
export function useTear({ holes, onTear, fallbackLength }: { holes: number; onTear: () => void; fallbackLength: number }) {
  const reduce = useReducedMotion()
  const ref = useRef<HTMLButtonElement>(null)
  const length = useHeight(ref, fallbackLength)
  const pull = useMotionValue(0)
  const progress = useTransform(pull, (value) => tearProgress(value, length))
  const scaleY = useMotionValue(1)
  const [torn, setTorn] = useState(0)
  const [done, setDone] = useState(false)
  const tornRef = useRef(0)
  const doneRef = useRef(false)

  useMotionValueEvent(progress, 'change', (value) => {
    const next = tornHoles(value, holes)
    if (next === tornRef.current) return
    if (next > tornRef.current) haptic(3)
    tornRef.current = next
    setTorn(next)
  })

  const finish = () => {
    if (doneRef.current) return
    doneRef.current = true
    tornRef.current = holes
    setTorn(holes)
    haptic([8, 30, 14])
    if (reduce) {
      setDone(true)
      window.setTimeout(onTear, 150)
      return
    }
    // Am Abrisspunkt gibt das Papier kurz nach, dann ist es los.
    void animate(scaleY, [1, 1.02, 1], { duration: 0.22, times: [0, 0.4, 1] })
    window.setTimeout(() => { setDone(true); onTear() }, 140)
  }

  const onPan = (_: PointerEvent, info: PanInfo) => {
    if (doneRef.current) return
    const distance = Math.max(0, info.offset.y)
    pull.set(Math.min(distance, length))
    if (distance >= length) finish()
  }
  const onPanEnd = (_: PointerEvent, info: PanInfo) => {
    if (doneRef.current) return
    const through = info.velocity.y > 500 && pull.get() > length / 3
    if (through) {
      void animate(pull, length, { ...spring.tear, velocity: info.velocity.y, onUpdate: (value) => { if (value >= length - 0.5) finish() }, onComplete: finish })
    } else {
      void animate(pull, 0, { ...spring.tear, velocity: info.velocity.y })
    }
  }
  /** Tippen oder Tastatur: derselbe Abriss, nur vorgeführt. */
  const tearNow = () => {
    if (doneRef.current || pull.get() > 4) return
    if (reduce) { pull.set(length); finish(); return }
    void animate(pull, length, { duration: 0.5, ease: [0.45, 0, 0.2, 1], onComplete: finish })
  }
  const reset = () => {
    doneRef.current = false
    tornRef.current = 0
    setTorn(0)
    setDone(false)
    pull.set(0)
  }

  // Solange er noch hängt, dreht der Abschnitt um die untere Ecke an der Perforation und gibt leicht nach unten nach.
  const rotate = useTransform(progress, [0, 1], [0, reduce ? 0 : 9])
  const y = useTransform(pull, (value) => (reduce ? 0 : value * 0.22))
  return { ref, pull, progress, torn, done, scaleY, rotate, y, length, holes, reduce, bind: { onPan, onPanEnd }, tearNow, reset }
}

export type Tear = ReturnType<typeof useTear>

/** Die Löcher zwischen Körper und Abschnitt. Gerissene Löcher öffnen sich zur Kante. */
export function Perforation({ tear, className = '' }: { tear: Tear; className?: string }) {
  return (
    <span className={`perf ${className}`} aria-hidden data-torn={tear.torn}>
      {Array.from({ length: tear.holes }, (_, index) => (
        <motion.i
          key={index}
          className={index < tear.torn ? 'is-torn' : ''}
          style={{ top: `${((index + 0.5) / tear.holes) * 100}%` }}
          animate={index < tear.torn ? { scale: 1.5, opacity: 0 } : { scale: 1, opacity: 1 }}
          transition={{ duration: tear.reduce ? 0 : 0.12 }}
        />
      ))}
    </span>
  )
}

/** Gezackte Kanten für Körper (rechts) und Abschnitt (links), passend zum Riss. */
export function tearClips(tear: Tear, tornOverride?: number) {
  const torn = tornOverride ?? tear.torn
  return { body: tearClip('end', torn, tear.holes, tear.length), stub: tearClip('start', torn, tear.holes, tear.length) }
}

function useHeight(ref: RefObject<HTMLElement | null>, fallback: number) {
  const [height, setHeight] = useState(fallback)
  useLayoutEffect(() => {
    const node = ref.current
    if (!node) return
    const measure = () => { if (node.offsetHeight > 0) setHeight(node.offsetHeight) }
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(node)
    return () => observer.disconnect()
  }, [ref])
  return height
}
