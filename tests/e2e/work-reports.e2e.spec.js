import { expect, test } from '@playwright/test'
import { readFile } from 'node:fs/promises'
import { signInForTimeTracking } from './helpers/timeTrackingLogin.js'

test('admin filtra por trabajador y descarga un CSV sin códigos ni DNI/NIE', async ({ page }) => {
  await signInForTimeTracking(page, { email: 'admin.e2e@example.test', password: 'E2e-Admin-Password-2026!' }, 'admin')
  await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Informes', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Informes de tiempo' })).toBeVisible()
  const worker = page.getByRole('combobox', { name: 'Trabajador', exact: true })
  expect(await worker.selectOption({ label: 'Empleado E2E' })).toEqual(['aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2'])
  await page.getByLabel('Desde', { exact: true }).fill('2026-11-01')
  await page.getByLabel('Hasta', { exact: true }).fill('2026-11-30')
  await page.getByRole('button', { name: 'Consultar', exact: true }).click()
  await expect(page.getByRole('article').getByRole('heading', { name: 'Empleado E2E', exact: true }).first()).toBeVisible()
  await expect(page.getByRole('article').getByRole('heading', { name: 'Base Trabajador', exact: true })).toHaveCount(0)
  await expect(page.getByText('00000001R', { exact: false })).toHaveCount(0)
  const download = page.waitForEvent('download')
  await page.getByRole('button', { name: 'Exportar CSV' }).click()
  const file = await download
  expect(file.suggestedFilename()).toBe('informe-tiempo-2026-11-01-2026-11-30.csv')
  const csv = await readFile(await file.path(), 'utf8')
  expect(csv).toContain('"Trabajador";"Entrada (Europe/Madrid)"')
  expect(csv).toContain('"Empleado E2E"')
  expect(csv).toContain('2026-11-20')
  expect(csv).not.toMatch(/"Código"|00000001R|E2E-EMP|E2E-OWNER|Base Trabajador/)
})
