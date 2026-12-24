import { AnimatePresence, animate, motion, useMotionValue, useReducedMotion, useTransform, type MotionValue, type PanInfo } from 'motion/react'
import { useCallback, useEffect, useRef, useState } from 'react'
import { IDEAS, ME, PARTNER, type Idea, type Vote } from '../data/trip'
import { decideSwipe, rubberband } from '../logic/physics'
import { deckFor, ideaStatus, tally } from '../logic/votes'
import { haptic, spring } from '../motion'
import { useStore } from '../state/store'
import { IconClose, IconHeart, IconLater } from './Icons'
import { Poster } from './Poster'
import { ProgressiveBlur, RollingNumber } from './primitives'

const CARD = { width: 353, height: 392 }

export function IdeaDeck() {
  const { state, dispatch, showToast } = useStore()
  const deck = deckFor(IDEAS, state.votes, ME)
  const counts = tally(state.votes, ME)
  const [match, setMatch] = useState<Idea | null>(null)
  const [leaving, setLeaving] = useState<{ id: string; vote: Vote } | null>(null)
  const top = deck[0]

  const commit = useCallback((idea: Idea, vote: Vote) => {
    dispatch({ type: 'vote', ideaId: idea.id, vote })
    const willMatch = vote === 'ja' && state.votes[idea.id]?.[PARTNER] === 'ja'
    haptic(willMatch ? [10, 60, 10, 60, 24] : 8)
    if (willMatch) setMatch(idea)
    showToast(vote === 'ja' ? (willMatch ? `Match: ${idea.title}` : `Dafür: ${idea.title}`) : vote === 'nein' ? `Nicht dabei: ${idea.title}` : `Für später: ${idea.title}`, {
      label: 'Rückgängig',
      run: () => dispatch({ type: 'undoVote' }),
    })
  }, [dispatch, showToast, state.votes])

  const throwCard = useCallback((vote: Vote) => {
    if (!top || leaving) return
    setLeaving({ id: top.id, vote })
  }, [top, leaving])

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (state.tab !== 'ideen' || state.lightbox) return
      if (event.key === 'ArrowRight') throwCard('ja')
      if (event.key === 'ArrowLeft') throwCard('nein')
      if (event.key === 'ArrowUp') throwCard('offen')
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [throwCard, state.tab, state.lightbox])

  return (
    <div className="ideas scroller" data-testid="ideas">
      <ProgressiveBlur side="top" height={110} className="fixed-top" />
      <header className="page-head">
        <span className="page-kicker">Von Mia gesammelt</span>
        <h1 className="page-title">Ideen</h1>
        <div className="tally" role="group" aria-label="Deine Stimmen">
          <span className="tally-item"><RollingNumber value={counts.ja} testId="count-ja" /><em>Dafür</em></span>
          <span className="tally-item"><RollingNumber value={counts.matches} testId="count-match" /><em>Matches</em></span>
          <span className="tally-item"><RollingNumber value={counts.offen} testId="count-offen" /><em>Später</em></span>
          <span className="tally-item"><RollingNumber value={deck.length} testId="count-left" /><em>Offen</em></span>
        </div>
      </header>

      <div className="deck" data-testid="deck">
        {deck.length === 0 && !leaving && <EmptyDeck onReset={() => dispatch({ type: 'resetVotes' })} />}
        {deck.slice(0, 3).reverse().map((idea) => {
          const depth = deck.indexOf(idea)
          return (
            <DeckCard
              key={idea.id}
              idea={idea}
              depth={depth}
              forced={leaving?.id === idea.id ? leaving.vote : null}
              onDecide={(vote) => setLeaving({ id: idea.id, vote })}
              onGone={(vote) => { setLeaving(null); commit(idea, vote) }}
            />
          )
        })}
      </div>

      <div className="vote-bar" aria-label="Abstimmen">
        <motion.button type="button" className="vote vote-no" transition={spring.snappy} onClick={() => throwCard('nein')} disabled={!top} data-testid="vote-no">
          <IconClose width={24} height={24} /> <span>Nein</span>
        </motion.button>
        <motion.button type="button" className="vote vote-later" transition={spring.snappy} onClick={() => throwCard('offen')} disabled={!top} data-testid="vote-later" aria-label="Später entscheiden">
          <IconLater width={20} height={20} /> <span>Später</span>
        </motion.button>
        <motion.button type="button" className="vote vote-yes" transition={spring.snappy} onClick={() => throwCard('ja')} disabled={!top} data-testid="vote-yes">
          <IconHeart width={24} height={24} /> <span>Dafür</span>
        </motion.button>
      </div>

      <AnimatePresence>{match && <MatchMoment idea={match} onDone={() => setMatch(null)} />}</AnimatePresence>
      <div className="dock-spacer" />
    </div>
  )
}

