import { motion, useMotionValue, useReducedMotion, useSpring, useTransform, useVelocity } from 'motion/react'
import { useEffect, useRef, useState, type RefObject } from 'react'
import { DAYS, type Art, type TripDay } from '../data/trip'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { Poster } from './Poster'
import { SplitText } from './primitives'
import { Perforation, tearClips, useTear } from './Tear'

type Stage = 'dark' | 'pile' | 'spread'

interface PrintSpec {
  id: string
  art: Art
  label: string
  day?: TripDay
  cx: number
  cy: number
  rotate: number
  width: number
}

// Verstreute Lage auf dem Tisch (Mittelpunkt, Drehung). Bewusst unregelmäßig, wie hingeworfen.
const LAYOUT: Array<[number, number, number]> = [
  [106, 282, -7], [288, 270, 6], [122, 442, 4], [274, 432, -5], [102, 598, -3], [292, 590, 8],
]
const PRINT_W = 112
const PRINT_H = (PRINT_W - 12) * (4 / 3) + 12 + 26

const PRINTS: PrintSpec[] = DAYS.map((day, index) => {
  const [cx, cy, rotate] = LAYOUT[index] ?? [196, 420, 0]
  return { id: day.id, art: day.cover, label: `${day.weekday} ${day.date}. · ${day.title}`, day, cx, cy, rotate, width: PRINT_W }
})

export function Opener() {
  const { state, dispatch } = useStore()
  const reduce = useReducedMotion()
  const [stage, setStage] = useState<Stage>(state.phase === 'table' ? 'spread' : 'dark')
  const table = useRef<HTMLDivElement>(null)
  const [order, setOrder] = useState(() => PRINTS.map((print) => print.id))
  // Entwickelt wird nur beim echten Einstieg aus der Dunkelkammer, nicht bei jeder Rückkehr zum Lichttisch.
  const [fresh] = useState(state.phase === 'intro')

  useEffect(() => {
    if (state.phase === 'table') return
    if (reduce) {
      setStage('spread')
      dispatch({ type: 'phase', phase: 'table' })
      return
    }
    const timers = [
      window.setTimeout(() => setStage('pile'), 650),
      window.setTimeout(() => setStage('spread'), 2350),
      window.setTimeout(() => dispatch({ type: 'phase', phase: 'table' }), 3000),
    ]
    return () => timers.forEach((timer) => window.clearTimeout(timer))
  }, [dispatch, reduce, state.phase])

  const lift = (id: string) => setOrder((current) => current.filter((item) => item !== id).concat(id))
  const open = (day: TripDay) => {
    haptic(10)
    dispatch({ type: 'day', index: day.index })
    dispatch({ type: 'tab', tab: 'reise' })
  }

  const settled = stage === 'spread'
  return (
    <motion.section
      className={`opener stage-${stage}`}
      data-testid="opener"
      data-stage={stage}
      exit={{ opacity: 0, transition: { duration: 0.35, delay: 0.1 } }}
    >
      <motion.div
        className="table-light"
        initial={{ opacity: 0 }}
        animate={{ opacity: stage === 'dark' ? 0 : [0, 0.55, 0.25, 1] }}
        transition={{ duration: 0.9, times: [0, 0.3, 0.45, 1] }}
        aria-hidden
      />
      <div className="table-grain" aria-hidden />

      <motion.header layout className={`opener-title ${settled ? 'is-top' : ''}`} transition={spring.sheet}>
        <motion.span layout="position" className="opener-kicker" initial={{ opacity: 0 }} animate={{ opacity: 1 }} transition={{ delay: 0.9, duration: 0.6 }}>
          Ein Album für zwei
        </motion.span>
        <motion.div layout className="opener-word">
          <SplitText as="h1" text="Prag" delay={0.15} stagger={0.09} />
        </motion.div>
        <motion.span layout="position" className="opener-dates tnum" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 1.1, duration: 0.6 }}>
          4. bis 9. Oktober 2026 · 6 Tage · 20 Orte
        </motion.span>
      </motion.header>

      <div className="table-surface" ref={table}>
        {PRINTS.map((print, index) => (
          <Print
            key={print.id}
            spec={print}
            index={index}
            stage={stage}
            develop={fresh && stage !== 'dark'}
            z={order.indexOf(print.id)}
            constraints={table}
            onLift={() => lift(print.id)}
            onOpen={() => print.day && open(print.day)}
          />
        ))}
      </div>

      <motion.footer
        className="opener-footer"
        initial={{ opacity: 0, y: 24 }}
        animate={settled ? { opacity: 1, y: 0 } : { opacity: 0, y: 24 }}
        transition={{ ...spring.sheet, delay: settled ? 0.35 : 0 }}
      >
        <p className="opener-hint">Abzüge verschieben, antippen zum Öffnen</p>
        <TearTicket onTear={() => open(DAYS[state.dayIndex] ?? DAYS[0]!)} />
      </motion.footer>

      {!settled && (
        <button type="button" className="opener-skip" data-testid="skip-intro" onClick={() => { setStage('spread'); dispatch({ type: 'phase', phase: 'table' }) }}>
          Überspringen
        </button>
      )}
    </motion.section>
  )
}

