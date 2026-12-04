import { expect, test } from '@playwright/test'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }

async function signIn(page) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
}

test('owner crea, busca, edita y archiva un expediente', async ({ page }) => {
  const consoleErrors = []
  page.on('console', message => { if (message.type() === 'error') consoleErrors.push(message.text()) })
  await signIn(page)
  await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Licitaciones', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Licitaciones' })).toBeVisible()
  await page.getByRole('button', { name: 'Nuevo expediente' }).click()
  const title = `Expediente de navegador ficticio ${Date.now()}`
  await page.getByLabel('Identificador interno').fill(`LIC1-UI-${Date.now()}`)
  await page.getByLabel('Título').fill(title)
  await page.getByLabel('Órgano de contratación').fill('Organismo E2E')
  await page.getByRole('button', { name: 'Guardar expediente' }).click()
  await expect(page.getByText('Expediente guardado.')).toBeVisible()
  await page.getByRole('button', { name: /Cerrar detalle/ }).click()
  await expect(page.getByRole('article').filter({ hasText: title })).toBeVisible()
  await page.getByPlaceholder('Buscar por título o referencia').fill(title)
  const card = page.getByRole('article').filter({ hasText: title })
  await expect(card).toBeVisible()
  await card.getByRole('button', { name: /Ver detalle/ }).click()
  await page.getByLabel('Localidad').fill('Madrid')
  await page.getByRole('button', { name: 'Guardar expediente' }).click()
  await expect(page.getByText('Expediente guardado.')).toBeVisible()
  await page.getByRole('button', { name: /Pasar a Preparando oferta/ }).click()
  await expect(page.getByText('Estado actualizado.')).toBeVisible()
  await page.getByRole('button', { name: /Cerrar detalle/ }).click()
  await expect(page.getByRole('article').getByText('Preparando oferta')).toBeVisible()
  expect(consoleErrors).toEqual([])
})

test('navegación móvil muestra Licitaciones sin desbordamiento', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await signIn(page)
  await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Más' }).click()
  await page.locator('section[aria-label="Más secciones"]').getByRole('button', { name: 'Licitaciones' }).click()
  await expect(page.getByRole('heading', { name: 'Licitaciones' })).toBeVisible()
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBeTruthy()
})
