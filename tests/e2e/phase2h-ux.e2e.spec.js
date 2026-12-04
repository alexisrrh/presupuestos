import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const users = {
  admin: { email: 'admin.e2e@example.test', password: 'E2e-Admin-Password-2026!' },
  employee: { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' },
}

async function signIn(page, user) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(user.email)
  await page.getByLabel('Contraseña').fill(user.password)
  const destination = page.locator('h1, h2').filter({ hasText: /Buenos días|Centro de operaciones|Fichaje|Presupuestos|Trabajadores|Jornadas|Control mensual|Licitaciones|Obras|Documentos/i }).first()
  for (let attempt = 0; attempt < 8; attempt += 1) {
    if (await destination.isVisible({ timeout: 250 }).catch(() => false)) break
    await page.getByRole('button', { name: 'Iniciar sesion' }).click().catch(() => {})
    await page.waitForTimeout(1_500)
  }
  await expect(destination).toBeVisible()
}

test('2H trabajador: inicio, fichaje abierto, historial, asistente y perfil', async ({ page }, testInfo) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await signIn(page, users.employee)
  await captureScreenshot(page, testInfo, 'phase2h-worker-home-390.png')
  await page.getByRole('button', { name: 'Registrar entrada' }).click()
  await expect(page.getByRole('button', { name: 'Registrar salida' })).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-worker-open-390.png')
  // Keep the fixture isolated for the following worker tests: this test
  // verifies the open state above, then closes the fictitious session.
  await page.getByRole('button', { name: 'Registrar salida' }).click()
  await expect(page.getByRole('button', { name: 'Registrar entrada' })).toBeVisible()
  await page.getByRole('button', { name: 'Jornadas', exact: true }).click()
  await captureScreenshot(page, testInfo, 'phase2h-worker-history-390.png')
  await page.getByRole('button', { name: 'Solicitar', exact: true }).last().click()
  await expect(page.getByText('Paso 1 de 4')).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-worker-wizard-390.png')
  await page.getByRole('button', { name: 'Perfil', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Perfil y seguridad' })).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-worker-profile-390.png')
  await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
})

test('2H trabajador móvil estrecho: asistente y navegación sin desbordamiento', async ({ page }, testInfo) => {
  await page.setViewportSize({ width: 360, height: 800 })
  await signIn(page, users.employee)
  await captureScreenshot(page, testInfo, 'phase2h-worker-home-360.png')
  await page.getByRole('button', { name: 'Solicitar', exact: true }).last().click()
  await expect(page.getByText('Paso 1 de 4')).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-worker-wizard-360.png')
  await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
})

test('2H administración: calendario, trabajador, día y detalle', async ({ page }, testInfo) => {
  await page.setViewportSize({ width: 1440, height: 900 })
  await signIn(page, users.admin)
  await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Jornadas', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Jornadas', exact: true })).toBeVisible()
  await expect(page.getByLabel('Leyenda del calendario')).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-admin-calendar-1440.png')
  const workerButtons = page.getByLabel('Lista de trabajadores').locator('button')
  if (await workerButtons.count()) {
    await workerButtons.first().click()
    const calendarDays = page.locator('[aria-labelledby="workers-calendar-title"] .grid.grid-cols-7 button')
    for (let index = 0; index < await calendarDays.count(); index += 1) {
      await calendarDays.nth(index).click()
      const currentPanel = page.getByText(/Jornadas del/).last().locator('..')
      if (await currentPanel.getByRole('button').count()) break
    }
    const dayEntries = page.getByText(/Jornadas del/).last()
    await expect(dayEntries).toBeVisible()
    const sessionButtons = dayEntries.locator('..').getByRole('button')
    await expect(sessionButtons.first()).toBeVisible()
    await sessionButtons.first().click()
    await expect(page.getByRole('heading', { name: 'Detalle de jornada' })).toBeVisible()
    await captureScreenshot(page, testInfo, 'phase2h-admin-detail-1440.png')
    await page.keyboard.press('Escape')
    await expect(page.getByRole('heading', { name: 'Detalle de jornada' })).toBeHidden()
    await sessionButtons.first().click()
    await page.getByRole('button', { name: 'Cerrar', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Detalle de jornada' })).toBeHidden()
  }
  await page.getByRole('button', { name: 'Incidencias' }).first().click()
  await expect(page.getByRole('heading', { name: 'Incidencias' })).toBeVisible()
  await page.getByRole('button', { name: 'Configuración' }).first().click()
  await expect(page.getByRole('heading', { name: 'Datos de empresa' })).toBeVisible()
  await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
})

test('2H administración móvil: calendario sin desbordamiento', async ({ page }, testInfo) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await signIn(page, users.admin)
  await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Personal' }).click()
  await page.getByRole('button', { name: /Jornadas Revisar tramos/ }).click()
  await expect(page.getByRole('heading', { name: 'Jornadas', exact: true })).toBeVisible()
  await captureScreenshot(page, testInfo, 'phase2h-admin-calendar-390.png')
  await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
})
