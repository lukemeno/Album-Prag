import type { Idea, Person, Vote, VoteBook } from '../data/trip'
import { TRAVELERS } from '../data/trip'

export type IdeaStatus = 'match' | 'verworfen' | 'offen' | 'wartet'

/** Gibt einen neuen Stand zurück; der alte bleibt unverändert. */
export function castVote(book: VoteBook, ideaId: string, person: Person, vote: Vote): VoteBook {
  return { ...book, [ideaId]: { ...book[ideaId], [person]: vote } }
}

export function clearVote(book: VoteBook, ideaId: string, person: Person): VoteBook {
  const current = { ...book[ideaId] }
  delete current[person]
  return { ...book, [ideaId]: current }
}

/** Ein Nein verwirft, beide Ja ergibt ein Match, sonst offen oder wartend. */
export function ideaStatus(book: VoteBook, ideaId: string, people: Person[] = TRAVELERS): IdeaStatus {
  const votes = people.map((person) => book[ideaId]?.[person])
  if (votes.includes('nein')) return 'verworfen'
  if (votes.every((vote) => vote === 'ja')) return 'match'
  if (votes.includes('offen')) return 'offen'
  return 'wartet'
}

/** Der Stapel: alle Ideen, zu denen diese Person noch nichts gesagt hat, in Originalreihenfolge. */
export function deckFor(ideas: Idea[], book: VoteBook, person: Person): Idea[] {
  return ideas.filter((idea) => book[idea.id]?.[person] === undefined)
}

export interface Tally { ja: number; nein: number; offen: number; matches: number }

export function tally(book: VoteBook, person: Person): Tally {
  const result: Tally = { ja: 0, nein: 0, offen: 0, matches: 0 }
  for (const ideaId of Object.keys(book)) {
    const vote = book[ideaId]?.[person]
    if (vote) result[vote] += 1
    if (vote && ideaStatus(book, ideaId) === 'match') result.matches += 1
  }
  return result
}
