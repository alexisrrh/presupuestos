/* global Buffer */
import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const employee = { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' }

async function login(page, credentials) {
  await page.getByLabel('Correo').fill(credentials.email)
  await page.getByLabel('Contraseña').fill(credentials.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
}

test.describe('3A.2 documentos', () => {
  test('administra documentos y el empleado solo ve publicaciones propias', async ({ page }) => {
    const uploadedName = `Contrato visual E2E ${Date.now()}`
    await page.goto('/')
    await login(page, owner)
    await page.getByRole('button', { name: 'Documentos' }).first().click()
    await expect(page.getByRole('heading', { name: 'Documentos y expediente' })).toBeVisible()
    const workerSelect = page.locator('select').first()
    await expect(workerSelect).toBeVisible()
    await workerSelect.selectOption({ value: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' })

    await page.getByLabel('Nombre visible').fill(uploadedName)
    await page.getByLabel('Publicar para el trabajador si está autorizado').check()
    await page.getByLabel('Archivo').setInputFiles({ name: 'contrato.pdf', mimeType: 'application/pdf', buffer: Buffer.from('documento ficticio 3A2') })
    await page.getByRole('button', { name: 'Subir documento' }).click()
    await expect(page.getByText(uploadedName).first()).toBeVisible()
    await expect(page.getByText('Contrato · Publicado').first()).toBeVisible()
    console.log('doc-admin-uploaded')

    await expect(page.getByRole('button', { name: `Descargar ${uploadedName}` }).first()).toBeEnabled()
    await page.reload()
    console.log('doc-admin-reloaded')
    await page.getByRole('button', { name: 'Documentos' }).first().click()
    await page.locator('select').first().selectOption({ value: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' })
    await expect(page.getByText(uploadedName).first()).toBeVisible()
    console.log('doc-admin-persisted')

    const uploadedDocument = page.locator('article').filter({ hasText: uploadedName }).first()
    await expect(uploadedDocument).toBeVisible()
    await page.locator('article').filter({ hasText: uploadedName }).first().getByRole('button', { name: 'Archivar' }).click()
    await expect(page.locator('article').filter({ hasText: uploadedName }).first()).toContainText('Contrato · Archivado')
    console.log('doc-admin-archived')

    await page.getByLabel('Nombre visible').fill('Archivo demasiado grande')
    await page.getByLabel('Archivo').setInputFiles({ name: 'grande.pdf', mimeType: 'application/pdf', buffer: Buffer.alloc(10 * 1024 * 1024 + 1) })
    await page.getByRole('button', { name: 'Subir documento' }).click()
    await expect(page.getByRole('alert')).toContainText('no puede superar 10 MB')

    await page.getByRole('button', { name: 'Cerrar sesión' }).click()
    console.log('doc-admin-signed-out')
    await login(page, employee)
    console.log('doc-employee-signed-in')
    await expect(page.getByText('Mi fichaje')).toBeVisible()
    await page.getByRole('button', { name: 'Documentos', exact: true }).click()
    await expect(page.getByRole('heading', { name: 'Mis documentos' })).toBeVisible()
    await expect(page.getByText(uploadedName).first()).not.toBeVisible()
    await expect(page.getByRole('button', { name: `Descargar ${uploadedName}` }).first()).not.toBeVisible()
    await expect(page.getByRole('button', { name: /Trabajadores/ })).not.toBeVisible()
  })

  test('rechaza tipos no permitidos antes de escribir', async ({ page }) => {
    await page.goto('/')
    await login(page, owner)
    await page.getByRole('button', { name: 'Documentos' }).first().click()
    await page.locator('select').first().selectOption({ value: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' })
    await page.getByLabel('Nombre visible').fill('Archivo no permitido')
    await page.getByLabel('Archivo').setInputFiles({ name: 'script.exe', mimeType: 'application/octet-stream', buffer: Buffer.from('not allowed') })
    await page.getByRole('button', { name: 'Subir documento' }).click()
    await expect(page.getByRole('alert')).toContainText('Solo se admiten PDF, JPG o PNG')
  })

  test('capturas responsive de documentos', async ({ page }, testInfo) => {
    await page.goto('/')
    await login(page, owner)
    await page.getByRole('button', { name: 'Documentos' }).first().click()
    await expect(page.getByRole('heading', { name: 'Documentos y expediente' })).toBeVisible()
    for (const [width, height] of [[360, 800], [375, 812], [390, 844], [430, 932], [1440, 900]]) {
      await page.setViewportSize({ width, height })
      await captureScreenshot(page, testInfo, `phase3a2-documents-${width}x${height}.png`)
      expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width)
    }
  })
})
