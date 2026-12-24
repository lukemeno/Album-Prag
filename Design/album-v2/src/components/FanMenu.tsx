import { AnimatePresence, motion, useReducedMotion } from 'motion/react'
import { useState, type ComponentType, type SVGProps } from 'react'
import { haptic, spring } from '../motion'
import { DAYS } from '../data/trip'
import { focusStop } from '../logic/days'
import { useStore } from '../state/store'
import { IconCamera, IconRain, IconWallet, IconWand } from './Icons'

interface Item { label: string; Icon: ComponentType<SVGProps<SVGSVGElement>>; message: string }

const ITEMS: Item[] = [
  { label: 'Tag neu planen', Icon: IconWand, message: 'Tagesplan neu sortiert, kürzester Weg zuerst' },
  { label: 'Regen-Ideen', Icon: IconRain, message: '3 Ideen für drinnen liegen bereit' },
  { label: 'Ausgabe teilen', Icon: IconWallet, message: 'Ausgabe angelegt, Mia sieht sie gleich' },
  { label: 'Abzug machen', Icon: IconCamera, message: 'Neuer Abzug liegt in Erinnerungen' },
]

/** ✦ fächert vier Aktionen auf einem Viertelkreis auf. Jede kommt mit eigener Verzögerung, wie aufgefächerte Karten. */
export function FanMenu() {
  const { state, dispatch, showToast } = useStore()
  const reduce = useReducedMotion()
  const [open, setOpen] = useState(false)
  const [flash, setFlash] = useState(0)
  const radius = 132

  const run = (item: Item) => {
    setOpen(false)
    haptic(8)
    if (item.Icon !== IconCamera) { showToast(item.message); return }
    // Ein frischer Abzug: Blitz, dann liegt er grau im Bad und entwickelt sich im Detail.
    setFlash((f) => f + 1)
    const day = DAYS[state.dayIndex] ?? DAYS[0]!
    const stop = focusStop(day, state.visited)
    if (!stop) { showToast(item.message); return }
    window.setTimeout(() => dispatch({
      type: 'lightbox',
      item: { layoutId: `abzug-${stop.id}`, art: stop.art, title: stop.title, caption: 'Frisch aus dem Bad. Liegt jetzt bei den Erinnerungen.', develop: true, radius: 14 },
    }), reduce ? 0 : 280)
  }

  return (
    <>
      <AnimatePresence>
        {open && <motion.div className="fan-scrim" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onClick={() => setOpen(false)} data-testid="fan-scrim" />}
      </AnimatePresence>
      <div className="fan-anchor">
        <AnimatePresence>
          {open && ITEMS.map((item, i) => {
            const angle = (180 + (i / (ITEMS.length - 1)) * 90) * (Math.PI / 180)
            const x = Math.cos(angle) * radius
            const y = Math.sin(angle) * radius
            return (
              <motion.button
                type="button"
                key={item.label}
                className={`fan-item ${i < 2 ? 'label-left' : 'label-top'}`}
                data-testid={`fan-${i}`}
                initial={reduce ? { opacity: 0, x, y } : { x: 0, y: 0, scale: 0.3, opacity: 0, rotate: -40 }}
                animate={{ x, y, scale: 1, opacity: 1, rotate: 0 }}
                exit={reduce ? { opacity: 0 } : { x: 0, y: 0, scale: 0.3, opacity: 0, rotate: -20, transition: { ...spring.snappy, delay: (ITEMS.length - 1 - i) * 0.025 } }}
                transition={{ ...spring.snappy, delay: i * 0.045 }}
                onClick={() => run(item)}
              >
                <span className="fan-disc"><item.Icon width={22} height={22} /></span>
                <span className="fan-label">{item.label}</span>
              </motion.button>
            )
          })}
        </AnimatePresence>
        <motion.button
          type="button"
          className={`fab ${open ? 'is-open' : ''}`}
          aria-expanded={open}
          aria-label={open ? 'Menü schließen' : 'Aktionen'}
          data-testid="fab"
         
          transition={spring.snappy}
          onClick={() => { haptic(6); setOpen((v) => !v) }}
        >
          <motion.span animate={{ rotate: open ? 135 : 0, scale: open ? 0.86 : 1 }} transition={spring.snappy} aria-hidden>✦</motion.span>
        </motion.button>
      </div>
      <AnimatePresence>
        {flash > 0 && (
          <motion.div key={flash} className="camera-flash" initial={{ opacity: 0.95 }} animate={{ opacity: 0 }} transition={{ duration: 0.7, ease: 'easeOut' }} onAnimationComplete={() => setFlash(0)} aria-hidden />
        )}
      </AnimatePresence>
    </>
  )
}
