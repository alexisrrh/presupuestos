import { test, expect } from '@playwright/test'

const owner = {
  email: 'owner.e2e@example.test',
  password: 'E2e-Owner-Password-2026!',
}

async function signIn(page) {
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.getByRole('button', { name: 'Inicio' }).first()).toBeVisible()
}

async function exerciseOwnerWorker(page) {
  page.on('dialog', async (dialog) => { await dialog.accept() })
  const mobileClock = page.getByLabel('Fichar')
  if (await mobileClock.isVisible().catch(() => false)) await mobileClock.click()
  else await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Mi fichaje' }).click()
  await expect(page.getByRole('heading', { name: 'Fichaje' })).toBeVisible()
  await expect(page.getByText('Owner Trabajador')).toBeVisible()

  const clockButton = page.getByRole('button', { name: /Registrar entrada|Registrar salida/ })
  const existingOpen = page.getByRole('button', { name: 'Registrar salida' })
  if (await existingOpen.isVisible().catch(() => false)) {
    await existingOpen.click()
    await expect(page.getByRole('button', { name: 'Registrar entrada' })).toBeVisible()
  }
  await expect(clockButton).toHaveText('Registrar entrada')
  await clockButton.click()
  await expect(page.getByRole('button', { name: 'Registrar salida' })).toBeVisible({ timeout: 15_000 })
  await page.getByRole('button', { name: 'Registrar salida' }).click()
  await expect(page.getByRole('button', { name: 'Registrar entrada' })).toBeVisible()
  await expect(page.getByText('Finalizada').first()).toBeVisible()
}

test.describe('owner vinculado como trabajador', () => {
  test('conserva administración, ficha, persistencia e historial en escritorio', async ({ page }) => {
    await page.setViewportSize({ width: 1440, height: 900 })
    await page.goto('/')
    await signIn(page)
    await expect(page.getByRole('button', { name: 'Trabajadores' })).toBeVisible()
    await exerciseOwnerWorker(page)
    await page.getByRole('button', { name: 'Cerrar sesión' }).first().click()
    await signIn(page)
    await expect(page.getByRole('button', { name: 'Trabajadores' })).toBeVisible()
    await page.getByRole('button', { name: 'Mi fichaje' }).click()
    await expect(page.getByText('Owner Trabajador')).toBeVisible()
    await expect(page.getByText('Finalizada').first()).toBeVisible()
  })

  test('permite fichar desde la navegación móvil sin perder el panel owner', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 })
    await page.goto('/')
    await signIn(page)
    await expect(page.getByRole('button', { name: 'Inicio' }).first()).toBeVisible()
    await exerciseOwnerWorker(page)
    await expect(page.locator('body')).not.toHaveCSS('overflow-x', 'scroll')
  })
})
