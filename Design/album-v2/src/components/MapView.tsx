import { animate, motion, useMotionValue, useMotionValueEvent, useReducedMotion, useSpring, useTransform } from 'motion/react'
import { useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react'
import { DAYS, type Stop } from '../data/trip'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { Poster } from './Poster'
import { ProgressiveBlur, SharePoster } from './primitives'

// Projektion: echte Koordinaten auf eine Kartenwelt von 1000 x 1300 Einheiten (rund 4,6 m pro Einheit).
const BOUNDS = { north: 50.1055, south: 50.0585, west: 14.3845, east: 14.4545 }
const WORLD = { w: 1000, h: 1300 }
export function project(lat: number, lng: number): [number, number] {
  const x = ((lng - BOUNDS.west) / (BOUNDS.east - BOUNDS.west)) * WORLD.w
  const y = ((BOUNDS.north - lat) / (BOUNDS.north - BOUNDS.south)) * WORLD.h
  return [x, y]
}

const RIVER: Array<[number, number]> = [
  [50.0585, 14.4128], [50.0645, 14.4158], [50.0705, 14.4142], [50.0755, 14.4122], [50.0805, 14.4108], [50.0865, 14.4112],
  [50.0902, 14.4138], [50.0926, 14.4178], [50.0938, 14.4236], [50.0952, 14.4306], [50.0988, 14.4372], [50.1036, 14.4392], [50.1065, 14.4372],
]

/** Glatte Kurve durch Punkte (Catmull-Rom als kubische Bezier). */
function smooth(points: Array<[number, number]>): string {
  if (points.length < 2) return ''
  const [first] = points
  let d = `M ${first![0].toFixed(1)} ${first![1].toFixed(1)}`
  for (let i = 0; i < points.length - 1; i++) {
    const p0 = points[i - 1] ?? points[i]!
    const p1 = points[i]!
    const p2 = points[i + 1]!
    const p3 = points[i + 2] ?? p2
    const c1 = [p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6]
    const c2 = [p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6]
    d += ` C ${c1[0]!.toFixed(1)} ${c1[1]!.toFixed(1)} ${c2[0]!.toFixed(1)} ${c2[1]!.toFixed(1)} ${p2[0].toFixed(1)} ${p2[1].toFixed(1)}`
  }
  return d
}

const riverPath = smooth(RIVER.map(([lat, lng]) => project(lat, lng)))
const DISTRICTS: Array<[string, number, number]> = [
  ['Hradčany', 50.0905, 14.3935], ['Malá Strana', 50.0858, 14.4025], ['Staré Město', 50.0858, 14.4185], ['Josefov', 50.0905, 14.4195],
  ['Letná', 50.0985, 14.422], ['Nové Město', 50.0775, 14.4225], ['Vyšehrad', 50.0635, 14.4225], ['Vinohrady', 50.0765, 14.442], ['Smíchov', 50.0715, 14.4015],
]
const PARKS: Array<[number, number, number, number]> = [
  [50.0835, 14.3955, 0.0042, 0.007], [50.0972, 14.4215, 0.0022, 0.012], [50.0645, 14.4195, 0.0018, 0.003], [50.0935, 14.4045, 0.0016, 0.004],
]

export function MapView() {
  const { state, dispatch } = useStore()
  const reduce = useReducedMotion()
  const day = DAYS[state.dayIndex] ?? DAYS[0]!
  const points = useMemo(() => day.stops.map((stop) => project(stop.lat, stop.lng)), [day])
  const route = useMemo(() => smooth(points), [points])
  const routeRef = useRef<SVGPathElement>(null)
  const [stopLengths, setStopLengths] = useState<number[]>([])
  const [active, setActive] = useState(0)
  const list = useRef<HTMLDivElement>(null)
  const viewport = useRef<HTMLDivElement>(null)

  // Kamera: rahmt alle Orte des Tages zwischen Tagesleiste und Liste und folgt dem Läufer zu 45 %.
  const camX = useSpring(0, { stiffness: 120, damping: 24 })
  const camY = useSpring(0, { stiffness: 120, damping: 24 })
  const zoom = useSpring(0.62, { stiffness: 120, damping: 24 })
  // Pins und Route behalten ihre Bildschirmgröße, nur die Stadt darunter zoomt. So trennt Heranzoomen enge Orte.
  const pinScale = useTransform(zoom, (z) => 0.9 / z)
  const routeWidth = useTransform(zoom, (z) => 6.5 / z)
  const runner = useMotionValue(0)
  const [dot, setDot] = useState<[number, number]>(points[0] ?? [0, 0])
  const frame = useMemo(() => {
    const xs = points.map(([px]) => px)
    const ys = points.map(([, py]) => py)
    const minX = Math.min(...xs), maxX = Math.max(...xs), minY = Math.min(...ys), maxY = Math.max(...ys)
    return { cx: (minX + maxX) / 2, cy: (minY + maxY) / 2, w: maxX - minX, h: maxY - minY }
  }, [points])

  // Länge der Route bis zu jedem Stopp messen, damit das Scrollen der Liste den Läufer exakt führt.
  useLayoutEffect(() => {
    const path = routeRef.current
    if (!path) return
    const total = path.getTotalLength()
    const lengths = points.map(([px, py]) => {
      let best = 0
      let bestDistance = Infinity
      for (let l = 0; l <= total; l += 4) {
        const p = path.getPointAtLength(l)
        const distance = (p.x - px) ** 2 + (p.y - py) ** 2
        if (distance < bestDistance) { bestDistance = distance; best = l }
      }
      return best
    })
    setStopLengths(lengths)
    setActive(0)
    runner.set(0)
    list.current?.scrollTo({ left: 0 })
  }, [points, runner])

  const place = (length: number) => {
    const path = routeRef.current
    const box = viewport.current
    if (!path || !box) return
    const p = path.getPointAtLength(length)
    setDot([p.x, p.y])
    const top = 168
    const bottom = 236
    // Pins sind rund 60 x 83 px groß und stehen auf ihrem Punkt, daher seitlich und oben Luft dafür.
    const availW = box.clientWidth - 64 - 60
    const availH = box.clientHeight - top - bottom - 90
    const fit = Math.min(availW / Math.max(frame.w, 1), availH / Math.max(frame.h, 1))
    const s = Math.min(2, Math.max(0.42, fit))
    // Passt der Tag ganz ins Bild, steht die Kamera still und nur der Läufer wandert. Sonst führt sie zu 45 % nach.
    const follow = fit < 0.42 ? 0.45 : 0
    const tx = frame.cx * (1 - follow) + p.x * follow
    const ty = frame.cy * (1 - follow) + p.y * follow - 42 / s
    zoom.set(s)
    camX.set(box.clientWidth / 2 - tx * s)
    camY.set(top + availH / 2 - ty * s)
  }

  useMotionValueEvent(runner, 'change', (value) => {
    if (stopLengths.length === 0) return
    const i = Math.min(Math.floor(value), stopLengths.length - 1)
    const t = value - i
    const a = stopLengths[i] ?? 0
    const b = stopLengths[i + 1] ?? a
    place(a + (b - a) * t)
  })

  useEffect(() => { if (stopLengths.length) place(stopLengths[0] ?? 0) }, [stopLengths]) // eslint-disable-line react-hooks/exhaustive-deps

  const onListScroll = () => {
    const el = list.current
    if (!el) return
    const card = el.querySelector<HTMLElement>('.map-card')
    if (!card) return
    const stride = card.offsetWidth + 12
    const value = Math.min(Math.max(el.scrollLeft / stride, 0), day.stops.length - 1)
    runner.set(value)
    const index = Math.round(value)
    if (index !== active) { setActive(index); haptic(3) }
  }

  const focus = (index: number) => {
    const el = list.current
    const card = el?.querySelector<HTMLElement>('.map-card')
    if (!el || !card) return
    el.scrollTo({ left: index * (card.offsetWidth + 12), behavior: reduce ? 'auto' : 'smooth' })
    if (reduce) void animate(runner, index, { duration: 0 })
  }

  return (
    <div className="map" data-testid="map">
      <div className="map-viewport" ref={viewport}>
        <motion.div className="map-world" style={{ x: camX, y: camY, scale: zoom, width: WORLD.w, height: WORLD.h }}>
          <svg viewBox={`0 0 ${WORLD.w} ${WORLD.h}`} width={WORLD.w} height={WORLD.h} aria-hidden>
            <defs>
              <pattern id="map-hatch" width="9" height="9" patternUnits="userSpaceOnUse" patternTransform="rotate(35)">
                <line x1="0" y1="0" x2="0" y2="9" className="hatch-line" strokeWidth="2" />
              </pattern>
            </defs>
            <rect width={WORLD.w} height={WORLD.h} className="map-paper" />
            {PARKS.map(([lat, lng, dLat, dLng], i) => {
              const [x1, y1] = project(lat + dLat, lng - dLng)
              const [x2, y2] = project(lat - dLat, lng + dLng)
              return <rect key={i} x={x1} y={y1} width={x2 - x1} height={y2 - y1} rx={(y2 - y1) / 2} className="map-park" fill="url(#map-hatch)" />
            })}
            <path d={riverPath} className="map-river" fill="none" strokeLinecap="round" strokeLinejoin="round" />
            <path d={riverPath} className="map-river-line" fill="none" />
            {DISTRICTS.map(([name, lat, lng]) => {
              const [x, y] = project(lat, lng)
              return <text key={name} x={x} y={y} className="map-district" textAnchor="middle">{name.toUpperCase()}</text>
            })}
            <motion.path
              key={day.id}
              ref={routeRef}
              d={route}
              className="map-route"
              data-testid="map-route"
              fill="none"
              strokeLinecap="round"
              style={{ strokeWidth: routeWidth }}
              initial={{ pathLength: reduce ? 1 : 0 }}
              animate={{ pathLength: 1 }}
              transition={{ duration: reduce ? 0 : 1.6, ease: [0.65, 0, 0.35, 1] }}
            />
            <circle cx={dot[0]} cy={dot[1]} r={13} className="map-runner-halo" />
            <circle cx={dot[0]} cy={dot[1]} r={7} className="map-runner" />
          </svg>
          {day.stops.map((stop, index) => {
            const [x, y] = points[index] ?? [0, 0]
            return (
              <motion.button
                type="button"
                key={`${day.id}-${stop.id}`}
                className={`map-pin ${index === active ? 'is-active' : ''} ${state.visited.has(stop.id) ? 'is-visited' : ''}`}
                style={{ left: x, top: y, scale: pinScale, zIndex: index === active ? 3 : 1 }}
                onClick={() => focus(index)}
                aria-label={`${stop.title} auf der Karte`}
              >
                <motion.span
                  className="pin-body"
                  initial={{ scale: 0, opacity: 0 }}
                  animate={{ scale: index === active ? 1.18 : 1, opacity: 1 }}
                  transition={{ ...spring.stamp, delay: reduce ? 0 : 0.25 + (index / Math.max(day.stops.length - 1, 1)) * 1.3 }}
                >
                  <span className="pin-art"><Poster art={stop.art} printed={state.visited.has(stop.id)} /></span>
                  <span className="pin-index tnum">{index + 1}</span>
                </motion.span>
              </motion.button>
            )
          })}
        </motion.div>
      </div>

      <ProgressiveBlur side="top" height={150} className="map-blur" />
      <div className="map-days" role="tablist" aria-label="Reisetag">
        {DAYS.map((d) => (
          <button
            type="button"
            role="tab"
            key={d.id}
            aria-selected={d.index === state.dayIndex}
            className={`map-day ${d.index === state.dayIndex ? 'is-active' : ''}`}
            onClick={() => dispatch({ type: 'day', index: d.index })}
          >
            {d.index === state.dayIndex && <motion.span layoutId="map-day-pill" className="map-day-pill" transition={spring.ui} />}
            <span className="tnum">{d.weekday} {d.date}</span>
          </button>
        ))}
      </div>
      <div className="map-stats tnum"><strong>{day.title}</strong> {day.km} km · {day.stops.length} Orte</div>

      <div className="map-list" ref={list} onScroll={onListScroll} data-testid="map-list">
        {day.stops.map((stop: Stop, index) => (
          <div key={`${day.id}-${stop.id}`} className={`map-card ${index === active ? 'is-active' : ''}`}>
            <SharePoster id={`map-${stop.id}`} art={stop.art} printed={state.visited.has(stop.id)} title={stop.title} caption={stop.note} radius={6} className="map-card-art" />
            <button type="button" className="map-card-text" onClick={() => focus(index)}>
              <span className="tnum map-card-time">{index + 1} · {stop.time}</span>
              <strong>{stop.title}</strong>
              <span>{stop.category} · {stop.walk} Min</span>
            </button>
          </div>
        ))}
        <span className="map-list-end" aria-hidden />
      </div>
    </div>
  )
}
