import { test as base, expect, type Locator, type Page } from '@playwright/test'

// Jeder Test sammelt Konsolenfehler und scheitert, wenn einer auftaucht.
const test = base.extend<{ consoleErrors: string[] }>({
  consoleErrors: [
    async ({ page }, use) => {
      const errors: string[] = []
      page.on('console', (message) => { if (message.type() === 'error') errors.push(message.text()) })
      page.on('pageerror', (error) => errors.push(error.message))
      await use(errors)
      expect(errors, 'Konsolenfehler').toEqual([])
    },
    { auto: true },
  ],
})

async function open(page: Page, query = '') {
  await page.goto(`/${query}`)
  await page.evaluate(() => localStorage.clear())
  await page.goto(`/${query}`)
}

async function center(locator: Locator) {
  const box = await locator.boundingBox()
  if (!box) throw new Error('Element ohne Fläche')
  return { x: box.x + box.width / 2, y: box.y + box.height / 2, width: box.width, height: box.height }
}

/** Zieht mit echten Zeigerereignissen. Langsam heißt: am Ende kurz stehen bleiben, damit keine Geschwindigkeit übrig ist. */
async function drag(page: Page, from: { x: number; y: number }, dx: number, dy: number, { steps = 14, delay = 16, settle = 0, release = true } = {}) {
  await page.mouse.move(from.x, from.y)
  await page.mouse.down()
  for (let i = 1; i <= steps; i += 1) {
    await page.mouse.move(from.x + (dx * i) / steps, from.y + (dy * i) / steps)
    if (delay) await page.waitForTimeout(delay)
  }
  if (settle) await page.waitForTimeout(settle)
  if (release) await page.mouse.up()
}

test('Opener läuft: Dunkelkammer, Lichttisch, dann reißt die Fahrkarte Loch für Loch ab', async ({ page }) => {
  await open(page)
  const opener = page.getByTestId('opener')
  await expect(opener).toHaveAttribute('data-stage', 'dark')
  await expect(opener).toHaveAttribute('data-stage', 'spread', { timeout: 5000 })

  const ticket = page.getByTestId('tear-ticket')
  const stub = page.getByTestId('open-trip')
  await expect(stub).toBeVisible()
  await page.waitForTimeout(700)

  // Halber Zug: Löcher reißen nacheinander, beim Loslassen schnappt der Abschnitt zurück.
  const start = await center(stub)
  await page.mouse.move(start.x, start.y)
  await page.mouse.down()
  const seen: number[] = []
  for (let i = 1; i <= 10; i += 1) {
    await page.mouse.move(start.x, start.y + i * 5)
    await page.waitForTimeout(30)
    seen.push(Number(await ticket.getAttribute('data-torn')))
  }
  await page.waitForTimeout(160)
  await page.mouse.up()
  expect(new Set(seen.filter((n) => n > 0)).size, `Löcher nacheinander: ${seen.join(',')}`).toBeGreaterThanOrEqual(3)
  expect(seen).toEqual([...seen].sort((a, b) => a - b))
  expect(Math.max(...seen)).toBeLessThan(7)
  await expect(ticket).toHaveAttribute('data-torn', '0', { timeout: 2000 })
  await expect(opener).toBeVisible()

  // Voller Zug: alle sieben Löcher, dann öffnet sich die Reise.
  await drag(page, await center(stub), 0, 140, { steps: 14, delay: 20 })
  await expect(ticket).toHaveAttribute('data-done', 'true')
  await expect(page.getByTestId('day-view')).toBeVisible({ timeout: 4000 })
  await expect(opener).toHaveCount(0)
})

