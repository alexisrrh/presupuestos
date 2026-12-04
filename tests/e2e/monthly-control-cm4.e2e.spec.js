import { expect, test } from '@playwright/test'
import { readFile } from 'node:fs/promises'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const admin = { email: 'admin.e2e@example.test', password: 'E2e-Admin-Password-2026!' }
const employee = { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' }

async function openMonthlyControl(page, user) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(user.email)
  await page.getByLabel('Contraseña').fill(user.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  if ((page.viewportSize()?.width || 0) <= 430) {
    await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
    await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Administración' }).click()
    await page.getByRole('button', { name: /Control mensual Preparar la revisión/ }).click()
  } else {
    await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Control mensual' }).click()
  }
  await page.getByLabel('Mes del control').fill('2027-01')
  await page.getByRole('button', { name: 'Actualizar' }).click()
  await expect(page.getByText('2027-01', { exact: true })).toBeVisible()
  await expect(page.getByRole('button', { name: 'Exportar' })).toBeVisible()
  await page.getByRole('button', { name: 'Exportar' }).click()
  await expect(page.getByRole('dialog', { name: /Exportar 2027-01/i })).toBeVisible()
}

test('CM-4: owner descarga CSV autorizado con datos y advertencias', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await openMonthlyControl(page, owner)
  await expect(page.getByRole('dialog')).toContainText('BORRADOR INTERNO — NO ES UNA NÓMINA')
  const downloadPromise = page.waitForEvent('download')
  await page.getByRole('button', { name: 'Descargar CSV' }).click()
  const download = await downloadPromise
  expect(download.suggestedFilename()).toBe('control-mensual-2027-01.csv')
  const content = await readFile(await download.path(), 'utf8')
  expect(content.charCodeAt(0)).toBe(0xFEFF)
  expect(content).toContain('Periodo')
  expect(content).toContain(';')
  expect(content).toContain('1800.00 EUR')
  expect(content).toContain('Base Trabajador')
})

test('CM-4: owner descarga PDF administrativo rotulado', async ({ page }) => {
  await page.setViewportSize({ width: 1440, height: 900 })
  await openMonthlyControl(page, owner)
  const downloadPromise = page.waitForEvent('download')
  await page.getByRole('button', { name: 'Descargar PDF' }).click()
  const download = await downloadPromise
  expect(download.suggestedFilename()).toBe('control-mensual-2027-01.pdf')
  const content = await readFile(await download.path())
  expect(content.subarray(0, 5).toString()).toBe('%PDF-')
  expect(content.length).toBeGreaterThan(1000)
  const pdfText = content.toString('latin1')
  expect(pdfText).toContain('Resumen de Control mensual')
  expect(pdfText).toContain('2027-01')
  expect(pdfText).toContain('BORRADOR INTERNO')
})

test('CM-4: admin sin capacidad salarial no recibe importes', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await openMonthlyControl(page, admin)
  const dialog = page.getByRole('dialog')
  await expect(dialog).toContainText('Se exportarán')
  await expect(dialog).not.toContainText('1800.00')
  const downloadPromise = page.waitForEvent('download')
  await page.getByRole('button', { name: 'Descargar CSV' }).click()
  const download = await downloadPromise
  const content = await readFile(await download.path(), 'utf8')
  expect(content).not.toContain('1800.00')
  expect(content).toContain('Estimación no disponible')
})

test('CM-4: employee no tiene exportación administrativa', async ({ page }) => {
  await page.goto('/')
  await page.getByLabel('Correo').fill(employee.email)
  await page.getByLabel('Contraseña').fill(employee.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.getByRole('button', { name: 'Control mensual' })).toHaveCount(0)
  await page.goto('/monthly-control')
  await expect(page.getByRole('button', { name: 'Exportar' })).toHaveCount(0)
})

test('CM-5: un periodo sin trabajadores no ofrece descarga', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto('/')
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
  await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Administración' }).click()
  await page.getByRole('button', { name: /Control mensual Preparar la revisión/ }).click()
  await page.getByLabel('Mes del control').fill('2028-02')
  await page.getByRole('button', { name: 'Actualizar' }).click()
  await expect(page.getByText('Aún no hay borradores para este mes')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Exportar' })).toBeDisabled()
})
