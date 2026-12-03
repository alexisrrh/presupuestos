import { test, expect } from '@playwright/test'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const targetUserId = '22222222-2222-2222-2222-222222222222'

test('administrador corrige una cuenta vinculada con revisión y auditoría', async ({ page }) => {
  await page.goto('/')
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.getByRole('button', { name: 'Inicio' }).first()).toBeVisible()
  await page.getByRole('button', { name: 'Trabajadores' }).click()
  const workerRow = page.getByRole('row').filter({ hasText: 'E2E-BASE' })
  await workerRow.getByRole('button', { name: /Detalle de/ }).click()
  await page.locator('section[aria-label="Detalle del trabajador"]').getByRole('button', { name: 'Corregir cuenta vinculada' }).click()
  await expect(page.getByRole('heading', { name: 'Corregir cuenta vinculada' })).toBeVisible()
  await expect(page.getByText('Sin cuenta vinculada')).toBeVisible()
  await page.getByLabel('Cuenta de destino (UUID)').fill(targetUserId)
  await page.getByRole('button', { name: 'Comprobar cuenta' }).click()
  await expect(page.getByText(/Organización activa · admin/)).toBeVisible()
  await page.getByLabel('Motivo').fill('Corrección de vinculación de identidad E2E')
  page.once('dialog', (dialog) => dialog.accept())
  await page.getByRole('button', { name: 'Confirmar vinculación' }).click()
  await expect(page.getByText(/Cuenta vinculada correctamente/)).toBeVisible()
  await workerRow.getByRole('button', { name: /Detalle de/ }).click()
  await page.locator('section[aria-label="Detalle del trabajador"]').getByRole('button', { name: 'Corregir cuenta vinculada' }).click()
  await expect(page.getByText(targetUserId)).toBeVisible()
})
