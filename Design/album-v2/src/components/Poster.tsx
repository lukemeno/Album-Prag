import { motion, useReducedMotion } from 'motion/react'
import { useId, type CSSProperties, type ReactNode } from 'react'
import type { Art, Motif, Palette } from '../data/trip'
import { ease, spring } from '../motion'

const UNDEREXPOSED = 'grayscale(1) contrast(1.25) brightness(0.82)'
const DEVELOPED = 'grayscale(0) contrast(1) brightness(1)'

// Plakate im Geist der tschechischen Avantgarde: geometrische Motive, zwei Druckfarben, die sich beim Überdruck
// mischen (multiply), leichter Passerversatz und Körnung. Ebene A ist der erste Druckgang, Ebene B der zweite.

interface Inks { paper: string; a: string; b: string; dark: boolean }

export const PALETTES: Record<Palette, Inks> = {
  sonne: { paper: '#F3E8D4', a: '#F3A23B', b: '#2F4FD0', dark: false },
  ziegel: { paper: '#F1E3D1', a: '#E14A33', b: '#1F1D1A', dark: false },
  nacht: { paper: '#181A27', a: '#F5BF4D', b: '#E14A33', dark: true },
  moldau: { paper: '#E7EBE8', a: '#2F4FD0', b: '#E14A33', dark: false },
  kupfer: { paper: '#EEE6D6', a: '#2D8B6C', b: '#1F1D1A', dark: false },
}

const W = 300
const H = 400

interface Layers { a: ReactNode; b: ReactNode }
type Draw = (seed: number, ink: Inks, ids: { dots: string }, glyph?: string) => Layers

const poly = (...points: number[]) => points.join(' ')

const tower = (x: number, w: number, top: number, roof: number, key: string) => (
  <g key={key}>
    <rect x={x} y={top} width={w} height={H - top} />
    <polygon points={poly(x - 3, top, x + w / 2, top - roof, x + w + 3, top)} />
    <polygon points={poly(x - 7, top + 4, x - 2, top - roof * 0.32, x + 3, top + 4)} />
    <polygon points={poly(x + w - 3, top + 4, x + w + 2, top - roof * 0.32, x + w + 7, top + 4)} />
  </g>
)

