import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const admin = { email: 'admin.e2e@example.test', password: 'E2e-Admin-Password-2026!' }

async function signIn(page) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(admin.email)
  await page.getByLabel('Contraseña').fill(admin.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.locator('h1, h2').filter({ hasText: /Buenos días|Centro de operaciones|Fichaje|Presupuestos|Trabajadores|Jornadas|Control mensual|Licitaciones|Obras|Documentos/i }).first()).toBeVisible()
}

test.describe('CM-2 Control mensual', () => {
  test('admin abre el panel y ve el periodo actual sin formularios salariales', async ({ page }, testInfo) => {
    await page.setViewportSize({ width: 1440, height: 900 })
    await signIn(page)
    await page.getByRole('button', { name: 'Control mensual', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Control mensual' })).toBeVisible()
    await expect(page.getByLabel('Mes del control')).toBeVisible()
    await expect(page.getByText('Estimación no disponible')).toHaveCount(0)
    await expect(page.getByRole('button', { name: 'Ver detalle' }).first()).toBeVisible()
    await page.getByRole('button', { name: 'Ver detalle' }).first().click()
    await expect(page.getByRole('dialog')).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(page.getByRole('dialog')).toBeHidden()
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
    await captureScreenshot(page, testInfo, 'cm2-control-mensual-1440.png')
  })

  for (const width of [360, 375, 390, 430]) {
    test(`${width}px: panel sin desplazamiento horizontal`, async ({ page }, testInfo) => {
      await page.setViewportSize({ width, height: width === 360 ? 800 : width === 375 ? 812 : width === 390 ? 844 : 932 })
      await signIn(page)
      await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
      await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Administración' }).click()
      await page.getByRole('button', { name: /Control mensual Preparar la revisión/ }).click()
      await expect(page.getByRole('heading', { name: 'Control mensual' })).toBeVisible()
      await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
      await captureScreenshot(page, testInfo, `cm2-control-mensual-${width}.png`)
    })
  }
})