test('Ideen-Stapel: Wurf über die halbe Breite und schneller Wisch zählen, kurzer Zug federt zurück', async ({ page }) => {
  await open(page, '?intro=0&tab=ideen')
  const top = page.getByTestId('deck-top')
  await expect(top).toBeVisible()
  await expect(page.getByTestId('count-ja')).toHaveAttribute('data-value', '0')
  const left = Number(await page.getByTestId('count-left').getAttribute('data-value'))

  // Kurz und langsam: zurück an den Platz, keine Stimme.
  const first = await top.getAttribute('data-idea')
  await drag(page, await center(top), 70, 0, { steps: 10, delay: 30, settle: 200 })
  await page.waitForTimeout(600)
  await expect(top).toHaveAttribute('data-idea', first ?? '')
  const rest = await center(top)
  expect(Math.abs(rest.x - 196.5)).toBeLessThan(3)

  // Mehr als die halbe Breite nach rechts, langsam: Dafür.
  await drag(page, await center(top), 200, 10, { steps: 16, delay: 25, settle: 200 })
  await expect(page.getByTestId('count-ja')).toHaveAttribute('data-value', '1', { timeout: 3000 })
  await expect(top).not.toHaveAttribute('data-idea', first ?? '')
  // Mia war schon dafür: Match. Tippen schließt den Moment.
  await expect(page.getByTestId('match')).toBeVisible()
  await expect(page.getByTestId('count-match')).toHaveAttribute('data-value', '1')
  await page.getByTestId('match').click()
  await expect(page.getByTestId('match')).toHaveCount(0)

  // Kurzer, schneller Wisch nach links (über 500 px/s): Nein, obwohl der Weg klein ist.
  const second = await top.getAttribute('data-idea')
  // Fünf Frames, rund 1300 px/s: so schnell wie ein echter Wisch. Ereignisse im selben Frame hätten Geschwindigkeit 0.
  await drag(page, await center(top), -110, 0, { steps: 5, delay: 16 })
  await expect(top).not.toHaveAttribute('data-idea', second ?? '', { timeout: 3000 })
  await expect(page.getByTestId('count-left')).toHaveAttribute('data-value', String(left - 2))
  await expect(page.getByTestId('count-ja')).toHaveAttribute('data-value', '1')
})

test('Besucht druckt die zweite Farbe mit Stempel und lässt sich zurücknehmen', async ({ page }) => {
  await open(page, '?intro=0')
  const spotlight = page.getByTestId('spotlight')
  const toggle = page.getByTestId('visit-toggle')
  await expect(spotlight).toHaveAttribute('data-visited', 'false')
  await toggle.click()
  await expect(spotlight).toHaveAttribute('data-visited', 'true')
  await expect(toggle).toHaveAttribute('aria-pressed', 'true')
  await expect(page.getByTestId('visited-stamp')).toBeVisible()
  await expect(page.getByTestId('day-ring')).toHaveAttribute('data-ratio', '0.33')
  await toggle.click()
  await expect(toggle).toHaveAttribute('aria-pressed', 'false')
  await expect(page.getByTestId('day-ring')).toHaveAttribute('data-ratio', '0.00')
})

test('Lightbox: Morph aus der Reise, Text erst nach zwei Dritteln, Schließen per Escape und Wisch', async ({ page }) => {
  await open(page, '?intro=0')
  await page.waitForTimeout(600)
  const samples = await page.evaluate(async () => {
    const out: Array<{ t: number; w: number; o: number; r: string }> = []
    const source = document.querySelector<HTMLElement>('[data-testid="spotlight"] [data-testid="open-lightbox"]')
    if (!source) throw new Error('Quelle fehlt')
    const t0 = performance.now()
    source.click()
    while (performance.now() - t0 < 900) {
      await new Promise((resolve) => requestAnimationFrame(resolve))
      const poster = document.querySelector('[data-testid="lightbox-poster"]')
      const title = document.querySelector('[data-testid="lightbox-caption"] h2')
      out.push({
        t: performance.now() - t0,
        w: poster?.getBoundingClientRect().width ?? 0,
        o: title ? Number(getComputedStyle(title).opacity) : 0,
        r: poster ? getComputedStyle(poster).borderTopLeftRadius : '',
      })
    }
    return out
  })
  const shown = samples.filter((sample) => sample.w > 0)
  const from = shown[0]!
  const to = shown.at(-1)!
  expect(from.w, 'beginnt in Quellgröße').toBeLessThan(to.w * 0.6)
  expect(to.w).toBeGreaterThan(330)
  const textStart = shown.find((sample) => sample.o > 0.05)!
  const progressAtText = (textStart.w - from.w) / (to.w - from.w)
  expect(progressAtText, `Text kam bei ${Math.round(progressAtText * 100)} % des Morphs`).toBeGreaterThanOrEqual(0.65)
  expect(new Set(shown.map((sample) => sample.r)).size, 'Eckenradius läuft im Morph mit').toBeGreaterThan(2)
  await expect(page.getByTestId('lightbox-caption').locator('h2')).toHaveCSS('opacity', '1')

  await page.keyboard.press('Escape')
  await expect(page.getByTestId('lightbox')).toHaveCount(0)

  await page.getByTestId('spotlight').getByTestId('open-lightbox').click()
  await expect(page.getByTestId('lightbox')).toBeVisible()
  await page.waitForTimeout(600)
  await drag(page, await center(page.getByTestId('lightbox-stage')), 0, 240, { steps: 12, delay: 16 })
  await expect(page.getByTestId('lightbox')).toHaveCount(0)
})

