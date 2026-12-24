import { AnimatePresence, motion, useAnimate, useReducedMotion, useScroll, useTransform } from 'motion/react'
import { useEffect, useMemo, useRef, useState } from 'react'
import { DAYS, HOTEL, type Stop, type TripDay } from '../data/trip'
import { dayProgress, focusStop } from '../logic/days'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { BoardingPass } from './BoardingPass'
import { IconCheck, IconRoute, IconTable } from './Icons'
import { NightSwitch } from './NightSwitch'
import { Poster } from './Poster'
import { ArcRing, ProgressiveBlur, SharePoster, SplitText } from './primitives'

export function DayView() {
  const { state, dispatch } = useStore()
  const day = DAYS[state.dayIndex] ?? DAYS[0]!
  const scroller = useRef<HTMLDivElement>(null)
  const { scrollY } = useScroll({ container: scroller })
  const heroScale = useTransform(scrollY, [-120, 0, 420], [1.12, 1, 1.1])
  const heroY = useTransform(scrollY, [0, 420], [0, 120])
  const heroDim = useTransform(scrollY, [0, 380], [0, 0.45])
  const headerOpacity = useTransform(scrollY, [330, 420], [0, 1])
  const progress = dayProgress(day, state.visited)
  const [direction, setDirection] = useState(1)
  const previous = useRef(state.dayIndex)

  useEffect(() => {
    setDirection(state.dayIndex >= previous.current ? 1 : -1)
    previous.current = state.dayIndex
  }, [state.dayIndex])

  return (
    <motion.div className="day-view scroller" ref={scroller} layoutScroll data-testid="day-view" data-day={day.id}>
      <div className="hero">
        <motion.div className="hero-art" style={{ scale: heroScale, y: heroY }}>
          <motion.div layoutId={`cover-${day.id}`} className="hero-cover" transition={spring.sheet}>
            <Poster art={day.cover} numeral={String(day.date)} />
          </motion.div>
        </motion.div>
        <motion.div className="hero-dim" style={{ opacity: heroDim }} aria-hidden />
        <div className="hero-top">
          <button type="button" className="glass-chip" onClick={() => dispatch({ type: 'phase', phase: 'table' })} data-testid="to-table">
            <IconTable width={18} height={18} /> Lichttisch
          </button>
          <div className="hero-top-right">
            <NightSwitch />
            <div className="avatars" aria-label="Alex und Mia">
              <span className="avatar a">A</span>
              <span className="avatar m">M</span>
            </div>
          </div>
        </div>
      </div>

      <motion.div className="sticky-head" style={{ opacity: headerOpacity }} aria-hidden>
        <ProgressiveBlur side="top" height={118} />
        <div className="sticky-head-row">
          <span className="tnum">{day.weekday} {day.date}.</span>
          <span className="sticky-title">{day.title}</span>
          <ArcRing ratio={progress.ratio} size={26} stroke={3} />
        </div>
      </motion.div>

      <section className="day-intro">
        <div className="day-kicker tnum">Tag {day.index + 1} von {DAYS.length} · {day.weekdayLong}, {day.dateLabel}</div>
        <div className="day-title-row">
          <SplitText key={day.id} as="h1" className="day-title" text={day.title} />
          <div className="day-ring" data-testid="day-ring" data-ratio={progress.ratio.toFixed(2)}>
            <ArcRing ratio={progress.ratio} size={58} stroke={5} />
            <span className="tnum">{progress.done}/{progress.total}</span>
          </div>
        </div>
        <div className="day-meta tnum">
          <span>{day.weather}</span>
          <span>{day.km} km</span>
          <span>{day.stops.length} Orte</span>
        </div>
      </section>

      <FilmStrip />

      <AnimatePresence mode="popLayout" initial={false} custom={direction}>
        <motion.div
          key={day.id}
          className="day-body"
          custom={direction}
          variants={{
            enter: (dir: number) => ({ opacity: 0, x: 40 * dir, filter: 'blur(6px)' }),
            center: { opacity: 1, x: 0, filter: 'blur(0px)' },
            exit: (dir: number) => ({ opacity: 0, x: -40 * dir, filter: 'blur(6px)' }),
          }}
          initial="enter"
          animate="center"
          exit="exit"
          transition={spring.sheet}
        >
          {day.flight && <BoardingPass flight={day.flight} />}
          <DayStops day={day} />
          {day.index === 0 && (
            <div className="hotel-tag">
              <span className="hotel-key" aria-hidden />
              <div>
                <strong>{HOTEL.name}</strong>
                <span className="tnum">Check-in ab {HOTEL.checkIn} · Check-out {HOTEL.checkOut}</span>
              </div>
            </div>
          )}
        </motion.div>
      </AnimatePresence>
      <div className="dock-spacer" />
    </motion.div>
  )
}

