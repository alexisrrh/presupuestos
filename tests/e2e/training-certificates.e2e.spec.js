/* global Buffer */
import { expect, test } from '@playwright/test'
import { captureScreenshot } from './helpers/capture.js'

const owner = { email: 'owner.e2e@example.test', password: 'E2e-Owner-Password-2026!' }
const employee = { email: 'employee.e2e@example.test', password: 'E2e-Employee-Password-2026!' }

async function login(page, credentials) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(credentials.email)
  await page.getByLabel('Contraseña').fill(credentials.password)
  await page.getByRole('button', { name: 'Iniciar sesion' }).click()
}

test('formación: empleado sube y owner revisa un certificado', async ({ page }, testInfo) => {
  const course = `Curso E2E ${Date.now()}`
  await login(page, employee)
  await page.getByRole('button', { name: 'Documentos', exact: true }).click()
  await expect(page.getByRole('heading', { name: 'Mis documentos' })).toBeVisible()
  await captureScreenshot(page, testInfo, 'training-certificates-employee.png')
  await page.getByLabel('Nombre visible').fill(course)
  await page.getByLabel('Nombre del curso').fill('Prevención ficticia')
  await page.getByLabel('Centro formador').fill('Centro E2E')
  await page.getByLabel('Fecha').fill('2026-12-01')
  await page.getByLabel('Duración (horas)').fill('8')
  await page.getByLabel('Archivo').setInputFiles({ name: 'certificado.pdf', mimeType: 'application/pdf', buffer: Buffer.from('certificado ficticio') })
  await page.getByRole('button', { name: 'Subir certificado' }).click()
  await expect(page.getByText(course)).toBeVisible()
  await expect(page.getByText(/Pendiente de revisión/).first()).toBeVisible()
  await page.getByRole('button', { name: 'Cerrar sesión' }).click()
  const adminPage = await page.context().newPage()
  await login(adminPage, owner)
  await adminPage.getByRole('button', { name: 'Documentos' }).first().click()
  await adminPage.locator('select').first().selectOption({ value: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2' })
  const certificate = adminPage.locator('article').filter({ hasText: course }).first()
  await expect(certificate).toBeVisible()
  await adminPage.waitForTimeout(750)
  adminPage.once('dialog', dialog => dialog.accept('Revisión E2E autorizada'))
  await adminPage.locator('article').filter({ hasText: course }).first().getByRole('button', { name: 'Validar' }).click()
  await expect(certificate.getByText(/Validado/)).toBeVisible()
  await expect(certificate.getByRole('button', { name: `Descargar ${course}` })).toBeEnabled()
  await captureScreenshot(adminPage, testInfo, 'training-certificates-admin-reviewed.png')
})
