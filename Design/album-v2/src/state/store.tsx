import { createContext, useCallback, useContext, useEffect, useMemo, useReducer, useRef, useState, type ReactNode } from 'react'
import { DAYS, INITIAL_VOTES, ME, type Art, type Vote, type VoteBook } from '../data/trip'
import { castVote, clearVote } from '../logic/votes'
import { parseStored, toggleVisited } from '../logic/visited'

export type Tab = 'reise' | 'ideen' | 'karte' | 'erinnerungen'
export type Phase = 'intro' | 'table' | 'app'

export interface LightboxItem {
  /** layoutId der Quelle, damit das Plakat nahtlos aus seinem Rahmen wächst. */
  layoutId: string
  art: Art
  title: string
  caption: string
  printed?: boolean
  numeral?: string
  /** Eckenradius der Quelle, damit er im Morph mitläuft. */
  radius?: number
  /** Frischer Abzug oder geöffnete Erinnerung: entwickelt sich im Detail aus dem Grau. */
  develop?: boolean
}

interface State {
  phase: Phase
  tab: Tab
  dayIndex: number
  visited: Set<string>
  votes: VoteBook
  night: boolean
  checkedIn: Set<string>
  lightbox: LightboxItem | null
  flipbook: { dayIndex: number | null } | null
  lastVote: { ideaId: string; vote: Vote } | null
}

type Action =
  | { type: 'phase'; phase: Phase }
  | { type: 'tab'; tab: Tab }
  | { type: 'day'; index: number }
  | { type: 'toggleVisited'; stopId: string }
  | { type: 'vote'; ideaId: string; vote: Vote }
  | { type: 'undoVote' }
  | { type: 'resetVotes' }
  | { type: 'night'; on: boolean }
  | { type: 'checkIn'; flight: string; on: boolean }
  | { type: 'lightbox'; item: LightboxItem | null }
  | { type: 'flipbook'; value: State['flipbook'] }

const STORAGE_KEY = 'album-v2'

function initial(): State {
  const params = new URLSearchParams(typeof location === 'undefined' ? '' : location.search)
  const stored = typeof localStorage === 'undefined' ? null : parseStored(localStorage.getItem(STORAGE_KEY))
  const tab = (params.get('tab') as Tab | null) ?? 'reise'
  const skip = params.get('intro') === '0'
  const day = Number(params.get('day') ?? 0)
  return {
    phase: params.get('table') === '1' ? 'table' : skip ? 'app' : 'intro',
    tab: ['reise', 'ideen', 'karte', 'erinnerungen'].includes(tab) ? tab : 'reise',
    dayIndex: Number.isFinite(day) ? Math.min(Math.max(day, 0), DAYS.length - 1) : 0,
    visited: new Set(stored?.visited ?? []),
    votes: stored?.votes ?? INITIAL_VOTES,
    night: params.get('night') === '1' || (stored?.night ?? false),
    checkedIn: new Set(stored?.checkedIn ?? []),
    lightbox: null,
    flipbook: null,
    lastVote: null,
  }
}

function reducer(state: State, action: Action): State {
  switch (action.type) {
    case 'phase': return { ...state, phase: action.phase }
    case 'tab': return { ...state, tab: action.tab, phase: 'app' }
    case 'day': return { ...state, dayIndex: Math.min(Math.max(action.index, 0), DAYS.length - 1) }
    case 'toggleVisited': return { ...state, visited: toggleVisited(state.visited, action.stopId) }
    case 'vote': return { ...state, votes: castVote(state.votes, action.ideaId, ME, action.vote), lastVote: { ideaId: action.ideaId, vote: action.vote } }
    case 'undoVote': return state.lastVote ? { ...state, votes: clearVote(state.votes, state.lastVote.ideaId, ME), lastVote: null } : state
    case 'resetVotes': return { ...state, votes: INITIAL_VOTES, lastVote: null }
    case 'night': return { ...state, night: action.on }
    case 'checkIn': {
      const next = new Set(state.checkedIn)
      if (action.on) next.add(action.flight)
      else next.delete(action.flight)
      return { ...state, checkedIn: next }
    }
    case 'lightbox': return { ...state, lightbox: action.item }
    case 'flipbook': return { ...state, flipbook: action.value }
  }
}

interface Toast { id: number; text: string; action?: { label: string; run: () => void } }

interface Store {
  state: State
  dispatch: (action: Action) => void
  toast: Toast | null
  showToast: (text: string, action?: Toast['action']) => void
}

const StoreContext = createContext<Store | null>(null)

export function StoreProvider({ children }: { children: ReactNode }) {
  const [state, dispatch] = useReducer(reducer, undefined, initial)
  const [toast, setToast] = useState<Toast | null>(null)
  const timer = useRef<number | undefined>(undefined)

  useEffect(() => {
    const data = { visited: [...state.visited], votes: state.votes, night: state.night, checkedIn: [...state.checkedIn] }
    localStorage.setItem(STORAGE_KEY, JSON.stringify(data))
  }, [state.visited, state.votes, state.night, state.checkedIn])

  const showToast = useCallback((text: string, action?: Toast['action']) => {
    window.clearTimeout(timer.current)
    setToast({ id: Date.now(), text, action })
    timer.current = window.setTimeout(() => setToast(null), action ? 3600 : 2200)
  }, [])

  const value = useMemo(() => ({ state, dispatch, toast, showToast }), [state, toast, showToast])
  return <StoreContext.Provider value={value}>{children}</StoreContext.Provider>
}

export function useStore(): Store {
  const store = useContext(StoreContext)
  if (!store) throw new Error('useStore außerhalb des StoreProvider')
  return store
}