test('Lightbox-Morph auch aus der Karte', async ({ page }) => {
  await open(page, '?intro=0&tab=karte')
  await page.getByTestId('map-list').getByTestId('open-lightbox').first().click()
  await expect(page.getByTestId('lightbox')).toBeVisible()
  await expect.poll(async () => (await page.getByTestId('lightbox-poster').boundingBox())?.width ?? 0).toBeGreaterThan(330)
  await page.keyboard.press('Escape')
  await expect(page.getByTestId('lightbox')).toHaveCount(0)
})

test('Tagesstreifen wechselt den Inhalt', async ({ page }) => {
  await open(page, '?intro=0')
  const view = page.getByTestId('day-view')
  await expect(view).toHaveAttribute('data-day', 'd1')
  await page.getByTestId('film-d3').click()
  await expect(view).toHaveAttribute('data-day', 'd3')
  await expect(page.getByTestId('spotlight')).toHaveCount(1)
  await expect(page.getByTestId('spotlight')).toContainText('Prager Burg')
})

test('Karte zeigt die Route des Tages und wechselt mit dem Tag', async ({ page }) => {
  await open(page, '?intro=0&tab=karte')
  const route = page.getByTestId('map-route')
  await expect(route).toBeVisible()
  const length = await route.evaluate((path) => (path as SVGPathElement).getTotalLength())
  expect(length).toBeGreaterThan(100)
  await page.waitForTimeout(1800)
  const drawn = await route.evaluate((path) => getComputedStyle(path).strokeDashoffset)
  expect(Math.abs(parseFloat(drawn))).toBeLessThan(1)
  const before = await route.getAttribute('d')
  await page.locator('.map-day', { hasText: 'Di 6' }).click()
  await expect.poll(() => route.getAttribute('d')).not.toBe(before)
})

test('Bordkarte reißt an der Perforation ab und die Island zeigt den Flug', async ({ page }) => {
  await open(page, '?intro=0')
  const pass = page.getByTestId('boarding-pass')
  await pass.evaluate((node) => node.scrollIntoView({ block: 'center' }))
  await page.waitForTimeout(500)
  await drag(page, await center(page.getByTestId('boarding-stub')), 0, 200, { steps: 16, delay: 20 })
  await expect(pass).toHaveAttribute('data-torn', 'true')
  await expect(page.getByTestId('island')).toHaveAttribute('data-mode', 'flight')
})

test('Geöffnete Erinnerung startet unterbelichtet und entwickelt sich', async ({ page }) => {
  await open(page, '?intro=0&tab=erinnerungen')
  await page.getByTestId('envelope-d1').getByRole('button', { name: /öffnen/ }).first().click()
  const poster = page.getByTestId('envelope-d1').locator('.poster[data-develop="true"]').first()
  await expect(poster).toBeAttached()
  const early = await poster.evaluate((node) => getComputedStyle(node).filter)
  const gray = Number(/grayscale\(([\d.]+)\)/.exec(early)?.[1] ?? 0)
  expect(gray, `früh: ${early}`).toBeGreaterThan(0.5)
  await expect.poll(async () => poster.evaluate((node) => getComputedStyle(node).filter), { timeout: 4000 }).toMatch(/grayscale\(0\)/)
})

test('Kein Gedankenstrich im sichtbaren Text', async ({ page }) => {
  const dash = /[–—]/
  const texts: string[] = []
  const collect = async (where: string) => {
    const text = await page.evaluate(() => {
      const labels = [...document.querySelectorAll('[aria-label]')].map((node) => node.getAttribute('aria-label') ?? '')
      return `${document.body.innerText}\n${labels.join('\n')}`
    })
    texts.push(`${where}: ${text}`)
  }
  await open(page)
  await expect(page.getByTestId('opener')).toHaveAttribute('data-stage', 'spread', { timeout: 5000 })
  await collect('Opener')
  for (const tab of ['reise', 'ideen', 'karte', 'erinnerungen']) {
    await open(page, `?intro=0&tab=${tab}`)
    await page.waitForTimeout(400)
    await collect(tab)
  }
  await page.getByTestId('open-flipbook').click()
  await collect('Daumenkino')
  await open(page, '?intro=0')
  await page.getByTestId('spotlight').getByTestId('open-lightbox').click()
  await page.waitForTimeout(500)
  await collect('Lightbox')
  const hits = texts.filter((text) => dash.test(text)).map((text) => text.split(':')[0])
  expect(hits).toEqual([])
})
