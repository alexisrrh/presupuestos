import { expect, test } from '@playwright/test'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const employee = { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' }

async function login(page, credentials) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(credentials.email)
  await page.getByLabel('Contraseña').fill(credentials.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
}

test.describe('OBR-1 obras', () => {
  test('owner crea, busca, edita y cambia el estado de una obra adjudicada', async ({ page }) => {
    const name = `Obra visual E2E ${Date.now()}`
    await login(page, owner)
    await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Obras', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Obras', exact: true })).toBeVisible()
    await page.getByRole('button', { name: 'Nueva obra' }).click()
    await page.getByLabel('Licitación adjudicada').selectOption({ label: 'LIC-OBR-E2E — Licitación adjudicada E2E' })
    await page.getByLabel('Identificador interno').fill(`OBR-${Date.now()}`)
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByLabel('Nombre de obra').fill(name)
    await page.getByLabel('Localidad').fill('Madrid')
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByRole('button', { name: 'Confirmar y guardar obra' }).click()
    await expect(page.getByRole('heading', { name, exact: true })).toBeVisible()
    await page.getByRole('button', { name: 'Cerrar detalle de obra' }).click()
    await page.getByLabel('Buscar obras').fill(name)
    await expect(page.getByRole('heading', { name, exact: true })).toBeVisible()
    await page.getByRole('button', { name: 'Ver detalle' }).click()
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByLabel('Lugar de ejecución').fill('Lugar ficticio E2E')
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByRole('button', { name: 'Continuar' }).click()
    await page.getByRole('button', { name: 'Confirmar y guardar obra' }).click()
    await expect(page.getByText('Obra guardada correctamente.')).toBeVisible()
    page.once('dialog', dialog => dialog.accept())
    await page.getByRole('button', { name: /Pasar a Planificación/ }).click()
    await expect(page.getByRole('article').getByText('Planificación')).toBeVisible()
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
  })

  test('employee no ve el módulo administrativo de obras', async ({ page }) => {
    await login(page, employee)
    await expect(page.getByRole('button', { name: 'Obras' })).not.toBeVisible()
    await expect(page.getByText('Mi fichaje')).toBeVisible()
  })

  test('móvil no desborda la vista de obras', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 })
    await login(page, owner)
    await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
    await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Obras' }).click()
    await expect(page.getByRole('heading', { name: 'Obras', exact: true })).toBeVisible()
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
  })
})