function FilmStrip() {
  const { state, dispatch } = useStore()
  const strip = useRef<HTMLDivElement>(null)
  const settle = useRef<number | undefined>(undefined)
  const programmatic = useRef(false)

  // Beim Tageswechsel das aktive Bild mittig einrasten lassen.
  useEffect(() => {
    const frame = strip.current?.querySelector<HTMLElement>(`[data-index="${state.dayIndex}"]`)
    if (!frame || !strip.current) return
    programmatic.current = true
    const left = frame.offsetLeft - strip.current.clientWidth / 2 + frame.clientWidth / 2
    strip.current.scrollTo({ left, behavior: 'smooth' })
    const timer = window.setTimeout(() => { programmatic.current = false }, 450)
    return () => window.clearTimeout(timer)
  }, [state.dayIndex])

  const onScroll = () => {
    if (programmatic.current) return
    window.clearTimeout(settle.current)
    settle.current = window.setTimeout(() => {
      const el = strip.current
      if (!el) return
      const center = el.scrollLeft + el.clientWidth / 2
      let best = state.dayIndex
      let bestDistance = Infinity
      el.querySelectorAll<HTMLElement>('[data-index]').forEach((frame) => {
        const distance = Math.abs(frame.offsetLeft + frame.clientWidth / 2 - center)
        if (distance < bestDistance) { bestDistance = distance; best = Number(frame.dataset.index) }
      })
      if (best !== state.dayIndex) { haptic(5); dispatch({ type: 'day', index: best }) }
    }, 140)
  }

  return (
    <div className="film" data-testid="film-strip">
      <div className="film-perf top" aria-hidden />
      <div className="film-track" ref={strip} onScroll={onScroll}>
        {DAYS.map((day) => {
          const active = day.index === state.dayIndex
          const p = dayProgress(day, state.visited)
          return (
            <button
              type="button"
              key={day.id}
              data-index={day.index}
              data-testid={`film-${day.id}`}
              aria-pressed={active}
              aria-label={`${day.weekdayLong}, ${day.dateLabel}`}
              className={`film-frame ${active ? 'is-active' : ''}`}
              onClick={() => { haptic(5); dispatch({ type: 'day', index: day.index }) }}
            >
              <motion.span className="film-shot" animate={{ scale: active ? 1 : 0.9, opacity: active ? 1 : 0.62 }} transition={spring.ui}>
                <Poster art={day.cover} />
                <span className="film-ring"><ArcRing ratio={p.ratio} size={24} stroke={3} /></span>
              </motion.span>
              <span className="film-label tnum">{day.weekday} {day.date}</span>
              {active && <motion.span layoutId="film-indicator" className="film-indicator" transition={spring.ui} />}
            </button>
          )
        })}
      </div>
      <div className="film-perf bottom" aria-hidden />
    </div>
  )
}

