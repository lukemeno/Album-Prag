import { motion, useMotionValue, useReducedMotion, useSpring, useTransform } from 'motion/react'
import { useState, type PointerEvent as ReactPointerEvent } from 'react'
import { DAYS, memoriesForDay, type TripDay } from '../data/trip'
import { dayProgress } from '../logic/days'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { IconFilm } from './Icons'
import { ProgressiveBlur, SharePoster } from './primitives'

export function Memories() {
  const { state, dispatch } = useStore()
  const [open, setOpen] = useState<string | null>(null)
  const total = DAYS.reduce((sum, day) => sum + memoriesForDay(day).length, 0)
  const printed = DAYS.reduce((sum, day) => sum + dayProgress(day, state.visited).done, 0)

  return (
    <div className="memories scroller" data-testid="memories">
      <ProgressiveBlur side="top" height={110} className="fixed-top" />
      <header className="page-head">
        <span className="page-kicker tnum">{total} Abzüge · {printed} gedruckt</span>
        <h1 className="page-title">Erinnerungen</h1>
        <button type="button" className="btn btn-cobalt flip-cta" data-testid="open-flipbook" onClick={() => { haptic(6); dispatch({ type: 'flipbook', value: { dayIndex: null } }) }}>
          <IconFilm width={18} height={18} /> Daumenkino der ganzen Reise
        </button>
      </header>
      <div className="envelopes">
        {DAYS.map((day) => (
          <Envelope key={day.id} day={day} open={open === day.id} onToggle={() => { haptic(6); setOpen((current) => (current === day.id ? null : day.id)) }} />
        ))}
      </div>
      <div className="dock-spacer" />
    </div>
  )
}

/** Frosted-Glass-Umschlag: neigt sich zum Zeiger, fächert beim Tippen seine Abzüge wie Spielkarten auf. */
function Envelope({ day, open, onToggle }: { day: TripDay; open: boolean; onToggle: () => void }) {
  const { state, dispatch } = useStore()
  const reduce = useReducedMotion()
  const items = memoriesForDay(day)
  const px = useMotionValue(0)
  const py = useMotionValue(0)
  const rotateY = useSpring(useTransform(px, [-0.5, 0.5], [-9, 9]), { stiffness: 220, damping: 20 })
  const rotateX = useSpring(useTransform(py, [-0.5, 0.5], [7, -7]), { stiffness: 220, damping: 20 })
  const shine = useTransform(px, [-0.5, 0.5], ['20%', '80%'])

  const onMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    if (reduce) return
    const rect = event.currentTarget.getBoundingClientRect()
    px.set((event.clientX - rect.left) / rect.width - 0.5)
    py.set((event.clientY - rect.top) / rect.height - 0.5)
  }
  const reset = () => { px.set(0); py.set(0) }
  const count = items.length
  const spread = Math.min(16, 64 / Math.max(count - 1, 1))

  return (
    <motion.div className={`envelope ${open ? 'is-open' : ''}`} data-testid={`envelope-${day.id}`} initial={false} animate={{ height: open ? 372 : 150 }} transition={spring.sheet}>
      <div className="fan" aria-hidden={!open}>
        {items.map((item, i) => {
          const centered = i - (count - 1) / 2
          return (
            <motion.div
              key={item.id}
              className="fan-card"
              initial={false}
              animate={open
                ? { rotate: centered * spread, x: centered * 44, y: 58 + Math.abs(centered) * 6, scale: 1.12 }
                : { rotate: (i % 2 ? 1 : -1) * (2 + i), x: centered * 12, y: -54, scale: 0.7 }}
              transition={{ ...spring.print, delay: open ? i * 0.045 : (count - i) * 0.02 }}
              style={{ zIndex: i }}
            >
              <SharePoster
                id={`mem-${item.id}`}
                art={item.art}
                numeral={item.numeral}
                printed={item.numeral ? true : state.visited.has(item.id)}
                title={item.title}
                caption={item.caption}
                develop={open}
                developDelay={0.18 + i * 0.07}
                developInDetail
              />
            </motion.div>
          )
        })}
      </div>
      <motion.div
        className="glass-folder"
        style={{ rotateX, rotateY, transformPerspective: 700 }}
        onPointerMove={onMove}
        onPointerLeave={reset}
        onClick={onToggle}
        role="button"
        tabIndex={0}
        aria-expanded={open}
        aria-label={`${day.weekdayLong}, ${day.dateLabel} ${open ? 'schließen' : 'öffnen'}`}
        onKeyDown={(event) => { if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); onToggle() } }}
      >
        <span className="folder-tab tnum">{day.weekday} {day.date}.</span>
        <motion.span className="folder-shine" style={{ left: shine }} aria-hidden />
        <span className="folder-body">
          <span className="folder-title">{day.title}</span>
          <span className="folder-meta tnum">{items.length} Abzüge · {dayProgress(day, state.visited).done} gedruckt</span>
        </span>
        <button
          type="button"
          className="folder-flip"
          onClick={(event) => { event.stopPropagation(); haptic(6); dispatch({ type: 'flipbook', value: { dayIndex: day.index } }) }}
          aria-label={`Daumenkino ${day.weekdayLong}`}
        >
          <IconFilm width={18} height={18} />
        </button>
      </motion.div>
    </motion.div>
  )
}
