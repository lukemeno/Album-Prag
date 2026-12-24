import { motion, useReducedMotion, type MotionValue } from 'motion/react'
import { useEffect, useState, type CSSProperties, type ReactNode } from 'react'
import type { Art } from '../data/trip'
import { spring } from '../motion'
import { useStore, type LightboxItem } from '../state/store'
import { Poster } from './Poster'

/**
 * Ein Plakat, das per Tippen in die Lightbox wächst (gemeinsame layoutId). Solange die Lightbox es zeigt,
 * bleibt hier nur ein Platzhalter gleicher Größe stehen, damit nichts springt.
 */
export function SharePoster({ id, art, title, caption, printed = true, numeral, radius = 6, develop = false, developDelay = 0, developInDetail = false, className = '', style, children }: {
  id: string; art: Art; title: string; caption: string; printed?: boolean; numeral?: string
  /** Eckenradius der Quelle; läuft im Morph ins Detail mit. */
  radius?: number
  /** Entwickelt sich beim Erscheinen (Dunkelkammer). */
  develop?: boolean
  developDelay?: number
  /** Im Detail noch einmal aus dem Grau entwickeln (geöffnete Erinnerung). */
  developInDetail?: boolean
  className?: string; style?: CSSProperties; children?: ReactNode
}) {
  const { state, dispatch } = useStore()
  const open = state.lightbox?.layoutId === id
  const payload: LightboxItem = { layoutId: id, art, title, caption, printed, numeral, radius, develop: developInDetail }
  return (
    <div className={`shareable ${className}`} style={style}>
      {!open && (
        <motion.button
          type="button"
          layoutId={id}
          className="shareable-hit"
          aria-label={`${title} groß ansehen`}
          data-testid="open-lightbox"
          onClick={(event) => { event.stopPropagation(); dispatch({ type: 'lightbox', item: payload }) }}
          style={{ borderRadius: radius }}
          transition={spring.morph}
        >
          <Poster key={develop ? 'bath' : 'dry'} art={art} printed={printed} numeral={numeral} develop={develop} developDelay={developDelay} />
          {children}
        </motion.button>
      )}
    </div>
  )
}

/** Progressiver Blur: gestapelte Ebenen mit wachsendem Blur, jede nur in ihrem Band sichtbar. */
export function ProgressiveBlur({ side, height, className = '', style }: { side: 'top' | 'bottom'; height: number; className?: string; style?: CSSProperties }) {
  const layers = [1, 2, 4, 8, 16, 28]
  const step = 100 / (layers.length + 1)
  return (
    <div className={`progressive-blur ${side} ${className}`} style={{ height, ...style }} aria-hidden>
      {layers.map((blur, index) => {
        const a = index * step
        const b = a + step
        const c = b + step
        const d = c + step
        const dir = side === 'top' ? 'to top' : 'to bottom'
        return (
          <div
            key={blur}
            style={{
              backdropFilter: `blur(${blur}px)`,
              WebkitBackdropFilter: `blur(${blur}px)`,
              maskImage: `linear-gradient(${dir}, transparent ${a}%, #000 ${b}%, #000 ${c}%, transparent ${d}%)`,
              WebkitMaskImage: `linear-gradient(${dir}, transparent ${a}%, #000 ${b}%, #000 ${c}%, transparent ${d}%)`,
            }}
          />
        )
      })}
    </div>
  )
}

/** Buchstaben steigen gestaffelt aus einer Maske und werden scharf. */
export function SplitText({ text, className = '', delay = 0, stagger = 0.035, as = 'span' }: {
  text: string; className?: string; delay?: number; stagger?: number; as?: 'span' | 'h1' | 'h2'
}) {
  const reduce = useReducedMotion()
  const Tag = motion[as]
  const words = text.split(' ')
  let count = 0
  return (
    <Tag className={`split ${className}`} aria-label={text}>
      {words.map((word, w) => (
        <span className="split-word" key={`${word}-${w}`} aria-hidden>
          {[...word].map((char) => {
            const i = count++
            return (
              <span className="split-mask" key={i}>
                <motion.span
                  className="split-char"
                  initial={reduce ? { opacity: 0 } : { y: '105%', opacity: 0, filter: 'blur(8px)' }}
                  animate={reduce ? { opacity: 1 } : { y: '0%', opacity: 1, filter: 'blur(0px)' }}
                  transition={{ ...spring.soft, delay: delay + i * stagger, opacity: { duration: 0.4, delay: delay + i * stagger } }}
                >
                  {char}
                </motion.span>
              </span>
            )
          })}
          {w < words.length - 1 ? ' ' : null}
        </span>
      ))}
    </Tag>
  )
}

/** Tabular-Ziffern, die beim Wechsel wie ein Zählwerk rollen. */
export function RollingNumber({ value, className = '', testId }: { value: number; className?: string; testId?: string }) {
  const digits = String(value).split('')
  return (
    <span className={`rolling ${className}`} data-testid={testId} data-value={value} aria-label={String(value)}>
      {digits.map((digit, index) => (
        <span className="rolling-col" key={`${digits.length}-${index}`} aria-hidden>
          <motion.span className="rolling-strip" animate={{ y: `${-Number(digit) * 10}%` }} transition={spring.ui} initial={false}>
            {'0123456789'.split('').map((d) => <span key={d}>{d}</span>)}
          </motion.span>
        </span>
      ))}
    </span>
  )
}

/** Bogenring für Fortschritt (Arc Ring). Startet unten links, endet unten rechts: 270 Grad. */
export function ArcRing({ ratio, size = 44, stroke = 3.5, className = '', progress }: {
  ratio: number; size?: number; stroke?: number; className?: string; progress?: MotionValue<number>
}) {
  const r = (size - stroke) / 2
  const c = size / 2
  const sweep = 270
  const arc = (deg: number) => {
    const start = 135
    const end = start + deg
    const rad = (a: number) => (a * Math.PI) / 180
    const x1 = c + r * Math.cos(rad(start))
    const y1 = c + r * Math.sin(rad(start))
    const x2 = c + r * Math.cos(rad(end))
    const y2 = c + r * Math.sin(rad(end))
    return `M ${x1} ${y1} A ${r} ${r} 0 ${deg > 180 ? 1 : 0} 1 ${x2} ${y2}`
  }
  return (
    <svg className={`arc-ring ${className}`} width={size} height={size} viewBox={`0 0 ${size} ${size}`} aria-hidden>
      <path d={arc(sweep)} className="arc-track" strokeWidth={stroke} fill="none" strokeLinecap="round" />
      <motion.path
        d={arc(sweep)}
        className="arc-value"
        strokeWidth={stroke}
        fill="none"
        strokeLinecap="round"
        initial={false}
        animate={progress ? undefined : { pathLength: Math.max(ratio, 0.0001) }}
        style={progress ? { pathLength: progress } : undefined}
        transition={spring.soft}
      />
    </svg>
  )
}

export function useMediaQuery(query: string): boolean {
  const [matches, setMatches] = useState(() => typeof matchMedia !== 'undefined' && matchMedia(query).matches)
  useEffect(() => {
    const media = matchMedia(query)
    const listener = () => setMatches(media.matches)
    media.addEventListener('change', listener)
    return () => media.removeEventListener('change', listener)
  }, [query])
  return matches
}
