import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const employee = { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' }

for (const viewport of [
  { width: 360, height: 800 },
  { width: 375, height: 812 },
  { width: 390, height: 844 },
  { width: 430, height: 932 },
  { width: 1440, height: 900 },
]) {
  test(`CM-3: owner ve la estimación en ${viewport.width}px`, async ({ page }, testInfo) => {
  await page.setViewportSize(viewport)
  await page.goto('/')
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  if (viewport.width <= 430) {
    await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
    await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Administración' }).click()
    await page.getByRole('button', { name: /Control mensual Preparar la revisión/ }).click()
  } else {
    await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Control mensual' }).click()
  }
  await page.getByLabel('Mes del control').fill('2027-01')
  await expect(page.getByRole('button', { name: 'Ver detalle' }).first()).toBeVisible()
  await page.getByRole('button', { name: 'Ver detalle' }).first().click()
  await expect(page.getByRole('dialog')).toContainText('BORRADOR INTERNO — NO ES UNA NÓMINA')
  await expect(page.getByRole('dialog')).toContainText('1800.00 EUR')
  await expect(page.getByRole('dialog')).not.toContainText('Estimación no disponible')
  await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
  await captureScreenshot(page, testInfo, `cm3-salary-estimate-${viewport.width}.png`)
  })
}

test('CM-3: employee no recibe importes ni acceso administrativo', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto('/')
  await page.getByLabel('Correo').fill(employee.email)
  await page.getByLabel('Contraseña').fill(employee.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.getByText('Mi fichaje', { exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Control mensual' })).toHaveCount(0)
  await page.goto('/monthly-control')
  await expect(page.getByText('Mi fichaje', { exact: true })).toBeVisible()
  await expect(page.getByText('BORRADOR INTERNO — NO ES UNA NÓMINA')).toHaveCount(0)
})
