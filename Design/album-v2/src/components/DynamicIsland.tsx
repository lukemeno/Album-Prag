import { AnimatePresence, motion, useReducedMotion } from 'motion/react'
import { useEffect, useRef, useState } from 'react'
import { DAYS } from '../data/trip'
import { dayProgress, focusStop } from '../logic/days'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { IconPlane } from './Icons'
import { ArcRing } from './primitives'

type Mode = 'idle' | 'progress' | 'flight'

const SIZE: Record<Mode, { compact: [number, number]; open: [number, number] }> = {
  idle: { compact: [122, 36], open: [122, 36] },
  progress: { compact: [166, 36], open: [362, 150] },
  flight: { compact: [200, 36], open: [362, 176] },
}

/** Die Insel morpht zwischen kompakter Live-Aktivität und aufgeklappter Bordkarte bzw. Tagesfortschritt. */
export function DynamicIsland() {
  const { state } = useStore()
  const reduce = useReducedMotion()
  const day = DAYS[state.dayIndex] ?? DAYS[0]!
  const flight = day.flight && state.checkedIn.has(day.flight.number) ? day.flight : undefined
  const mode: Mode = state.phase !== 'app' ? 'idle' : flight ? 'flight' : 'progress'
  const [open, setOpen] = useState(false)
  const progress = dayProgress(day, state.visited)
  const next = focusStop(day, state.visited)
  const checkCount = useRef(state.checkedIn.size)

  // Nach dem Abreißen der Bordkarte klappt die Insel kurz auf.
  useEffect(() => {
    if (state.checkedIn.size > checkCount.current) {
      setOpen(true)
      const timer = window.setTimeout(() => setOpen(false), 2600)
      checkCount.current = state.checkedIn.size
      return () => window.clearTimeout(timer)
    }
    checkCount.current = state.checkedIn.size
  }, [state.checkedIn])

  useEffect(() => { if (mode === 'idle') setOpen(false) }, [mode])

  const expanded = open && mode !== 'idle'
  const [w, h] = expanded ? SIZE[mode].open : SIZE[mode].compact

  return (
    <>
      <AnimatePresence>
        {expanded && <motion.div className="island-scrim" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onClick={() => setOpen(false)} />}
      </AnimatePresence>
      <motion.button
        type="button"
        className={`island mode-${mode} ${expanded ? 'is-open' : ''}`}
        data-testid="island"
        data-mode={mode}
        data-open={expanded}
        aria-expanded={expanded}
        aria-label={mode === 'flight' ? 'Live-Bordkarte' : 'Tagesfortschritt'}
        initial={false}
        animate={{ width: w, height: h, borderRadius: expanded ? 34 : 18 }}
        transition={reduce ? { duration: 0 } : spring.island}
        onClick={() => { if (mode !== 'idle') { haptic(6); setOpen((value) => !value) } }}
      >
        {expanded && mode === 'flight' && <span className="edge-glow island-glow" aria-hidden />}
        <AnimatePresence mode="popLayout" initial={false}>
          {mode === 'progress' && !expanded && (
            <motion.span key="p-compact" className="island-compact" {...fade}>
              <span className="island-left"><ArcRing ratio={progress.ratio} size={20} stroke={3} className="on-dark" />{day.weekday} {day.date}.</span>
              <span className="island-right tnum">{progress.done}/{progress.total}</span>
            </motion.span>
          )}
          {mode === 'flight' && flight && !expanded && (
            <motion.span key="f-compact" className="island-compact" {...fade}>
              <span className="island-left"><span className="live-dot" />{flight.number}</span>
              <span className="island-right tnum">{flight.from} {flight.departure}</span>
            </motion.span>
          )}
          {mode === 'progress' && expanded && (
            <motion.span key="p-open" className="island-open" {...fadeLate}>
              <span className="io-row">
                <span className="io-kicker">{day.weekdayLong} · {day.title}</span>
                <span className="io-kicker tnum">{day.weather}</span>
              </span>
              <span className="io-progress">
                <span className="io-ring"><ArcRing ratio={progress.ratio} size={66} stroke={6} className="on-dark" /><span className="tnum">{Math.round(progress.ratio * 100)}%</span></span>
                <span className="io-next">
                  <em>{progress.done === progress.total ? 'Alles gedruckt' : 'Als Nächstes'}</em>
                  <strong>{next?.title}</strong>
                  <span className="tnum">{next?.time} · {next?.walk} Min zu Fuß</span>
                </span>
              </span>
            </motion.span>
          )}
          {mode === 'flight' && flight && expanded && (
            <motion.span key="f-open" className="island-open" {...fadeLate}>
              <span className="io-row">
                <span className="io-kicker"><span className="live-dot" /> Pünktlich · {flight.number}</span>
                <span className="io-kicker tnum">Gate {flight.gate} · Sitz {flight.seat}</span>
              </span>
              <span className="io-route">
                <span><strong className="tnum">{flight.from}</strong><em className="tnum">{flight.departure}</em></span>
                <span className="io-track" aria-hidden>
                  <motion.span className="io-plane" animate={reduce ? { left: '40%' } : { left: ['6%', '86%'] }} transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut', repeatType: 'mirror' }}>
                    <IconPlane width={16} height={16} />
                  </motion.span>
                </span>
                <span className="right"><strong className="tnum">{flight.to}</strong><em className="tnum">{flight.arrival}</em></span>
              </span>
              <span className="io-row muted tnum">
                <span>Boarding {flight.boarding}</span>
                <span>{flight.fromCity} nach {flight.toCity}</span>
              </span>
            </motion.span>
          )}
        </AnimatePresence>
      </motion.button>
    </>
  )
}

const fade = { initial: { opacity: 0, filter: 'blur(4px)' }, animate: { opacity: 1, filter: 'blur(0px)' }, exit: { opacity: 0, filter: 'blur(4px)' }, transition: { duration: 0.18 } }
const fadeLate = { initial: { opacity: 0, scale: 0.96 }, animate: { opacity: 1, scale: 1, transition: { delay: 0.12, duration: 0.25 } }, exit: { opacity: 0, transition: { duration: 0.1 } } }
