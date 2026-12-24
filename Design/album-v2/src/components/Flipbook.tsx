import { animate, motion, useMotionValue, useReducedMotion, useTransform, type PanInfo } from 'motion/react'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { DAYS, memoriesForDay, type Memory } from '../data/trip'
import { rubberband } from '../logic/physics'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { IconBrush, IconClose, IconPause, IconPlay } from './Icons'
import { Poster } from './Poster'

const PAGE_W = 300

/**
 * Daumenkino: Seiten drehen sich um ihren linken Rand, mit Schattierung auf der Vorderseite, Schlagschatten auf
 * der nächsten Seite und einem Knick-Licht, das über das Blatt wandert. Ziehen nach links blättert, mit Schwung
 * weiter. Abspielen blättert schnell durch wie ein echtes Daumenkino. Aquarell legt einen Malfilter über die Drucke.
 */
export function Flipbook() {
  const { state, dispatch } = useStore()
  const reduce = useReducedMotion()
  const dayIndex = state.flipbook?.dayIndex ?? null
  const pages = useMemo<Memory[]>(() => (dayIndex === null ? DAYS.flatMap(memoriesForDay) : memoriesForDay(DAYS[dayIndex] ?? DAYS[0]!)), [dayIndex])
  const [index, setIndex] = useState(0)
  const [playing, setPlaying] = useState(false)
  const [watercolor, setWatercolor] = useState(false)
  const angle = useMotionValue(0)
  const rotateY = useTransform(angle, (a) => -a)
  const frontShade = useTransform(angle, [0, 90, 180], [0, 0.42, 0.7])
  const castShadow = useTransform(angle, [0, 60, 150, 180], [0, 0.38, 0.12, 0])
  const fold = useTransform(angle, [0, 180], ['96%', '-6%'])
  const bend = useTransform(angle, [0, 90, 180], [0, -4, 0])
  const busy = useRef(false)

  const close = useCallback(() => dispatch({ type: 'flipbook', value: null }), [dispatch])

  const turn = useCallback(async (fast = false) => {
    if (busy.current) return
    if (index >= pages.length - 1) { void animate(angle, [0, 22, 0], { duration: 0.4 }); return }
    busy.current = true
    haptic(4)
    await animate(angle, 180, fast ? { duration: 0.26, ease: [0.4, 0, 0.6, 1] } : { ...spring.sheet, velocity: 300 })
    setIndex((i) => i + 1)
    angle.set(0)
    busy.current = false
  }, [angle, index, pages.length])

  const back = useCallback(async () => {
    if (busy.current || index === 0) return
    busy.current = true
    setIndex((i) => i - 1)
    angle.set(180)
    await animate(angle, 0, spring.sheet)
    busy.current = false
  }, [angle, index])

  useEffect(() => {
    if (!playing) return
    if (index >= pages.length - 1) { setPlaying(false); return }
    const timer = window.setTimeout(() => { void turn(true) }, reduce ? 600 : 120)
    return () => window.clearTimeout(timer)
  }, [playing, index, pages.length, turn, reduce])

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') close()
      if (event.key === 'ArrowRight') void turn()
      if (event.key === 'ArrowLeft') void back()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [close, turn, back])

  const onPan = (_: PointerEvent, info: PanInfo) => {
    if (busy.current || playing) return
    const raw = (-info.offset.x / PAGE_W) * 180
    const last = index >= pages.length - 1
    angle.set(last ? Math.max(0, rubberband(raw, 0, 120)) : Math.min(Math.max(raw, 0), 180))
  }
  const onPanEnd = (_: PointerEvent, info: PanInfo) => {
    if (busy.current || playing) return
    if (info.offset.x > 60 || info.velocity.x > 600) { angle.set(0); void back(); return }
    if (index < pages.length - 1 && (angle.get() > 80 || info.velocity.x < -500)) void turn()
    else void animate(angle, 0, spring.snappy)
  }

  const current = pages[index]
  const next = pages[index + 1]
  if (!current) return null

  return (
    <motion.div className={`flipbook ${watercolor ? 'is-watercolor' : ''}`} data-testid="flipbook" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}>
      <header className="flip-head">
        <span className="tnum">{dayIndex === null ? 'Die ganze Reise' : `${DAYS[dayIndex]?.weekdayLong}, ${DAYS[dayIndex]?.dateLabel}`}</span>
        <button type="button" className="icon-btn" onClick={close} aria-label="Daumenkino schließen" data-testid="flipbook-close"><IconClose /></button>
      </header>
      <motion.div className="book" onPan={onPan} onPanEnd={onPanEnd} data-testid="book" initial={{ y: 40, scale: 0.94 }} animate={{ y: 0, scale: 1 }} transition={spring.sheet}>
        {next && <Page memory={next} number={index + 2} total={pages.length} />}
        {next && <motion.div className="cast-shadow" style={{ opacity: castShadow }} aria-hidden />}
        <motion.div className="leaf" style={{ rotateY, skewY: bend, transformPerspective: 1500, transformOrigin: '0% 50%' }}>
          <div className="leaf-face front">
            <Page memory={current} number={index + 1} total={pages.length} live />
            <motion.span className="leaf-shade" style={{ opacity: frontShade }} />
            <motion.span className="leaf-fold" style={{ left: fold }} />
          </div>
          <div className="leaf-face back">
            <div className="leaf-back-print"><Poster art={current.art} /></div>
          </div>
        </motion.div>
      </motion.div>
      <div className="flip-controls">
        <button type="button" className={`btn btn-glass ${watercolor ? 'is-on' : ''}`} aria-pressed={watercolor} onClick={() => setWatercolor((v) => !v)}>
          <IconBrush width={18} height={18} /> Aquarell
        </button>
        <span className="flip-count tnum" data-testid="flip-count">{String(index + 1).padStart(2, '0')} / {String(pages.length).padStart(2, '0')}</span>
        <button type="button" className="btn btn-cobalt" onClick={() => { if (index >= pages.length - 1) setIndex(0); setPlaying((p) => !p) }} data-testid="flip-play">
          {playing ? <IconPause width={18} height={18} /> : <IconPlay width={18} height={18} />} {playing ? 'Pause' : 'Abspielen'}
        </button>
      </div>
      <svg width="0" height="0" aria-hidden className="svg-defs">
        <filter id="aquarell" x="-5%" y="-5%" width="110%" height="110%">
          <feTurbulence type="fractalNoise" baseFrequency="0.022" numOctaves="3" seed="7" result="noise" />
          <feDisplacementMap in="SourceGraphic" in2="noise" scale="10" xChannelSelector="R" yChannelSelector="G" result="wobble" />
          <feGaussianBlur in="wobble" stdDeviation="0.7" result="soft" />
          <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="3" result="paper" />
          <feColorMatrix in="paper" type="saturate" values="0" result="paperGrey" />
          <feComposite in="soft" in2="paperGrey" operator="arithmetic" k1="0" k2="1" k3="-0.08" k4="0.04" />
        </filter>
      </svg>
    </motion.div>
  )
}

function Page({ memory, number, total, live = false }: { memory: Memory; number: number; total: number; live?: boolean }) {
  const { state } = useStore()
  const printed = memory.numeral ? true : state.visited.has(memory.id)
  return (
    <div className="page">
      <div className="page-print">
        <Poster art={memory.art} numeral={memory.numeral} printed={printed} live={live} />
      </div>
      <div className="page-caption">
        <span className="hand">{memory.title}</span>
        <span className="tnum">{memory.caption} · {number}/{total}</span>
      </div>
    </div>
  )
}
