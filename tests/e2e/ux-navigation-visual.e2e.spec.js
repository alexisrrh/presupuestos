import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const admin = { email: 'admin.e2e@example.test', password: 'E2e-Admin-Password-2026!' }

async function signIn(page) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(admin.email)
  await page.getByLabel('Contraseña').fill(admin.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.getByRole('heading', { name: /Buenos días\. Esto es lo importante/ })).toBeVisible()
}

async function openMore(page) {
  await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
  return page.locator('section[aria-label="Más secciones"]')
}

test('UX navegación: capturas reales responsive y menú contextual', async ({ page }, testInfo) => {
  await signIn(page)

  for (const [width, height] of [[360, 800], [390, 844], [430, 932], [768, 900], [1440, 900]]) {
    await page.setViewportSize({ width, height })
    await page.goto('/')
    await expect(page.getByRole('heading', { name: /Buenos días\. Esto es lo importante/ })).toBeVisible()
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
    await captureScreenshot(page, testInfo, `ux-dashboard-${width}.png`)

    if (width <= 430) {
      const more = await openMore(page)
      await expect(more).toBeVisible()
      await captureScreenshot(page, testInfo, `ux-menu-mas-${width}.png`)
      await page.getByRole('button', { name: 'Más secciones' }).click()
      await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Personal' }).click()
      await page.getByRole('button', { name: /Trabajadores Altas, accesos/ }).click()
      await expect(page.getByRole('heading', { name: 'Trabajadores' })).toBeVisible()
      await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
    } else if (width === 768) {
      await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Personal' }).click()
      await page.getByRole('button', { name: /Jornadas Revisar tramos/ }).click()
      await expect(page.getByRole('heading', { name: 'Jornadas' })).toBeVisible()
    } else {
      await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Jornadas' }).click()
      await expect(page.getByRole('heading', { name: 'Jornadas' })).toBeVisible()
    }
    await captureScreenshot(page, testInfo, `ux-jornadas-${width}.png`)
  }
})