function DeckCard({ idea, depth, forced, onDecide, onGone }: {
  idea: Idea; depth: number; forced: Vote | null; onDecide: (vote: Vote) => void; onGone: (vote: Vote) => void
}) {
  const reduce = useReducedMotion()
  const x = useMotionValue(0)
  const y = useMotionValue(0)
  const rotate = useTransform(x, [-300, 0, 300], [-16, 0, 16])
  const yes = useTransform(x, [20, 110], [0, 1])
  const no = useTransform(x, [-110, -20], [1, 0])
  const later = useTransform(y, [-120, -24], [1, 0])
  const grabbed = useRef(false)
  const flying = useRef(false)
  const isTop = depth === 0
  const partnerVote = useStoreVote(idea.id)

  const fly = useCallback(async (vote: Vote, velocity = { x: 0, y: 0 }) => {
    if (flying.current) return
    flying.current = true
    if (reduce) { onGone(vote); return }
    // Abwurf mit Feder 200/25, die Loslass-Geschwindigkeit des Fingers läuft weiter.
    const tx = vote === 'ja' ? CARD.width * 1.7 : vote === 'nein' ? -CARD.width * 1.7 : x.get() * 0.4
    const ty = vote === 'offen' ? -CARD.height * 2 : y.get() + velocity.y * 0.12
    await Promise.all([
      animate(x, tx, { ...spring.exit, velocity: velocity.x, restDelta: 2 }),
      animate(y, ty, { ...spring.exit, velocity: velocity.y, restDelta: 2 }),
    ])
    onGone(vote)
  }, [onGone, reduce, x, y])

  useEffect(() => { if (forced && isTop) void fly(forced, { x: forced === 'ja' ? 900 : forced === 'nein' ? -900 : 0, y: forced === 'offen' ? -900 : 0 }) }, [forced, isTop, fly])

  const onPan = (_: PointerEvent, info: PanInfo) => {
    if (!isTop || flying.current) return
    grabbed.current = true
    x.set(info.offset.x)
    // Nach unten gibt es keine Stimme: dort nur Gummiband, (1 - 1 / (y * 0.55 / d + 1)) * d mit d = Kartenhöhe.
    y.set(info.offset.y > 0 ? rubberband(info.offset.y, 0, CARD.height) : info.offset.y)
  }
  const onPanEnd = (_: PointerEvent, info: PanInfo) => {
    if (!isTop || flying.current) return
    const vote = decideSwipe({ x: x.get(), y: y.get() }, info.velocity, CARD)
    if (vote) { onDecide(vote); void fly(vote, info.velocity) }
    else {
      // Kein Momentum: eigenes Zurückfedern 400/40, das die Zeigergeschwindigkeit übernimmt.
      void animate(x, 0, { ...spring.back, velocity: info.velocity.x })
      void animate(y, 0, { ...spring.back, velocity: info.velocity.y })
    }
  }

  return (
    <motion.article
      className={`deck-card ${isTop ? 'is-top' : ''}`}
      data-testid={isTop ? 'deck-top' : undefined}
      data-idea={idea.id}
      style={{ x, y, rotate, zIndex: 10 - depth }}
      initial={{ scale: 0.86, y: 40, opacity: 0 }}
      animate={{ scale: 1 - depth * 0.055, y: depth * 18, opacity: depth > 1 ? 0.7 : 1 }}
      transition={spring.ui}
      onPan={onPan}
      onPanEnd={onPanEnd}
      whileTap={isTop ? { scale: 1.02 } : undefined}
    >
      <Poster art={idea.art} className="deck-poster" />
      <DeckStamp label="Dafür" className="ja" opacity={yes} />
      <DeckStamp label="Nein" className="nein" opacity={no} />
      <DeckStamp label="Später" className="offen" opacity={later} />
      <div className="deck-info">
        <div className="deck-chips">
          <span className="chip">{idea.category}</span>
          <span className={`chip partner ${partnerVote === 'ja' ? 'is-yes' : ''}`}>
            {partnerVote === 'ja' ? 'Mia ist dafür' : partnerVote === 'offen' ? 'Mia überlegt noch' : 'Mia hat noch nicht gewählt'}
          </span>
        </div>
        <h2>{idea.title}</h2>
        <p>{idea.note}</p>
      </div>
    </motion.article>
  )
}

