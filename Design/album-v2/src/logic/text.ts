/** Gedankenstriche (Halbgeviert und Geviert) sind in UI-Texten verboten; Bindestriche sind erlaubt. */
export function findDashes(text: string): string[] {
  return text.match(/[–—]/g) ?? []
}
