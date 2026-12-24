import { AnimatePresence, LayoutGroup, motion, MotionConfig } from 'motion/react'
import { useEffect, useRef, type PointerEvent as ReactPointerEvent } from 'react'
import { DayView } from './components/DayView'
import { Dock } from './components/Dock'
import { DynamicIsland } from './components/DynamicIsland'
import { FanMenu } from './components/FanMenu'
import { Flipbook } from './components/Flipbook'
import { IdeaDeck } from './components/IdeaDeck'
import { Lightbox } from './components/Lightbox'
import { MapView } from './components/MapView'
import { Memories } from './components/Memories'
import { Opener } from './components/Opener'
import { useMediaQuery } from './components/primitives'
import { spring } from './motion'
import { StoreProvider, useStore, type Tab } from './state/store'

export function App() {
  return (
    <MotionConfig reducedMotion="user">
      <StoreProvider>
        <Stage />
      </StoreProvider>
    </MotionConfig>
  )
}

function Stage() {
  const { state } = useStore()
  const framed = useMediaQuery('(min-width: 520px) and (min-height: 760px)')

  useEffect(() => {
    document.documentElement.dataset.theme = state.night ? 'night' : 'day'
  }, [state.night])

  return (
    <div className={`stage ${framed ? 'is-framed' : 'is-bare'}`}>
      {framed && (
        <div className="stage-note">
          <strong>Album</strong>
          <span>Prag · Prototyp v2</span>
        </div>
      )}
      <div className="device">
        <Screen />
      </div>
    </div>
  )
}

const SCREENS: Record<Tab, () => React.JSX.Element> = {
  reise: DayView,
  ideen: IdeaDeck,
  karte: MapView,
  erinnerungen: Memories,
}

function Screen() {
  const { state } = useStore()
  const screen = useRef<HTMLDivElement>(null)
  const Current = SCREENS[state.tab]

  // In der Nacht folgt eine warme Laterne dem Finger oder Zeiger über das Album.
  const onPointerMove = (event: ReactPointerEvent<HTMLDivElement>) => {
    if (!state.night || !screen.current) return
    const rect = screen.current.getBoundingClientRect()
    screen.current.style.setProperty('--lx', `${event.clientX - rect.left}px`)
    screen.current.style.setProperty('--ly', `${event.clientY - rect.top}px`)
  }

  return (
    <div className="screen" ref={screen} onPointerMove={onPointerMove} data-phase={state.phase} data-tab={state.tab}>
      <LayoutGroup>
        <AnimatePresence>
          {state.phase !== 'app' ? (
            <Opener key="opener" />
          ) : (
            <motion.main
              key={`tab-${state.tab}`}
              className="tab-screen"
              initial={{ opacity: 0, scale: 0.985, filter: 'blur(8px)' }}
              animate={{ opacity: 1, scale: 1, filter: 'blur(0px)' }}
              exit={{ opacity: 0, scale: 1.01, filter: 'blur(6px)', transition: { duration: 0.18 } }}
              transition={spring.sheet}
            >
              <Current />
            </motion.main>
          )}
        </AnimatePresence>
        <AnimatePresence>
          {state.lightbox && <Lightbox key={state.lightbox.layoutId} item={state.lightbox} />}
        </AnimatePresence>
      </LayoutGroup>

      <div className="night-veil" aria-hidden />
      <StatusBar />
      <DynamicIsland />
      {state.phase === 'app' && (
        <>
          <Dock />
          <FanMenu />
        </>
      )}
      <AnimatePresence>{state.flipbook && <Flipbook key="flipbook" />}</AnimatePresence>
      <Toast />
      <div className="home-indicator" aria-hidden />
    </div>
  )
}

function StatusBar() {
  return (
    <div className="statusbar tnum" aria-hidden>
      <span>9:41</span>
      <span className="status-icons">
        <svg width="18" height="12" viewBox="0 0 18 12"><rect x="0" y="8" width="3" height="4" rx="1" /><rect x="5" y="5.5" width="3" height="6.5" rx="1" /><rect x="10" y="3" width="3" height="9" rx="1" /><rect x="15" y="0" width="3" height="12" rx="1" /></svg>
        <svg width="16" height="12" viewBox="0 0 16 12"><path d="M8 11.5 5.6 8.8a3.4 3.4 0 0 1 4.8 0L8 11.5Zm-4.2-4.6a6 6 0 0 1 8.4 0l1.4-1.5a8 8 0 0 0-11.2 0l1.4 1.5ZM.6 3.6l1.5 1.5a8.4 8.4 0 0 1 11.8 0l1.5-1.5a10.5 10.5 0 0 0-14.8 0Z" /></svg>
        <svg width="27" height="13" viewBox="0 0 27 13"><rect x="0.5" y="0.5" width="23" height="12" rx="3.8" fill="none" stroke="currentColor" opacity="0.4" /><rect x="2.2" y="2.2" width="17.5" height="8.6" rx="2.4" /><rect x="24.6" y="4.2" width="1.8" height="4.6" rx="0.9" opacity="0.45" /></svg>
      </span>
    </div>
  )
}

function Toast() {
  const { toast } = useStore()
  return (
    <div className="toast-anchor" aria-live="polite">
      <AnimatePresence mode="popLayout">
        {toast && (
          <motion.div
            key={toast.id}
            className="toast"
            data-testid="toast"
            initial={{ opacity: 0, y: -16, scale: 0.94, filter: 'blur(6px)' }}
            animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
            exit={{ opacity: 0, y: -10, scale: 0.96, filter: 'blur(4px)' }}
            transition={spring.ui}
          >
            <span>{toast.text}</span>
            {toast.action && <button type="button" onClick={toast.action.run}>{toast.action.label}</button>}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  )
}