function useStoreVote(ideaId: string) {
  const { state } = useStore()
  return state.votes[ideaId]?.[PARTNER]
}

function DeckStamp({ label, className, opacity }: { label: string; className: string; opacity: MotionValue<number> }) {
  const scale = useTransform(opacity, [0, 1], [1.4, 1])
  return <motion.span className={`deck-stamp ${className}`} style={{ opacity, scale }} aria-hidden>{label}</motion.span>
}

function EmptyDeck({ onReset }: { onReset: () => void }) {
  const { state } = useStore()
  const matches = IDEAS.filter((idea) => ideaStatus(state.votes, idea.id) === 'match')
  return (
    <motion.div className="deck-empty" initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={spring.sheet} data-testid="deck-empty">
      <h2>Alles entschieden.</h2>
      <p className="tnum">{matches.length === 1 ? '1 Match' : `${matches.length} Matches`} mit Mia</p>
      <div className="empty-fan">
        {matches.slice(0, 4).map((idea, i) => (
          <motion.span key={idea.id} className="empty-print" initial={{ rotate: 0, y: 30, opacity: 0 }} animate={{ rotate: (i - (matches.length - 1) / 2) * 9, y: Math.abs(i - (matches.length - 1) / 2) * 8, opacity: 1 }} transition={{ ...spring.print, delay: i * 0.06 }}>
            <Poster art={idea.art} />
          </motion.span>
        ))}
      </div>
      <button type="button" className="btn btn-glass" onClick={onReset}>Stapel neu mischen</button>
    </motion.div>
  )
}

/** Beide dafür: zwei Kreise prallen aufeinander, dann steht die Idee im Plan. */
function MatchMoment({ idea, onDone }: { idea: Idea; onDone: () => void }) {
  useEffect(() => {
    const timer = window.setTimeout(onDone, 2200)
    return () => window.clearTimeout(timer)
  }, [onDone])
  return (
    <motion.div className="match" data-testid="match" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onClick={onDone}>
      <motion.div className="match-card" initial={{ scale: 0.8, y: 30 }} animate={{ scale: 1, y: 0 }} exit={{ scale: 0.9, opacity: 0 }} transition={spring.print}>
        <div className="match-avatars">
          <motion.span className="avatar a big" initial={{ x: -120 }} animate={{ x: [-120, 8, 0] }} transition={{ duration: 0.55, times: [0, 0.7, 1], ease: 'easeOut' }}>A</motion.span>
          <motion.span className="avatar m big" initial={{ x: 120 }} animate={{ x: [120, -8, 0] }} transition={{ duration: 0.55, times: [0, 0.7, 1], ease: 'easeOut' }}>M</motion.span>
          <motion.span className="match-burst" initial={{ scale: 0, opacity: 1 }} animate={{ scale: 2.6, opacity: 0 }} transition={{ delay: 0.38, duration: 0.6 }} />
        </div>
        <span className="match-kicker">Beide dafür</span>
        <strong>{idea.title}</strong>
        <span className="match-sub">Liegt jetzt im Tagesplan bereit</span>
      </motion.div>
    </motion.div>
  )
}
