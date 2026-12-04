import { expect, test } from '@playwright/test'

const admin = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }

async function signIn(page) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(admin.email)
  await page.getByLabel('Contraseña').fill(admin.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
  await expect(page.locator('h1, h2').filter({ hasText: /Buenos días|Centro de operaciones|Fichaje|Presupuestos|Trabajadores|Jornadas|Control mensual|Licitaciones|Obras|Documentos/i }).first()).toBeVisible()
}

test.describe('CAL-2B bandeja de alertas de personal', () => {
  test('admin consulta y revisa una alerta con historial', async ({ page }) => {
    await signIn(page)
    await page.getByRole('button', { name: 'Alertas de personal', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Alertas de personal' })).toBeVisible()
    await expect(page.getByRole('status')).toBeHidden()
    await expect(page.getByText('E2E-EMP')).toBeVisible({ timeout: 15000 })
    await page.locator('button').filter({ hasText: 'E2E-EMP' }).click()
    await expect(page.getByRole('heading', { name: 'Empleado E2E' })).toBeVisible()
    await page.getByLabel('Observación administrativa obligatoria').fill('Revisión E2E ficticia')
    await page.getByRole('button', { name: 'Resolver' }).click()
    await expect(page.getByText('Resuelta', { exact: true })).toBeVisible()
  })

  for (const width of [360, 390, 430]) {
    test(`${width}px: bandeja sin desplazamiento horizontal`, async ({ page }) => {
      await page.setViewportSize({ width, height: 800 })
      await signIn(page)
      await page.getByRole('button', { name: 'Más' }).click()
      await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Administración' }).click()
      await page.getByRole('button', { name: /Alertas de personal Excepciones detectadas/ }).click()
      await expect(page.getByRole('heading', { name: 'Alertas de personal' })).toBeVisible()
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true)
    })
  }
})
