import { animate, motion, type MotionStyle, useMotionValue, useReducedMotion, useSpring, useTransform, type PanInfo } from 'motion/react'
import { useEffect, type PointerEvent as ReactPointerEvent } from 'react'
import { rubberband } from '../logic/physics'
import { ease, spring } from '../motion'
import { useStore, type LightboxItem } from '../state/store'
import { IconClose } from './Icons'
import { Poster } from './Poster'

/**
 * Vollbild für ein Plakat. Es wächst aus seinem Rahmen (gemeinsame layoutId), die Druckebenen verschieben sich mit
 * Zeiger oder Neigung (Tiefe). Nach unten ziehen schrumpft es, der Hintergrund blendet proportional zur Strecke aus.
 */
export function Lightbox({ item }: { item: LightboxItem }) {
  const { dispatch } = useStore()
  const reduce = useReducedMotion()
  const y = useMotionValue(0)
  const x = useMotionValue(0)
  const backdrop = useTransform(y, [0, 360], [1, 0])
  const scale = useTransform(y, [0, 600], [1, 0.72])
  const chrome = useTransform(y, [0, 120], [1, 0])
  const px = useSpring(0, { stiffness: 90, damping: 18 })
  const py = useSpring(0, { stiffness: 90, damping: 18 })

  const close = () => dispatch({ type: 'lightbox', item: null })
  // Der Morph (Feder 250/25) ruht nach rund 450 ms. Text kommt erst ab etwa 70 % davon, Zeile für Zeile.
  const reveal = { hidden: {}, shown: { transition: { delayChildren: reduce ? 0 : 0.3, staggerChildren: reduce ? 0 : 0.04 } } }
  const line = { hidden: { opacity: 0, y: reduce ? 0 : 8 }, shown: { opacity: 1, y: 0, transition: { duration: reduce ? 0.2 : 0.32, ease: ease.out } } }

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => { if (event.key === 'Escape') dispatch({ type: 'lightbox', item: null }) }
    const onTilt = (event: DeviceOrientationEvent) => {
      if (event.gamma == null || event.beta == null) return
      px.set(Math.max(-1, Math.min(1, event.gamma / 25)))
      py.set(Math.max(-1, Math.min(1, (event.beta - 45) / 25)))
    }
    window.addEventListener('keydown', onKey)
    window.addEventListener('deviceorientation', onTilt)
    return () => { window.removeEventListener('keydown', onKey); window.removeEventListener('deviceorientation', onTilt) }
  }, [dispatch, px, py])

  const onMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    if (reduce || event.pointerType === 'touch') return
    const rect = event.currentTarget.getBoundingClientRect()
    px.set(((event.clientX - rect.left) / rect.width - 0.5) * 2)
    py.set(((event.clientY - rect.top) / rect.height - 0.5) * 2)
  }
  const onPan = (_: PointerEvent, info: PanInfo) => {
    y.set(info.offset.y > 0 ? info.offset.y : rubberband(info.offset.y, 0, 200))
    x.set(info.offset.x * 0.35)
  }
  const onPanEnd = (_: PointerEvent, info: PanInfo) => {
    if (info.offset.y > 110 || info.velocity.y > 650) close()
    else {
      void animate(y, 0, { ...spring.snappy, velocity: info.velocity.y })
      void animate(x, 0, spring.snappy)
    }
  }

  return (
    <motion.div className="lightbox" role="dialog" aria-modal="true" aria-label={item.title} data-testid="lightbox" onPointerMove={onMove}>
      <motion.div className="lightbox-backdrop" style={{ opacity: backdrop }} initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} transition={{ duration: 0.3 }} onClick={close} />
      <motion.div className="lightbox-chrome" style={{ opacity: chrome }}>
        <motion.div variants={reveal} initial="hidden" animate="shown" exit={{ opacity: 0, transition: { duration: 0.1 } }}>
          <motion.span className="grabber" variants={line} aria-hidden />
          <motion.button type="button" className="icon-btn on-dark" variants={line} onClick={close} aria-label="Schließen" data-testid="lightbox-close"><IconClose /></motion.button>
        </motion.div>
      </motion.div>
      <motion.div className="lightbox-stage" style={{ x, y, scale }} onPan={onPan} onPanEnd={onPanEnd} data-testid="lightbox-stage">
        <motion.div
          layoutId={item.layoutId}
          className="lightbox-poster"
          data-testid="lightbox-poster"
          transition={spring.morph}
          style={{ borderRadius: 14, '--px': px, '--py': py } as unknown as MotionStyle}
        >
          <div className={reduce ? '' : 'ken-burns'}>
            <Poster art={item.art} printed={item.printed ?? true} numeral={item.numeral} live depth develop={item.develop} developDelay={0.2} label={['PRAHA', '2026']} />
          </div>
        </motion.div>
      </motion.div>
      <motion.div className="lightbox-caption" style={{ opacity: chrome }}>
        <motion.div variants={reveal} initial="hidden" animate="shown" exit={{ opacity: 0, transition: { duration: 0.1 } }} data-testid="lightbox-caption">
          <motion.span className="lightbox-kicker" variants={line}>{item.develop ? 'Frischer Abzug' : item.printed === false ? 'Vorabzug, eine Farbe' : 'Risodruck, zwei Farben'}</motion.span>
          <motion.h2 variants={line}>{item.title}</motion.h2>
          <motion.p variants={line}>{item.caption}</motion.p>
        </motion.div>
      </motion.div>
    </motion.div>
  )
}
