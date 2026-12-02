# PRITECA Gestión — manifiesto de release integral

Fecha: 02-12-2026 (Europe/Madrid)

## Referencia

- Rama local: `codex/release-integral-20261202`
- Commit: `7c8e885e3c50eb21cf2b44aa49fb2a6a022e401e`
- Producción vigente: `2f6e03c2f136af75f805722292e39ce9959ba4f7`
- Última migración confirmada en remoto: `20261124100000_phase_2e_time_reports`

## Contenido incluido

La release contiene el código versionable, migraciones y pruebas de:

- trabajadores, aprovisionamiento seguro y fichaje;
- jornadas, correcciones, incidencias, calendario y alertas;
- Control mensual CM-1 a CM-4;
- expedientes/documentos laborales 3A.1–3A.2;
- licitaciones LIC-1;
- obras OBR-1 y documentación de obra DOC-OBR-1A–1C;
- navegación administrativa, experiencia móvil y componentes de detalle.

El inventario exacto de migraciones está en `supabase/migrations/`. Hay 29
migraciones posteriores a la última migración remota confirmada, comenzando
por `20261124123000_phase_2f_time_correction_requests.sql` y terminando en
`20261201140000_phase_doc_obr1c_private_storage.sql`. No se aplicó ninguna en
Supabase remoto.

## Verificación local

- `npm run test:run`: 223/223 PASS (32 archivos).
- `npm run lint`: PASS.
- `npm run build`: PASS; solo queda el aviso informativo de tamaño de chunk.
- `git diff --check`: PASS.
- El logo oficial está incluido en el bundle generado.

Las evidencias E2E históricas se conservan fuera del commit. No se repitió la
suite E2E integral en esta preparación porque `.env.local` apunta al host
gestionado de Supabase; ejecutarla sin sustituir esa configuración podría
escribir en producción.

## Exclusiones y seguridad

No forman parte del commit `.env.local`, `.local`, `.supabase-e2e`,
`test-results`, `evidence` ni `scripts` de runners. Las credenciales de las
pruebas E2E que permanecen en especificaciones son ficticias y de uso local;
no se incluyeron claves de Supabase, `service_role` ni valores de producción.

## Preview y producción

No se creó una preview nueva. La preview existente de Vercel
(`presupuestos-ia97axsps-alexisrrhs-projects.vercel.app`) corresponde a la rama
2G y al commit `edda055ebada8737e0cc471c18e4260b390bafd1`, por lo que no es una
preview de esta release.

Para crear una preview segura se necesita configurar explícitamente las
variables Preview con la URL y la clave pública de una instancia Supabase E2E
aislada que contenga las 29 migraciones pendientes, y ejecutar allí la suite
integral. Hasta entonces la release queda preparada para revisión, pero no
publicada ni apta para promoverse a producción.
