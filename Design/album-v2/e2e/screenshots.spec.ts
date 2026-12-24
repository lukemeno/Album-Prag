import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, renameSync, rmSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { test, type Locator, type Page } from '@playwright/test'

// Erzeugt die prüfbaren Bilder in screenshots/ (393 x 852, Pixeldichte 2) und einen kurzen Rundgang als Video und GIF.
const OUT = join(dirname(fileURLToPath(import.meta.url)), '..', 'screenshots')
mkdirSync(OUT, { recursive: true })

async function open(page: Page, query = '') {
  await page.goto(`/${query}`)
  await page.evaluate(() => localStorage.clear())
  await page.goto(`/${query}`)
}

async function grab(locator: Locator) {
  const box = await locator.boundingBox()
  if (!box) throw new Error('Element ohne Fläche')
  return { x: box.x + box.width / 2, y: box.y + box.height / 2 }
}

/** Zieht und hält: das Bild entsteht mitten in der Geste. */
async function hold(page: Page, from: { x: number; y: number }, dx: number, dy: number, steps = 12) {
  await page.mouse.move(from.x, from.y)
  await page.mouse.down()
  for (let i = 1; i <= steps; i += 1) {
    await page.mouse.move(from.x + (dx * i) / steps, from.y + (dy * i) / steps)
    await page.waitForTimeout(20)
  }
  await page.waitForTimeout(260)
}

const shot = (page: Page, name: string) => page.screenshot({ path: join(OUT, `${name}.png`) })

test.describe.configure({ mode: 'serial' })

test('01 Opener: Abzüge entwickeln sich in der Dunkelkammer', async ({ page }) => {
  await open(page)
  await page.getByTestId('opener').and(page.locator('[data-stage="pile"]')).waitFor()
  await page.waitForTimeout(650)
  await shot(page, '01-opener')
})

test('02 Lichttisch: Fahrkarte halb abgerissen', async ({ page }) => {
  await open(page, '?table=1')
  await page.waitForTimeout(1600)
  await hold(page, await grab(page.getByTestId('open-trip')), 0, 50)
  await shot(page, '02-lichttisch')
  await page.mouse.up()
})

test('03 Tag: besucht, zweite Farbe gedruckt, Stempel', async ({ page }) => {
  await open(page, '?intro=0')
  await page.waitForTimeout(700)
  await page.getByTestId('visit-toggle').click()
  await page.getByTestId('toast').waitFor({ state: 'detached', timeout: 6000 })
  await page.waitForTimeout(300)
  await shot(page, '03-tag')
})

test('04 Lightbox nach dem Morph', async ({ page }) => {
  await open(page, '?intro=0')
  await page.waitForTimeout(700)
  await page.getByTestId('spotlight').getByTestId('open-lightbox').click()
  await page.mouse.move(250, 330)
  await page.waitForTimeout(1100)
  await shot(page, '04-lightbox')
})

test('05 Ideen-Stapel im Zug mit Stempel', async ({ page }) => {
  await open(page, '?intro=0&tab=ideen')
  await page.waitForTimeout(900)
  await hold(page, await grab(page.getByTestId('deck-top')), 120, -14)
  await shot(page, '05-ideen-stapel')
  await page.mouse.up()
})

test('06 Karte mit gezeichneter Route', async ({ page }) => {
  await open(page, '?intro=0&tab=karte&day=1')
  await page.waitForTimeout(2300)
  await shot(page, '06-karte')
})

test('07 Daumenkino mitten im Umblättern', async ({ page }) => {
  await open(page, '?intro=0&tab=erinnerungen')
  await page.waitForTimeout(600)
  await page.getByTestId('open-flipbook').click()
  await page.waitForTimeout(900)
  // Rund 60 Grad: das Blatt steht schräg im Raum, Rückseite und Schatten sind zu sehen.
  await hold(page, await grab(page.locator('.book')), -100, 6, 14)
  await shot(page, '07-erinnerungen-flipbook')
  await page.mouse.up()
})

test('08 Bordkarte mitten im Abriss', async ({ page }) => {
  await open(page, '?intro=0')
  await page.waitForTimeout(600)
  await page.getByTestId('boarding-pass').evaluate((node) => node.scrollIntoView({ block: 'center' }))
  await page.waitForTimeout(500)
  await hold(page, await grab(page.getByTestId('boarding-stub')), 0, 78)
  await shot(page, '08-bordkarte')
  await page.mouse.up()
})

test('09 Nacht mit Laterne', async ({ page }) => {
  await open(page, '?intro=0&night=1')
  await page.waitForTimeout(800)
  await page.mouse.move(250, 520)
  await page.waitForTimeout(900)
  await shot(page, '09-nacht')
})

test('10 Erinnerung in der Dunkelkammer', async ({ page }) => {
  await open(page, '?intro=0&tab=erinnerungen')
  await page.waitForTimeout(700)
  await page.getByTestId('envelope-d2').getByRole('button', { name: /öffnen/ }).click()
  await page.waitForTimeout(420)
  await shot(page, '10-dunkelkammer')
})

test('Rundgang als Video und GIF', async ({ browser }) => {
  const context = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 2, recordVideo: { dir: OUT, size: { width: 393, height: 852 } } })
  const page = await context.newPage()
  await open(page)
  await page.getByTestId('opener').and(page.locator('[data-stage="spread"]')).waitFor()
  await page.waitForTimeout(900)
  const stub = await grab(page.getByTestId('open-trip'))
  await page.mouse.move(stub.x, stub.y)
  await page.mouse.down()
  for (let i = 1; i <= 24; i += 1) { await page.mouse.move(stub.x, stub.y + i * 5); await page.waitForTimeout(40) }
  await page.mouse.up()
  await page.getByTestId('day-view').waitFor()
  await page.waitForTimeout(900)
  await page.getByTestId('visit-toggle').click()
  await page.waitForTimeout(1700)
  await page.getByTestId('spotlight').getByTestId('open-lightbox').click()
  await page.waitForTimeout(1500)
  await page.keyboard.press('Escape')
  await page.waitForTimeout(700)
  await page.getByTestId('tab-ideen').click()
  await page.waitForTimeout(900)
  const card = await grab(page.getByTestId('deck-top'))
  await page.mouse.move(card.x, card.y)
  await page.mouse.down()
  for (let i = 1; i <= 6; i += 1) { await page.mouse.move(card.x - i * 22, card.y); await page.waitForTimeout(16) }
  await page.mouse.up()
  await page.waitForTimeout(1200)
  await page.getByTestId('tab-erinnerungen').click()
  await page.waitForTimeout(700)
  await page.getByTestId('envelope-d1').getByRole('button', { name: /öffnen/ }).click()
  await page.waitForTimeout(2200)
  const video = page.video()
  await context.close()
  const raw = await video?.path()
  if (!raw) return
  const webm = join(OUT, 'rundgang.webm')
  renameSync(raw, webm)
  try {
    execFileSync('ffmpeg', ['-loglevel', 'error', '-y', '-i', webm, '-c:v', 'libx264', '-crf', '26', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', join(OUT, 'rundgang.mp4')])
    execFileSync('ffmpeg', ['-loglevel', 'error', '-y', '-i', webm, '-vf', 'fps=10,scale=270:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=bayer:bayer_scale=5', join(OUT, 'rundgang.gif')])
    rmSync(webm)
  } catch {
    // Ohne ffmpeg bleibt das WebM-Video.
  }
  test.info().annotations.push({ type: 'video', description: existsSync(join(OUT, 'rundgang.gif')) ? 'webm, mp4, gif' : 'webm' })
})
