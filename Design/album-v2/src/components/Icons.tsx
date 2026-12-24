import type { SVGProps } from 'react'

// Linien-Icons, 24er Raster, 1,7 Strich. Bewusst keine Emoji.
type P = SVGProps<SVGSVGElement>
const base = (props: P) => ({ width: 22, height: 22, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', strokeWidth: 1.7, strokeLinecap: 'round' as const, strokeLinejoin: 'round' as const, 'aria-hidden': true, ...props })

export const IconTrip = (p: P) => <svg {...base(p)}><rect x="3.5" y="5" width="17" height="15" rx="3.5" /><path d="M3.5 10h17M8 3v4M16 3v4" /></svg>
export const IconStack = (p: P) => <svg {...base(p)}><rect x="6" y="3.5" width="12" height="15" rx="3" /><path d="M4 8.5v9a3 3 0 0 0 3 3h8" /></svg>
export const IconMap = (p: P) => <svg {...base(p)}><path d="M9 4 3.5 6v14L9 18l6 2 5.5-2V4L15 6 9 4Z" /><path d="M9 4v14M15 6v14" /></svg>
export const IconFilm = (p: P) => <svg {...base(p)}><rect x="3.5" y="4" width="17" height="16" rx="2.5" /><path d="M7.5 4v16M16.5 4v16M3.5 9h4M3.5 15h4M16.5 9h4M16.5 15h4" /></svg>
export const IconPlane = (p: P) => <svg {...base(p)}><path d="M10.5 13.5 4 12l-.8-1.6L5 10l5.6.8L15 5.5c.9-.9 2.7-1.4 3.4-.8.6.7.1 2.5-.8 3.4L13.2 12.5l.8 5.6-.6 1.8-1.6-.8-1.3-5.6Z" /></svg>
export const IconCheck = (p: P) => <svg {...base(p)}><path d="m5 12.5 4.5 4.5L19 7.5" /></svg>
export const IconRoute = (p: P) => <svg {...base(p)}><circle cx="6" cy="18" r="2.2" /><circle cx="18" cy="6" r="2.2" /><path d="M8.2 18H15a3 3 0 0 0 0-6H9a3 3 0 0 1 0-6h6.8" /></svg>
export const IconClose = (p: P) => <svg {...base(p)}><path d="M6 6l12 12M18 6 6 18" /></svg>
export const IconRain = (p: P) => <svg {...base(p)}><path d="M7 15a4 4 0 0 1-.6-8 5.5 5.5 0 0 1 10.6 1.4A3.5 3.5 0 0 1 17 15H7Z" /><path d="m8 18-1 2.5M12.5 18l-1 2.5M17 18l-1 2.5" /></svg>
export const IconWallet = (p: P) => <svg {...base(p)}><path d="M4 7.5A2.5 2.5 0 0 1 6.5 5H18v3" /><rect x="4" y="8" width="16.5" height="11" rx="2.5" /><circle cx="16" cy="13.5" r="1.2" /></svg>
export const IconCamera = (p: P) => <svg {...base(p)}><path d="M4 8.5A2.5 2.5 0 0 1 6.5 6h1.8l1.5-2h4.4l1.5 2h1.8A2.5 2.5 0 0 1 20 8.5v8a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 16.5v-8Z" /><circle cx="12" cy="12.5" r="3.4" /></svg>
export const IconWand = (p: P) => <svg {...base(p)}><path d="m4 20 10-10M14 4v3M12.5 5.5h3M19 9v3M17.5 10.5h3M18 3.5l.01.01" /></svg>
export const IconPlay = (p: P) => <svg {...base(p)}><path d="M8 5.5v13l10.5-6.5L8 5.5Z" /></svg>
export const IconPause = (p: P) => <svg {...base(p)}><path d="M8 5.5v13M16 5.5v13" /></svg>
export const IconBrush = (p: P) => <svg {...base(p)}><path d="M14.5 4.5 19.5 9.5 11 18l-5-5 8.5-8.5Z" /><path d="M6 13c-2 1-2 4-3 6 2-.5 5-.6 6-3" /></svg>
export const IconBack = (p: P) => <svg {...base(p)}><path d="M14.5 5.5 8 12l6.5 6.5" /></svg>
export const IconTable = (p: P) => <svg {...base(p)}><rect x="4" y="6" width="8" height="10" rx="1.2" transform="rotate(-8 8 11)" /><rect x="11" y="7" width="8.5" height="10.5" rx="1.2" transform="rotate(7 15 12)" /></svg>
export const IconHeart = (p: P) => <svg {...base(p)}><path d="M12 19.5s-7-4.3-7-9.6A3.9 3.9 0 0 1 12 7.4a3.9 3.9 0 0 1 7 2.5c0 5.3-7 9.6-7 9.6Z" /></svg>
export const IconLater = (p: P) => <svg {...base(p)}><circle cx="12" cy="12" r="8" /><path d="M12 7.5V12l3 2" /></svg>