const MOTIFS: Record<Motif, Draw> = {
  bridge: (seed, ink, ids) => {
    const sunX = seed === 1 ? 82 : 214
    const arches = [0, 1, 2, 3].map((i) => {
      const x0 = i * 75 + 15
      return <path key={i} d={`M ${x0} 256 H ${x0 + 60} V 300 A 30 30 0 0 0 ${x0} 300 Z`} />
    })
    const piers = [0, 1, 2, 3].map((i) => <rect key={`p${i}`} x={i * 75} y={256} width={15} height={78} />)
    return {
      a: (
        <>
          <circle cx={sunX} cy={118} r={66} />
          <rect x={0} y={318} width={W} height={82} fill={`url(#${ids.dots})`} />
          <rect x={22} y={336} width={180} height={7} />
          <rect x={96} y={356} width={184} height={7} />
          <rect x={40} y={376} width={120} height={7} />
          {[68, 128, 188, 248].map((x) => <g key={x}><rect x={x} y={206} width={7} height={24} /><circle cx={x + 3.5} cy={202} r={5} /></g>)}
        </>
      ),
      b: (
        <>
          <rect x={0} y={230} width={W} height={26} />
          {arches}
          {piers}
          <rect x={seed === 1 ? 246 : 8} y={128} width={44} height={102} />
          <polygon points={seed === 1 ? poly(243, 128, 268, 70, 293, 128) : poly(5, 128, 30, 70, 55, 128)} />
          <rect x={seed === 1 ? 262 : 24} y={182} width={12} height={22} rx={6} fill={ink.paper} />
        </>
      ),
    }
  },
  towers: (seed, ink, ids) => {
    if (seed === 1) {
      return {
        a: (<><circle cx={206} cy={112} r={72} /><rect x={0} y={330} width={W} height={70} fill={`url(#${ids.dots})`} /></>),
        b: (
          <>
            {tower(104, 92, 168, 96, 't')}
            <path d={`M 128 400 V 330 A 22 22 0 0 1 172 330 V 400 Z`} fill={ink.paper} />
            <rect x={120} y={200} width={60} height={9} fill={ink.paper} />
            <rect x={136} y={230} width={10} height={24} rx={5} fill={ink.paper} />
            <rect x={154} y={230} width={10} height={24} rx={5} fill={ink.paper} />
          </>
        ),
      }
    }
    const three = seed === 2
    return {
      a: (
        <>
          <circle cx={three ? 96 : 150} cy={three ? 120 : 150} r={three ? 70 : 102} />
          <rect x={0} y={334} width={W} height={66} fill={`url(#${ids.dots})`} />
        </>
      ),
      b: (
        <>
          <polygon points={poly(46, 400, 46, 286, 150, 222, 254, 286, 254, 400)} />
          {tower(92, 40, 176, 122, 'l')}
          {tower(168, 40, 176, 122, 'r')}
          {three && tower(224, 30, 220, 84, 'x')}
          <circle cx={150} cy={304} r={18} fill={ink.paper} />
          <rect x={146} y={286} width={8} height={36} fill={ink.b} />
        </>
      ),
    }
  },
  dome: (seed, ink) => {
    const side = seed === 1 ? 46 : 226
    return {
      a: (
        <>
          <circle cx={150} cy={196} r={112} />
          {[0, 1, 2, 3, 4].map((i) => <rect key={i} x={18 + i * 13} y={40 + i * 6} width={6} height={140 - i * 12} />)}
        </>
      ),
      b: (
        <>
          <rect x={40} y={272} width={220} height={128} />
          <rect x={95} y={206} width={110} height={68} />
          <path d="M 88 208 A 62 76 0 0 1 212 208 Z" />
          <rect x={141} y={112} width={18} height={30} />
          <path d="M 137 114 A 13 15 0 0 1 163 114 Z" />
          <rect x={148} y={78} width={4} height={30} />
          <rect x={side} y={162} width={30} height={110} />
          <circle cx={side + 15} cy={152} r={16} />
          <rect x={side + 13} y={118} width={4} height={22} />
          {[108, 132, 156, 180].map((x) => <rect key={x} x={x} y={220} width={10} height={30} rx={5} fill={ink.paper} />)}
          <path d="M 120 400 V 340 A 30 30 0 0 1 180 340 V 400 Z" fill={ink.paper} />
        </>
      ),
    }
  },
  castle: (seed, ink, ids) => ({
    a: (
      <>
        <circle cx={150} cy={612} r={346} fill={`url(#${ids.dots})`} />
        <circle cx={seed === 1 ? 236 : 62} cy={92} r={36} />
        <rect x={0} y={292} width={W} height={10} />
      </>
    ),
    b: seed === 1 ? (
      <>
        <polygon points={poly(0, 400, 0, 290, 60, 262, 150, 256, 240, 270, 300, 300, 300, 400)} />
        {tower(118, 26, 176, 104, 'v1')}
        {tower(160, 26, 176, 104, 'v2')}
        <rect x={100} y={214} width={104} height={50} />
      </>
    ) : (
      <>
        <rect x={0} y={238} width={W} height={54} />
        {Array.from({ length: 12 }, (_, i) => <rect key={i} x={10 + i * 24} y={252} width={8} height={14} fill={ink.paper} />)}
        <rect x={100} y={180} width={76} height={60} />
        <rect x={176} y={120} width={30} height={120} />
        <polygon points={poly(173, 120, 191, 64, 209, 120)} />
        <polygon points={poly(100, 182, 112, 94, 124, 182)} />
        <polygon points={poly(128, 182, 140, 82, 152, 182)} />
        <circle cx={191} cy={150} r={8} fill={ink.paper} />
      </>
    ),
  }),
  roofs: (seed, ink) => {
    const row = (base: number, w: number, h: number, offset: number, key: string) => (
      <g key={key}>
        <path d={`M -20 ${base} ${Array.from({ length: Math.ceil(340 / w) }, (_, i) => `L ${offset + i * w - 20 + w / 2} ${base - h} L ${offset + i * w - 20 + w} ${base}`).join(' ')} L 320 ${base} V 400 H -20 Z`} />
      </g>
    )
    return {
      a: (
        <>
          <path d="M 120 258 A 92 92 0 0 1 304 258 Z" />
          {[0, 1, 2, 3, 4, 5].map((i) => <rect key={i} x={0} y={40 + i * 22} width={W} height={3 + i * 0.6} opacity={0.9} />)}
        </>
      ),
      b: (
        <>
          {row(262, 52, 40, 0, 'r1')}
          {seed === 1 && <path d="M 200 236 A 30 34 0 0 1 260 236 V 262 H 200 Z" />}
          <g fill={ink.paper}>{[30, 92, 160, 226].map((x) => <rect key={x} x={x} y={272} width={9} height={11} />)}</g>
          {row(318, 64, 46, 26, 'r2')}
          <g fill={ink.paper}>{[56, 138, 214, 270].map((x) => <rect key={x} x={x} y={330} width={10} height={12} />)}</g>
          {[44, 168, 250].map((x) => <rect key={x} x={x} y={208} width={10} height={30} />)}
        </>
      ),
    }
  },
  sunset: (seed, ink) => ({
    a: (
      <>
        <circle cx={150} cy={232} r={114} />
        {[0, 1, 2, 3, 4].map((i) => <rect key={i} x={0} y={226 + i * 15} width={W} height={3 + i * 2.4} fill={ink.paper} />)}
        {seed === 2 && <polygon points={poly(40, 96, 92, 84, 44, 76)} />}
      </>
    ),
    b: (
      <>
        <rect x={0} y={300} width={W} height={100} />
        <path d="M 0 338 C 80 322 140 358 300 330 V 346 C 150 370 80 340 0 354 Z" fill={ink.paper} />
        {[20, 46, 62, 96].map((x, i) => <polygon key={x} points={poly(x, 300, x + 7, 268 - i * 6, x + 14, 300)} />)}
        {seed === 1 ? (
          [44, 84, 120].map((x, i) => <circle key={x} cx={x} cy={282 - i * 4} r={26 + i * 4} />)
        ) : (
          <>
            <polygon points={poly(206, 300, 254, 300, 246, 284, 214, 284)} />
            <g className="motif-swing" style={{ transformOrigin: '230px 286px' }}>
              <rect x={228} y={170} width={4} height={116} />
              <rect x={221} y={208} width={18} height={12} />
            </g>
          </>
        )}
      </>
    ),
  }),
  lamp: (seed, ink, ids) => ({
    a: (
      <>
        <polygon className="motif-flicker" points={poly(150, 152, 50, 334, 250, 334)} fill={`url(#${ids.dots})`} />
        <ellipse cx={150} cy={338} rx={118} ry={14} />
        <circle cx={150} cy={152} r={11} />
        {seed === 1 && [60, 240].map((x) => <circle key={x} cx={x} cy={76} r={5} />)}
      </>
    ),
    b: (
      <>
        <rect x={148} y={0} width={4} height={86} />
        <path d="M 90 152 A 60 68 0 0 1 210 152 Z" />
        <rect x={124} y={302} width={34} height={34} rx={4} />
        <circle cx={166} cy={318} r={10} fill="none" stroke={ink.b} strokeWidth={5} />
        <rect x={0} y={352} width={W} height={48} />
      </>
    ),
  }),
  cup: (seed) => ({
    a: (
      <>
        <circle cx={150} cy={252} r={122} />
        <g className="motif-steam" fill="none" strokeWidth={8} strokeLinecap="round" stroke="currentColor">
          {[118, 150, 182].map((x) => <path key={x} d={`M ${x} 176 C ${x - 16} 150 ${x + 16} 132 ${x} 106 C ${x - 12} 88 ${x + 8} 76 ${x} 62`} />)}
        </g>
      </>
    ),
    b: (
      <>
        {seed === 1 ? (
          <path d="M 98 186 H 202 L 196 292 Q 150 312 104 292 Z" />
        ) : (
          <path d="M 94 190 H 206 L 196 286 Q 150 314 104 286 Z" />
        )}
        <circle cx={214} cy={230} r={22} fill="none" stroke="currentColor" strokeWidth={12} />
        <ellipse cx={150} cy={304} rx={96} ry={13} />
      </>
    ),
  }),
  clock: (_seed, ink) => ({
    a: (
      <>
        <circle cx={150} cy={186} r={124} />
        <circle cx={150} cy={172} r={70} fill={ink.paper} />
        <rect x={0} y={330} width={W} height={70} />
      </>
    ),
    b: (
      <>
        <circle cx={150} cy={186} r={100} fill="none" stroke="currentColor" strokeWidth={10} />
        <g className="motif-rotate-slow" style={{ transformOrigin: '150px 186px' }}>
          {Array.from({ length: 24 }, (_, i) => (
            <rect key={i} x={148} y={92} width={4} height={i % 6 === 0 ? 20 : 10} transform={`rotate(${i * 15} 150 186)`} />
          ))}
        </g>
        <g className="motif-rotate" style={{ transformOrigin: '150px 186px' }}>
          <rect x={147} y={112} width={6} height={76} />
          <circle cx={150} cy={118} r={12} />
        </g>
        <circle cx={150} cy={186} r={9} />
        <rect x={70} y={312} width={160} height={88} />
        <path d="M 126 400 V 362 A 24 24 0 0 1 174 362 V 400 Z" fill={ink.paper} />
      </>
    ),
  }),
  boat: (seed, ink) => ({
    a: (
      <>
        {seed !== 2 && <circle cx={220} cy={96} r={52} />}
        <g fill="none" stroke="currentColor" strokeWidth={8} strokeLinecap="round">
          {[268, 300, 332, 364].map((y, i) => <path key={y} d={`M -10 ${y} ${Array.from({ length: 7 }, () => `q 25 ${i % 2 ? 12 : -12} 50 0`).join(' ')}`} />)}
        </g>
      </>
    ),
    b: (
      <>
        {seed === 2 && <path d="M -10 150 A 160 130 0 0 1 310 150 V 186 A 160 98 0 0 0 -10 186 Z" />}
        <g className="motif-bob">
          <path d="M 52 238 Q 150 292 248 238 L 232 262 Q 150 304 68 262 Z" />
          <rect x={196} y={118} width={5} height={128} transform="rotate(14 198 240)" />
          <circle cx={112} cy={234} r={12} />
          <rect x={104} y={240} width={16} height={14} rx={4} />
        </g>
        <rect x={0} y={380} width={W} height={20} fill={ink.b} />
      </>
    ),
  }),
  letter: (seed, ink, _ids, glyph = 'P') => ({
    a: seed === 2
      ? <rect x={34} y={70} width={206} height={250} />
      : <circle cx={176} cy={178} r={112} />,
    b: (
      <>
        <text x={seed === 2 ? 170 : 132} y={seed === 2 ? 352 : 340} textAnchor="middle" fontFamily="Fraunces, Georgia, serif" fontWeight={600} fontSize={300}>{glyph}</text>
        <rect x={20} y={372} width={120} height={8} fill={ink.b} />
      </>
    ),
  }),
  vinyl: (_seed, ink) => ({
    a: (
      <g className="motif-spin" style={{ transformOrigin: '150px 204px' }}>
        <circle cx={150} cy={204} r={120} />
        {[104, 90, 76, 62].map((r) => <circle key={r} cx={150} cy={204} r={r} fill="none" stroke={ink.paper} strokeWidth={1.6} opacity={0.65} />)}
        <path d="M 150 204 L 150 170 A 34 34 0 0 1 180 188 Z" fill={ink.paper} opacity={0.5} />
      </g>
    ),
    b: (
      <>
        <circle cx={150} cy={204} r={34} />
        <circle cx={150} cy={204} r={4} fill={ink.paper} />
        <circle cx={262} cy={46} r={16} />
        <rect x={256} y={40} width={10} height={138} transform="rotate(28 262 46)" />
        <rect x={0} y={362} width={W} height={38} />
      </>
    ),
  }),
  lattice: (_seed, _ink, ids) => {
    const levels = [330, 270, 214, 162, 114, 74]
    const half = (y: number) => 14 + ((y - 70) / 260) * 34
    return {
      a: (
        <>
          <circle cx={88} cy={120} r={62} />
          <circle cx={150} cy={640} r={330} fill={`url(#${ids.dots})`} />
        </>
      ),
      b: (
        <>
          <g fill="none" stroke="currentColor" strokeWidth={6} strokeLinejoin="round">
            <polygon points={poly(150 - half(330), 330, 150 + half(330), 330, 150 + half(70), 70, 150 - half(70), 70)} />
            {levels.slice(0, -1).map((y, i) => {
              const next = levels[i + 1] ?? 70
              return <path key={y} d={`M ${150 - half(y)} ${y} L ${150 + half(next)} ${next} M ${150 + half(y)} ${y} L ${150 - half(next)} ${next}`} />
            })}
          </g>
          <rect x={136} y={52} width={28} height={20} />
          <rect x={148} y={20} width={4} height={34} />
          <rect x={0} y={328} width={W} height={72} />
        </>
      ),
    }
  },
  spiral: (_seed, ink) => {
    const points: string[] = []
    for (let t = 0; t <= Math.PI * 8; t += 0.12) {
      const r = 10 + t * 7.4
      points.push(`${(150 + r * Math.cos(t)).toFixed(1)} ${(200 + r * Math.sin(t)).toFixed(1)}`)
    }
    return {
      a: (
        <>
          <circle cx={150} cy={200} r={128} />
          {Array.from({ length: 22 }, (_, i) => <circle key={i} cx={150 + Math.cos(i * 2.4) * (40 + i * 4)} cy={200 + Math.sin(i * 2.4) * (40 + i * 4)} r={2.6} fill={ink.paper} />)}
        </>
      ),
      b: (
        <g className="motif-rotate-slow" style={{ transformOrigin: '150px 200px' }}>
          <path d={`M ${points.join(' L ')}`} fill="none" stroke="currentColor" strokeWidth={14} strokeLinecap="round" />
        </g>
      ),
    }
  },
}

