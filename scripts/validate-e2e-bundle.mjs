import { readdir, readFile } from 'node:fs/promises'
import { join, resolve } from 'node:path'

const expectedUrl = process.env.VITE_SUPABASE_URL
const expectedKey = process.env.VITE_SUPABASE_PUBLISHABLE_KEY
if (expectedUrl !== 'http://kong:8000') throw new Error('E2E requiere VITE_SUPABASE_URL=http://kong:8000.')
if (!expectedKey || expectedKey.includes('supabase.co')) throw new Error('E2E requiere una clave pública local.')

const dist = resolve(process.env.DIST_DIR || 'dist/assets')
const files = (await readdir(dist)).filter((file) => file.endsWith('.js') || file.endsWith('.html'))
const bundle = (await Promise.all(files.map((file) => readFile(join(dist, file), 'utf8')))).join('\n')
if (!bundle.includes(expectedUrl)) throw new Error('El bundle E2E no contiene la URL interna de Kong.')
if (/https:\/\/[a-z0-9-]+\.supabase\.co/i.test(bundle)) throw new Error('El bundle E2E contiene una URL Supabase gestionada.')
if (bundle.includes('service_role') || bundle.includes('SUPABASE_SECRET_KEY')) throw new Error('El bundle E2E contiene una credencial privilegiada.')
console.log('e2e-bundle: local-only OK')