function DayStops({ day }: { day: TripDay }) {
  const { state, dispatch, showToast } = useStore()
  const [focusId, setFocusId] = useState<string | undefined>(() => focusStop(day, state.visited)?.id)
  const focus = day.stops.find((stop) => stop.id === focusId) ?? day.stops[0]
  const nextOpen = useMemo(() => day.stops.find((stop) => !state.visited.has(stop.id) && stop.id !== focus?.id), [day.stops, state.visited, focus?.id])
  const spotlight = useRef<HTMLDivElement>(null)
  const progress = dayProgress(day, state.visited)

  if (!focus) return null

  const toggle = (stop: Stop) => {
    const now = !state.visited.has(stop.id)
    haptic(now ? [8, 40, 14] : 6)
    dispatch({ type: 'toggleVisited', stopId: stop.id })
    if (now) showToast(`${stop.title} ist gedruckt`)
  }

  return (
    <>
      <div className="section-head">
        <h2>{state.visited.has(focus.id) ? 'Gerade gewesen' : 'Als Nächstes'}</h2>
        <span className="tnum">{focus.walk} Min zu Fuß</span>
      </div>
      <div ref={spotlight}>
        <AnimatePresence mode="popLayout" initial={false}>
          <Spotlight key={focus.id} stop={focus} stampDate={`${String(day.date).padStart(2, '0')}.10.26`} visited={state.visited.has(focus.id)} onToggle={() => toggle(focus)} />
        </AnimatePresence>
      </div>
      <AnimatePresence>
        {state.visited.has(focus.id) && nextOpen && (
          <motion.button
            type="button"
            className="next-chip"
            initial={{ opacity: 0, y: -8, scale: 0.96 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -8, scale: 0.96 }}
            transition={spring.ui}
            onClick={() => setFocusId(nextOpen.id)}
          >
            Weiter zu {nextOpen.title} <span className="tnum">{nextOpen.time}</span>
          </motion.button>
        )}
      </AnimatePresence>

      <div className="section-head">
        <h2>Tagesplan</h2>
        <span className="tnum">{progress.done} von {progress.total} gedruckt</span>
      </div>
      <ol className="timeline">
        <motion.span className="timeline-fill" animate={{ scaleY: progress.ratio }} transition={spring.soft} aria-hidden />
        {day.stops.map((stop) => {
          const visited = state.visited.has(stop.id)
          return (
            <motion.li key={stop.id} layout className={`tl-row ${stop.id === focus.id ? 'is-focus' : ''} ${visited ? 'is-visited' : ''}`} transition={spring.ui}>
              <button
                type="button"
                className={`tl-check ${visited ? 'on' : ''}`}
                aria-pressed={visited}
                aria-label={visited ? `${stop.title} als nicht besucht markieren` : `${stop.title} als besucht markieren`}
                data-testid={`check-${stop.id}`}
                onClick={() => toggle(stop)}
              >
                <motion.span animate={{ scale: visited ? 1 : 0, rotate: visited ? 0 : -45 }} transition={spring.stamp}>
                  <IconCheck width={14} height={14} strokeWidth={2.6} />
                </motion.span>
              </button>
              <button type="button" className="tl-main" onClick={() => { setFocusId(stop.id); spotlight.current?.scrollIntoView({ behavior: 'smooth', block: 'center' }) }}>
                <span className="tl-time tnum">{stop.time}</span>
                <span className="tl-text">
                  <span className="tl-title">{stop.title}</span>
                  <span className="tl-sub">{stop.category} · {stop.walk} Min</span>
                </span>
              </button>
              <SharePoster id={`tl-${stop.id}`} art={stop.art} printed={visited} title={stop.title} caption={`${day.weekday} ${day.date}. · ${stop.time}`} radius={4} className="tl-poster" />
            </motion.li>
          )
        })}
      </ol>
    </>
  )
}

