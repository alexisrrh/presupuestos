import { expect, test } from '@playwright/test'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const bytes = value => globalThis.Buffer.from(value)

async function login(page) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(owner.email)
  await page.getByLabel('Contraseña').fill(owner.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
}

test.describe('DOC-OBR-1D documentos de obra', () => {
  test('owner abre una obra, sube, versiona y descarga un documento real', async ({ page }) => {
    await login(page)
    await page.getByRole('navigation', { name: 'Navegacion principal' }).getByRole('button', { name: 'Obras' }).click()
    await page.getByRole('button', { name: 'Nueva obra' }).click()
    await page.getByLabel('Licitación adjudicada').selectOption({ label: 'LIC-OBR-E2E — Licitación adjudicada E2E' })
    await page.getByLabel('Identificador interno').fill(`DOC-OBR-${Date.now()}`)
    await page.getByLabel('Nombre de obra').fill('Obra documental UI E2E')
    await page.getByRole('button', { name: 'Guardar obra' }).click()
    await expect(page.getByRole('heading', { name: 'Documentos de la obra' })).toBeVisible()
    await page.getByLabel('Título').fill('Proyecto técnico UI')
    await page.locator('input[name="work-document-file"]').setInputFiles({ name: 'proyecto-ui.pdf', mimeType: 'application/pdf', buffer: bytes('%PDF-UI-E2E') })
    await page.getByRole('button', { name: 'Subir documento' }).click()
    await expect(page.getByText('proyecto-ui.pdf')).toBeVisible({ timeout: 10000 })
    await expect(page.getByText('Versión 1')).toBeVisible()
    const versionInput = page.getByText('Nueva versión').locator('..').locator('input[type="file"]')
    await versionInput.setInputFiles({ name: 'proyecto-ui-v2.pdf', mimeType: 'application/pdf', buffer: bytes('%PDF-UI-E2E-V2') })
    await expect(page.getByText('Versión 2')).toBeVisible({ timeout: 10000 })
    const popupPromise = page.waitForEvent('popup')
    await page.getByRole('button', { name: 'Descargar' }).first().click()
    const popup = await popupPromise
    await popup.waitForLoadState('domcontentloaded').catch(() => {})
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
  })

  test('la vista móvil mantiene el expediente sin desbordamiento', async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 })
    await login(page)
    await page.getByRole('navigation', { name: 'Navegacion móvil' }).getByRole('button', { name: 'Obras' }).click()
    await expect(page.getByRole('heading', { name: 'Obras' })).toBeVisible()
    await expect(page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).resolves.toBe(true)
  })
})
