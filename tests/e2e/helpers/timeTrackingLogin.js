import { expect } from '@playwright/test'

export async function signInForTimeTracking(page, user, role) {
  await page.goto('/')
  await page.getByLabel('Correo').fill(user.email)
  await page.getByLabel('Contraseña').fill(user.password)
  await page.getByRole('button', { name: 'Iniciar sesion', exact: true }).click()

  // Submit once, then wait for the real destination for this role.
  // Authentication can take longer than the default assertion timeout in Docker.
  const destination = role === 'employee'
    ? page.getByRole('heading', { name: 'Mi fichaje', exact: true })
    : page.getByRole('main').getByRole('heading', { level: 1, name: /^Buenos días\./ })
  await expect(destination).toBeVisible({ timeout: 15_000 })
}