function Print({ spec, index, stage, develop, z, constraints, onLift, onOpen }: {
  spec: PrintSpec; index: number; stage: Stage; develop: boolean; z: number; constraints: RefObject<HTMLDivElement | null>; onLift: () => void; onOpen: () => void
}) {
  const reduce = useReducedMotion()
  const height = PRINT_H
  const x = useMotionValue(0)
  const y = useMotionValue(0)
  // Neigung folgt dem Schwung: schnell gezogene Abzüge kippen mit, beim Ablegen federt es zurück.
  const vx = useVelocity(x)
  const tilt = useSpring(useTransform(vx, [-1600, 0, 1600], [-9, 0, 9], { clamp: true }), { stiffness: 260, damping: 24 })
  const dragged = useRef(false)

  const seed = ((index * 37) % 11) - 5
  const target = {
    dark: { x: 196 - spec.width / 2 + seed * 6, y: 980 + index * 40, rotate: seed * 4, scale: 0.92, opacity: 1 },
    pile: { x: 196 - spec.width / 2 + seed * 2, y: 612 - height / 2 - index * 3, rotate: seed * 2.2, scale: 1, opacity: 1 },
    spread: { x: spec.cx - spec.width / 2, y: spec.cy - height / 2, rotate: spec.rotate, scale: 1, opacity: 1 },
  }[stage]

  return (
    <motion.div
      className="print"
      data-testid={`print-${spec.id}`}
      style={{ x, y, width: spec.width, zIndex: 10 + z }}
      initial={reduce ? { ...target, opacity: 0 } : false}
      animate={target}
      transition={stage === 'pile' ? { ...spring.print, delay: index * 0.085 } : { ...spring.print, delay: stage === 'spread' ? index * 0.04 : 0 }}
      drag={stage === 'spread'}
      dragConstraints={constraints}
      dragElastic={0.18}
      dragTransition={{ power: 0.28, timeConstant: 260, bounceStiffness: 320, bounceDamping: 24 }}
      whileDrag={{ scale: 1.06, boxShadow: 'var(--shadow-3)' }}
      onPointerDown={() => { dragged.current = false; onLift() }}
      onDragStart={() => { dragged.current = true; haptic(4) }}
      onTap={() => { if (!dragged.current && stage === 'spread') onOpen() }}
    >
      <motion.div className="print-inner" style={{ rotate: tilt }}>
        <motion.div layoutId={`cover-${spec.id}`} className="print-photo" transition={spring.sheet}>
          {/* Dunkelkammer: erst auf dem Lichttisch entwickeln sich die Abzüge, einer nach dem anderen. */}
          <Poster
            key={stage === 'dark' ? 'bath' : 'table'}
            art={spec.art}
            numeral={String(spec.day?.date ?? '')}
            develop={develop}
            developDelay={0.25 + index * 0.12}
          />
        </motion.div>
        <span className="print-caption">{spec.label}</span>
      </motion.div>
    </motion.div>
  )
}

/**
 * Der Einstieg ist eine gelbe Prager Fahrkarte: Den Abschnitt rechts nach unten ziehen, Loch für Loch reißt er ab.
 * Tippen oder Eingabetaste führt denselben Abriss vor.
 */
function TearTicket({ onTear }: { onTear: () => void }) {
  const tear = useTear({ holes: 7, onTear, fallbackLength: 92 })
  const clips = tearClips(tear)
  return (
    <div className="tear-ticket" data-testid="tear-ticket" data-torn={tear.torn} data-done={tear.done}>
      <div className="tt-body" style={{ clipPath: clips.body }}>
        <span className="ticket-head">Jízdenka · Praha</span>
        <strong className="tt-route">Prag, 4. bis 9.10.</strong>
        <span className="ticket-stamp tnum">04.10.26 09:41 · 2 Personen</span>
      </div>
      <Perforation tear={tear} className="tt-perf" />
      <motion.div
        className="tt-fly"
        animate={tear.done ? (tear.reduce ? { opacity: 0 } : { y: 520, x: 26, rotate: 22, opacity: 0 }) : { y: 0, x: 0, rotate: 0, opacity: 1 }}
        transition={tear.done ? (tear.reduce ? { duration: 0.15 } : { duration: 0.75, ease: [0.55, 0, 0.9, 0.4] }) : { duration: 0 }}
      >
        <motion.button
          ref={tear.ref}
          type="button"
          className="tt-stub"
          data-testid="open-trip"
          aria-label="Abschnitt abreißen und Reise öffnen"
          style={{ y: tear.y, rotate: tear.rotate, scaleY: tear.scaleY, clipPath: clips.stub, transformOrigin: '0% 100%' }}
          onPan={tear.bind.onPan}
          onPanEnd={tear.bind.onPanEnd}
          onClick={tear.tearNow}
        >
          <span className="tt-stub-label">Abreißen</span>
          <svg width="18" height="22" viewBox="0 0 18 22" aria-hidden><path d="M9 2v16M3 12l6 6 6-6" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" /></svg>
          <span className="tt-stub-sub">Reise öffnen</span>
        </motion.button>
      </motion.div>
    </div>
  )
}