/** Der Ort im Rampenlicht. Besucht druckt die zweite Farbe, der Stempel landet, die Karte federt zurück. */
function Spotlight({ stop, visited, stampDate, onToggle }: { stop: Stop; visited: boolean; stampDate: string; onToggle: () => void }) {
  const [scope, animate] = useAnimate()
  const reduce = useReducedMotion()
  const first = useRef(true)

  useEffect(() => {
    if (first.current) { first.current = false; return }
    if (reduce || !scope.current) return
    // Die Karte "schlägt zurück": kurz eingedrückt, dann federnd hoch.
    void animate(scope.current, visited ? { y: [0, 6, -8, 0], rotate: [0, 0.6, -1.2, 0], scale: [1, 0.985, 1.01, 1] } : { x: [0, -6, 5, -2, 0] }, { duration: 0.6, ease: 'easeOut' })
  }, [visited, animate, scope, reduce])

  return (
    <motion.article
      ref={scope}
      className={`spotlight ${visited ? 'is-visited' : ''}`}
      data-testid="spotlight"
      data-visited={visited}
      initial={{ opacity: 0, y: 16, scale: 0.98 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{ opacity: 0, y: -12, scale: 0.98 }}
      transition={spring.sheet}
    >
      <div className="spot-poster">
        <SharePoster id={`spot-${stop.id}`} art={stop.art} printed={visited} title={stop.title} caption={stop.note} />
        <AnimatePresence>{visited && <Stamp key="stamp" date={stampDate} />}</AnimatePresence>
        {!visited && <span className="proof-label">Vorabzug</span>}
      </div>
      <div className="spot-text">
        <span className="spot-time tnum">{stop.time}</span>
        <h3>{stop.title}</h3>
        <p>{stop.note}</p>
        <span className="spot-meta tnum">{stop.category}{stop.openUntil ? ` · offen bis ${stop.openUntil}` : ''}</span>
      </div>
      <div className="spot-actions">
        <button type="button" className="btn btn-glass" onClick={() => haptic(5)}>
          <IconRoute width={18} height={18} /> Route
        </button>
        <motion.button
          type="button"
          className={`btn ${visited ? 'btn-done' : 'btn-cobalt'}`}
          data-testid="visit-toggle"
          aria-pressed={visited}
          transition={spring.snappy}
          onClick={onToggle}
        >
          <motion.span key={String(visited)} initial={{ y: 12, opacity: 0 }} animate={{ y: 0, opacity: 1 }} transition={spring.snappy} className="btn-label">
            {visited ? <><IconCheck width={18} height={18} strokeWidth={2.4} /> Besucht</> : 'Als besucht drucken'}
          </motion.span>
        </motion.button>
      </div>
    </motion.article>
  )
}

function Stamp({ date }: { date: string }) {
  const reduce = useReducedMotion()
  const dust = Array.from({ length: 10 }, (_, i) => i)
  return (
    <motion.div
      className="stamp"
      data-testid="visited-stamp"
      initial={reduce ? { opacity: 0 } : { scale: 2.4, rotate: -34, opacity: 0 }}
      animate={{ scale: 1, rotate: -12, opacity: 1 }}
      exit={{ opacity: 0, scale: 0.8, transition: { duration: 0.2 } }}
      transition={{ ...spring.stamp, delay: reduce ? 0 : 0.75 }}
    >
      <svg viewBox="0 0 100 100" aria-hidden>
        <circle cx="50" cy="50" r="46" fill="none" stroke="currentColor" strokeWidth="3" />
        <circle cx="50" cy="50" r="38" fill="none" stroke="currentColor" strokeWidth="1.4" />
        <text x="50" y="47" textAnchor="middle" fontSize="15" fontFamily="Fraunces, Georgia, serif" fontWeight="600" fill="currentColor" letterSpacing="1">BESUCHT</text>
        <text x="50" y="63" textAnchor="middle" fontSize="10" fontFamily="Inter, sans-serif" fontWeight="650" fill="currentColor" letterSpacing="1.5">{date}</text>
      </svg>
      {!reduce && dust.map((i) => {
        const angle = (i / dust.length) * Math.PI * 2
        return (
          <motion.span
            key={i}
            className="stamp-dust"
            initial={{ x: 0, y: 0, opacity: 0, scale: 1 }}
            animate={{ x: Math.cos(angle) * (46 + (i % 3) * 12), y: Math.sin(angle) * (46 + (i % 3) * 12), opacity: [0, 1, 0], scale: [1, 1, 0.4] }}
            transition={{ duration: 0.7, delay: 0.82, ease: 'easeOut' }}
          />
        )
      })}
    </motion.div>
  )
}
