import type { VoteBook } from '../data/trip'

export function toggleVisited(visited: ReadonlySet<string>, stopId: string): Set<string> {
  const next = new Set(visited)
  if (next.has(stopId)) next.delete(stopId)
  else next.add(stopId)
  return next
}

export interface StoredState {
  visited: string[]
  votes: VoteBook
  night: boolean
  checkedIn: string[]
}

const isStringArray = (value: unknown): value is string[] => Array.isArray(value) && value.every((item) => typeof item === 'string')

/** Liest den gespeicherten Stand; alles Unlesbare ergibt null, der Aufrufer nimmt dann den Standard. */
export function parseStored(raw: string | null): StoredState | null {
  if (!raw) return null
  let data: unknown
  try {
    data = JSON.parse(raw)
  } catch {
    return null
  }
  if (typeof data !== 'object' || data === null) return null
  const record = data as Record<string, unknown>
  if (!isStringArray(record.visited) || !isStringArray(record.checkedIn)) return null
  if (typeof record.votes !== 'object' || record.votes === null) return null
  return { visited: record.visited, votes: record.votes as VoteBook, night: record.night === true, checkedIn: record.checkedIn }
}