export interface PosterProps {
  art: Art
  /** Zweiter Druckgang gedruckt? Nein heißt: nur Vorabzug in einer Farbe, die zweite schimmert als Geist. */
  printed?: boolean
  numeral?: string
  label?: [string, string]
  live?: boolean
  depth?: boolean
  /** Frisch erzeugt: startet unterbelichtet und entwickelt sich (Dunkelkammer). */
  develop?: boolean
  developDelay?: number
  className?: string
  style?: CSSProperties
}

export function Poster({ art, printed = true, numeral, label, live = false, depth = false, develop = false, developDelay = 0, className = '', style }: PosterProps) {
  const reduce = useReducedMotion()
  // Dunkelkammer: Ein frischer Abzug kommt grau, flau und körnig aus dem Bad und entwickelt sich in 1,35 s.
  // Die zweite Druckfarbe folgt 120 ms später und rastet aus 2,6 px Passerversatz ein.
  const bath = develop && !reduce
  const developTiming = { duration: 1.35, ease: ease.develop, delay: developDelay }
  const uid = useId().replace(/:/g, '')
  const ink = PALETTES[art.palette]
  const ids = { dots: `dots${uid}`, mask: `mask${uid}` }
  const layers = MOTIFS[art.motif](art.seed, ink, ids, art.glyph)
  const blend = ink.dark ? 'normal' : 'multiply'
  const shift = (n: number): CSSProperties | undefined => (depth ? { transform: `translate(calc(var(--px, 0) * ${n}px), calc(var(--py, 0) * ${n}px))` } : undefined)

  return (
    <motion.div
      className={`poster ${live && !reduce ? 'is-live' : ''} ${ink.dark ? 'is-dark' : ''} ${className}`}
      style={{ background: ink.paper, ...style }}
      data-printed={printed}
      data-develop={develop ? 'true' : undefined}
      initial={develop ? (reduce ? { opacity: 0 } : { filter: UNDEREXPOSED }) : false}
      animate={develop ? (reduce ? { opacity: 1 } : { filter: DEVELOPED }) : undefined}
      transition={reduce ? { duration: 0.2, delay: developDelay } : developTiming}
    >
      <svg viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="xMidYMid slice" aria-hidden>
        <defs>
          <pattern id={ids.dots} width={7} height={7} patternUnits="userSpaceOnUse" patternTransform="rotate(18)">
            <circle cx={3.5} cy={3.5} r={1.9} fill="currentColor" />
          </pattern>
          <mask id={ids.mask} maskUnits="userSpaceOnUse" x={0} y={0} width={W} height={H}>
            <motion.rect
              x={0}
              y={0}
              width={W}
              initial={false}
              animate={{ height: printed ? H : 0 }}
              transition={reduce ? { duration: 0 } : { duration: 1.05, ease: [0.65, 0, 0.35, 1] }}
              fill="#fff"
            />
          </mask>
        </defs>
        <g style={shift(5)}>
          <g fill="currentColor" style={{ color: ink.a, mixBlendMode: blend }}>{layers.a}</g>
        </g>
        <g style={shift(11)}>
        <motion.g
          initial={bath ? { opacity: 0, x: 2.6, y: -2.2 } : false}
          animate={bath ? { opacity: 1, x: 0, y: 0 } : undefined}
          transition={{
            opacity: { duration: 0.9, ease: ease.develop, delay: developDelay + 0.12 },
            x: { ...spring.stamp, delay: developDelay + 0.62 },
            y: { ...spring.stamp, delay: developDelay + 0.62 },
          }}
        >
          <g fill="currentColor" style={{ color: ink.b, mixBlendMode: blend, opacity: 0.13 }} transform="translate(1.6 -1.2)">{layers.b}</g>
          <g mask={`url(#${ids.mask})`}>
            <motion.g
              fill="currentColor"
              style={{ color: ink.b, mixBlendMode: blend }}
              initial={false}
              animate={printed && !reduce ? { x: [5, -2.5, 1.6], y: [-3, 1.5, -1.2] } : { x: 1.6, y: -1.2 }}
              transition={{ duration: 0.9, ease: 'easeOut' }}
            >
              {layers.b}
            </motion.g>
          </g>
          <motion.rect
            x={0}
            width={W}
            height={3}
            fill={ink.b}
            initial={false}
            animate={printed ? { y: [0, H], opacity: [0.9, 0] } : { y: 0, opacity: 0 }}
            transition={reduce ? { duration: 0 } : { duration: 1.05, ease: [0.65, 0, 0.35, 1] }}
          />
        </motion.g>
        </g>
        {numeral && (
          <g style={shift(18)}>
            <text x={14} y={388} fontFamily="Fraunces, Georgia, serif" fontWeight={600} fontSize={170} fill={ink.dark ? ink.a : ink.b} style={{ mixBlendMode: blend }} letterSpacing={-8}>
              {numeral}
            </text>
          </g>
        )}
        {label && (
          <g fontFamily="Inter, system-ui, sans-serif" fontSize={11} fontWeight={650} letterSpacing={2.2} fill={ink.dark ? ink.a : ink.b}>
            <text x={16} y={24}>{label[0]}</text>
            <text x={W - 16} y={24} textAnchor="end">{label[1]}</text>
          </g>
        )}
      </svg>
      {bath && (
        <motion.div className="develop-grain" initial={{ opacity: 1 }} animate={{ opacity: 0 }} transition={developTiming} aria-hidden />
      )}
    </motion.div>
  )
}
