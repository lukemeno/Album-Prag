import { AnimatePresence, motion, useReducedMotion, useTransform } from 'motion/react'
import type { FlightLeg } from '../data/trip'
import { spring } from '../motion'
import { useStore } from '../state/store'
import { IconPlane } from './Icons'
import { Perforation, tearClips, useTear } from './Tear'

const HOLES = 9

/**
 * Bordkarte mit Abriss-Perforation, dieselbe Physik wie die Fahrkarte im Opener: Den Abschnitt rechts nach unten
 * ziehen, Loch für Loch reißt er ab und fällt. Das ist der Check-in. Tippen auf den Abschnitt reißt ebenso ab.
 */
export function BoardingPass({ flight }: { flight: FlightLeg }) {
  const { state, dispatch, showToast } = useStore()
  const reduce = useReducedMotion()
  const key = flight.number
  const torn = state.checkedIn.has(key)
  const tear = useTear({
    holes: HOLES,
    fallbackLength: 150,
    onTear: () => {
      dispatch({ type: 'checkIn', flight: key, on: true })
      showToast(`Eingecheckt · ${flight.number} · Sitz ${flight.seat}`)
    },
  })
  const strain = useTransform(tear.progress, [0, 0.6], [0, 1])
  const clips = tearClips(tear, torn ? HOLES : undefined)

  return (
    <div className={`boarding ${torn ? 'is-torn' : ''}`} data-testid="boarding-pass" data-torn={torn} data-holes={torn ? HOLES : tear.torn}>
      <div className="boarding-body" style={{ clipPath: clips.body }}>
        {torn && <span className="edge-glow" aria-hidden />}
        <div className="boarding-top">
          <span>{flight.direction === 'hin' ? 'Hinflug' : 'Rückflug'} · {flight.airline}</span>
          <span className="tnum">{flight.number}</span>
        </div>
        <div className="boarding-route">
          <div>
            <strong className="tnum">{flight.from}</strong>
            <span className="tnum">{flight.departure}</span>
          </div>
          <div className="boarding-line" aria-hidden>
            <motion.span className="boarding-plane" animate={torn && !reduce ? { left: ['0%', '100%'] } : { left: '50%' }} transition={torn ? { duration: 3.2, repeat: Infinity, ease: 'easeInOut', repeatType: 'reverse' } : spring.ui}>
              <IconPlane width={18} height={18} />
            </motion.span>
          </div>
          <div className="right">
            <strong className="tnum">{flight.to}</strong>
            <span className="tnum">{flight.arrival}</span>
          </div>
        </div>
        <div className="boarding-facts tnum">
          <span><em>Gate</em>{flight.gate}</span>
          <span><em>Sitz</em>{flight.seat}</span>
          <span><em>Boarding</em>{flight.boarding}</span>
          <span><em>Buchung</em>{flight.bookingCode}</span>
        </div>
        <AnimatePresence>
          {torn && (
            <motion.button
              type="button"
              className="boarding-checked"
              initial={{ scale: 1.8, rotate: -20, opacity: 0 }}
              animate={{ scale: 1, rotate: -8, opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{ ...spring.stamp, delay: 0.25 }}
              onClick={() => { tear.reset(); dispatch({ type: 'checkIn', flight: key, on: false }) }}
              aria-label="Check-in zurücknehmen"
            >
              Eingecheckt
            </motion.button>
          )}
        </AnimatePresence>
      </div>
      {!torn && <Perforation tear={tear} className="boarding-perf" />}
      <AnimatePresence initial={false}>
        {!torn && (
          <motion.button
            type="button"
            className="boarding-stub"
            data-testid="boarding-stub"
            aria-label="Abschnitt abreißen und einchecken"
            ref={tear.ref}
            style={{ y: tear.y, rotate: tear.rotate, scaleY: tear.scaleY, clipPath: clips.stub, transformOrigin: '0% 100%' }}
            onPan={tear.bind.onPan}
            onPanEnd={tear.bind.onPanEnd}
            onClick={tear.tearNow}
            initial={{ opacity: 0, scale: 0.92 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={reduce ? { opacity: 0, transition: { duration: 0.15 } } : { y: 620, x: 40, rotate: 38, opacity: 0, transition: { duration: 0.9, ease: [0.55, 0, 0.9, 0.4] } }}
          >
            <motion.span className="stub-strain" style={{ opacity: strain }} aria-hidden />
            <span className="stub-label">Abreißen</span>
            <span className="stub-code" aria-hidden>
              {[3, 1, 2, 1, 3, 2, 1, 1, 3, 1, 2].map((w, i) => <i key={i} style={{ width: w * 1.6 }} />)}
            </span>
            <span className="stub-seat tnum">{flight.seat}</span>
          </motion.button>
        )}
      </AnimatePresence>
    </div>
  )
}
