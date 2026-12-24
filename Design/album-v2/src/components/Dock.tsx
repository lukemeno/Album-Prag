import { motion } from 'motion/react'
import type { ComponentType, SVGProps } from 'react'
import { haptic, spring } from '../motion'
import { useStore, type Tab } from '../state/store'
import { IconMap, IconStack, IconTrip, IconFilm } from './Icons'
import { ProgressiveBlur } from './primitives'

const TABS: Array<{ id: Tab; label: string; Icon: ComponentType<SVGProps<SVGSVGElement>> }> = [
  { id: 'reise', label: 'Reise', Icon: IconTrip },
  { id: 'ideen', label: 'Ideen', Icon: IconStack },
  { id: 'karte', label: 'Karte', Icon: IconMap },
  { id: 'erinnerungen', label: 'Album', Icon: IconFilm },
]

/** Schwebende Glas-Leiste. Die aktive Linse gleitet zwischen den Tabs (gemeinsame layoutId). */
export function Dock() {
  const { state, dispatch } = useStore()
  return (
    <>
      <ProgressiveBlur side="bottom" height={130} className="dock-blur" />
      <nav className="dock" aria-label="Bereiche">
        {TABS.map(({ id, label, Icon }) => {
          const active = state.tab === id
          return (
            <button
              type="button"
              key={id}
              className={`dock-btn ${active ? 'is-active' : ''}`}
              aria-current={active ? 'page' : undefined}
              data-testid={`tab-${id}`}
              onClick={() => { if (!active) haptic(5); dispatch({ type: 'tab', tab: id }) }}
            >
              {active && <motion.span layoutId="dock-lens" className="dock-lens" transition={spring.ui} />}
              <Icon width={21} height={21} />
              <span>{label}</span>
            </button>
          )
        })}
      </nav>
    </>
  )
}
