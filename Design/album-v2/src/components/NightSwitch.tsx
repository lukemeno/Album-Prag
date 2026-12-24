import { motion } from 'motion/react'
import { flushSync } from 'react-dom'
import { useRef } from 'react'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'

/**
 * Tag/Nacht als kleiner Himmel: die Sonne rollt nach rechts und wird vom Schatten zur Sichel, Sterne gehen an.
 * Der Wechsel läuft als kreisförmige Enthüllung vom Schalter aus (View Transitions), sonst sofort.
 */
export function NightSwitch() {
  const { state, dispatch } = useStore()
  const button = useRef<HTMLButtonElement>(null)
  const night = state.night

  const toggle = () => {
    haptic(8)
    const next = !night
    const doc = document as Document & { startViewTransition?: (cb: () => void) => { ready: Promise<void> } }
    const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches
    if (!doc.startViewTransition || reduce) {
      dispatch({ type: 'night', on: next })
      return
    }
    const rect = button.current?.getBoundingClientRect()
    const x = rect ? rect.left + rect.width / 2 : innerWidth / 2
    const y = rect ? rect.top + rect.height / 2 : 0
    const radius = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))
    const transition = doc.startViewTransition(() => { flushSync(() => dispatch({ type: 'night', on: next })) })
    void transition.ready.then(() => {
      document.documentElement.animate(
        { clipPath: [`circle(0px at ${x}px ${y}px)`, `circle(${radius}px at ${x}px ${y}px)`] },
        { duration: 720, easing: 'cubic-bezier(0.65, 0, 0.35, 1)', pseudoElement: '::view-transition-new(root)' },
      )
    })
  }

  return (
    <button ref={button} type="button" role="switch" aria-checked={night} aria-label="Nachtmodus" data-testid="night-switch" className={`night-switch ${night ? 'on' : ''}`} onClick={toggle}>
      <span className="ns-stars" aria-hidden>
        <i /><i /><i />
      </span>
      <motion.span className="ns-knob" animate={{ x: night ? 26 : 0 }} transition={spring.snappy} aria-hidden>
        <motion.span className="ns-shadow" animate={{ x: night ? 0 : 22, opacity: night ? 1 : 0 }} transition={spring.ui} />
      </motion.span>
    </button>
  )
}
