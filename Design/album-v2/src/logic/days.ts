import { DAYS, type Stop, type TripDay } from '../data/trip'

export function stopsForDay(days: TripDay[], dayId: string): Stop[] {
  return days.find((day) => day.id === dayId)?.stops ?? []
}

export interface Progress { done: number; total: number; ratio: number }

export function dayProgress(day: TripDay, visited: ReadonlySet<string>): Progress {
  const total = day.stops.length
  const done = day.stops.filter((stop) => visited.has(stop.id)).length
  return { done, total, ratio: total === 0 ? 0 : done / total }
}

/** Der Stopp, der im Rampenlicht steht: der erste unbesuchte, sonst der letzte des Tages. */
export function focusStop(day: TripDay, visited: ReadonlySet<string>): Stop | undefined {
  return day.stops.find((stop) => !visited.has(stop.id)) ?? day.stops.at(-1)
}

export function clampDayIndex(index: number, count = DAYS.length): number {
  return Math.min(Math.max(Math.round(index), 0), count - 1)
}
