import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { App } from './App'
import './styles/tokens.css'
import './styles/app.css'

// Riso-Körnung einmal erzeugen und als CSS-Variable bereitstellen (keine Bilddatei, kein Filter pro Plakat).
function makeGrain(size = 180): string {
  const canvas = document.createElement('canvas')
  canvas.width = size
  canvas.height = size
  const ctx = canvas.getContext('2d')
  if (!ctx) return 'none'
  const image = ctx.createImageData(size, size)
  for (let i = 0; i < image.data.length; i += 4) {
    const v = Math.random()
    const dark = v < 0.5 ? 0 : 255
    image.data[i] = dark
    image.data[i + 1] = dark
    image.data[i + 2] = dark
    image.data[i + 3] = Math.random() < 0.42 ? 26 + Math.random() * 40 : 0
  }
  ctx.putImageData(image, 0, 0)
  return `url(${canvas.toDataURL('image/png')})`
}
document.documentElement.style.setProperty('--grain', makeGrain())

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
