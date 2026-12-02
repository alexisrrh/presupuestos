# PRITECA Gestión — DOC-1: política de conservación y protección documental

Estado: **DISEÑO COMPLETADO — PENDIENTE DE VALIDACIÓN JURÍDICA Y APROBACIÓN OPERATIVA**
Fecha de consulta normativa: **27-11-2026 (Europe/Madrid)**
Alcance: análisis local del repositorio y del entorno E2E. No se han modificado bases de datos, Storage, RLS, migraciones ni procesos de eliminación.

## 1. Criterios de la política

La conservación se determina por finalidad, obligación aplicable, fecha de inicio del cómputo y existencia de una excepción (reclamación, inspección, procedimiento judicial o requerimiento administrativo). Archivar no equivale a suprimir ni a bloquear legalmente un dato.

La plataforma no debe eliminar por el mero hecho de archivar o desactivar a un trabajador. La eliminación física o anonimización solo podrá ejecutarse tras una decisión documentada, validación jurídica, comprobación de excepciones y una copia protegida verificable.

El RGPD exige limitar el plazo de conservación y revisar periódicamente los datos (art. 5.1.e), sin perjuicio de conservarlos durante más tiempo cuando exista una obligación legal o una reclamación. La LOPDGDD exige bloquear los datos cuando proceda su rectificación o supresión y reservarlos exclusivamente para jueces, tribunales, Ministerio Fiscal o Administraciones competentes durante el plazo de responsabilidad (art. 32).

## 2. Inventario técnico local

| Categoría | Almacenamiento observado | Finalidad | Acceso previsto |
|---|---|---|---|
| Organización y membresías | `public.organizations`, `public.organization_members` | Aislamiento y capacidades | Miembros autorizados de la organización; RLS |
| Trabajadores | `public.workers`, auditoría de trabajadores | Identidad laboral y estado | Owner/admin autorizado; empleado, solo su ficha mínima |
| Contratos y expediente | `public.worker_employment_records`, `public.worker_employment_audit_log` | Vigencia contractual y trazabilidad | Owner y capacidades laborales |
| Documentos laborales | `public.worker_documents`, `storage.objects` en buckets privados | Contratos, certificados y documentos laborales | Capacidades documentales; empleado, solo documentos propios publicados |
| Nóminas/recibos | `worker_documents.category` salarial y capacidades salariales | Consulta restringida de recibos | Capacidad salarial; empleado, solo recibos propios publicados |
| Jornadas | `public.work_sessions`, `public.work_session_audit_log` | Registro diario de inicio/fin | Trabajador propio y administración autorizada |
| Correcciones/incidencias | `public.work_session_correction_requests` y sus auditorías | Solicitud y resolución | Trabajador propio; owner/admin de la organización |
| Control mensual | `public.monthly_control_drafts`, ajustes y auditoría | Borrador interno y revisión | Capacidades laborales/salariales según el dato |
| Referencias salariales | `public.worker_salary_references` y auditoría | Estimación orientativa | Solo capacidad salarial |
| Auditoría | Auditorías específicas por módulo | Evidencia de actor, motivo y revisión | Acceso mínimo de supervisión; nunca editable por la aplicación |
| Presupuestos | `public.budgets`, capítulos, partidas y auditorías según migraciones 2026 | Gestión de presupuestos | Miembros autorizados; separado del módulo laboral |
| Auth | `auth.users`, identidades, sesiones y tokens gestionados por GoTrue | Autenticación | GoTrue; no exponer credenciales ni secretos |
| Backups | Dumps PostgreSQL y archivo independiente de Storage según SEG-1 | Recuperación | Operadores autorizados, almacenamiento protegido |

Los nombres se han contrastado con las migraciones locales 1C–3A/CM y el procedimiento SEG-1. La disponibilidad exacta de cada tabla en un destino remoto no se presume.

## 3. Fundamentos normativos verificados

| Fuente oficial | Regla confirmada | Consecuencia para PRITECA |
|---|---|---|
| [Estatuto de los Trabajadores, art. 34.9](https://www.boe.es/buscar/act.php?id=BOE-A-2015-11430&p=20261118&tn=0) | El registro diario incluye inicio y fin; la empresa conserva los registros **cuatro años** y los mantiene a disposición de trabajadores, representantes e ITSS. | Retención mínima de registros de jornada desde el cierre/fecha que determine el asesor laboral; no borrar por baja del trabajador. |
| [RGPD, Reglamento (UE) 2016/679, arts. 5, 17 y 32](https://eur-lex.europa.eu/legal-content/ES/ALL/?uri=CELEX:32016R0679) | Limitación del plazo de conservación, derecho de supresión con excepciones y seguridad adecuada. | Tabla de plazos por finalidad, revisión periódica, minimización, cifrado/controles y excepciones documentadas. |
| [LOPDGDD, art. 32](https://www.boe.es/eli/es/lo/2018/12/05/3) | Bloqueo cuando proceda rectificar o suprimir; acceso solo para responsabilidades legales; destrucción al terminar el plazo. | Estado de bloqueo separado de archivo; RLS/funciones deben impedir uso ordinario del dato bloqueado. |
| [Código de Comercio, art. 30](https://www.boe.es/buscar/act.php?id=BOE-A-1885-6627) | Libros, correspondencia, documentación y justificantes empresariales: seis años desde el último asiento, salvo norma especial. | Aplicable a documentación contable/mercantil y presupuestos cuando encajen en esa obligación; confirmar alcance con asesoría. |
| [Ley General Tributaria 58/2003, arts. 66–67](https://www.boe.es/buscar/doc.php?id=BOE-A-2003-23186) | Derechos tributarios principales prescriben a los cuatro años, con reglas de cómputo e interrupción. | No convertir automáticamente “cuatro años” en plazo universal de todos los documentos fiscales; clasificar por impuesto y obligación. |
| [Ley 31/1995 de Prevención de Riesgos Laborales, art. 23](https://www.boe.es/eli/es/l/1995/11/08/31) | Obliga a elaborar y conservar documentación preventiva a disposición de la autoridad laboral; los periodos concretos dependen del documento y normativa aplicable. | Mantener expedientes preventivos y certificados con plazo específico pendiente de revisión PRL; no fijar un plazo único. |

**No confirmado en esta fase:** un plazo único para contratos, nóminas/recibos, certificados formativos, vigilancia de la salud, accidentes/enfermedades profesionales, obras, documentación de Seguridad Social o cada impuesto. Debe validarlo asesoría laboral, fiscal, mercantil y de PRL.

## 4. Matriz de conservación propuesta

Los plazos con “por determinar” no son valores por defecto y no autorizan eliminación.

| Categoría | Base/finalidad | Inicio del cómputo | Plazo de diseño | Responsable | Archivo/bloqueo | Eliminación |
|---|---|---|---|---|---|---|
| Registro diario de jornada | Obligación laboral, ET 34.9 | Cierre del periodo o fecha fijada por asesoría | **4 años confirmados** | Responsable laboral | Archivo inmutable; bloqueo si hay reclamación/supresión | Solo tras 4 años y revisión de excepciones |
| Correcciones, incidencias y auditoría de jornada | Evidencia de integridad y defensa | Resolución/cierre de la incidencia | No fijar sin revisión; al menos cubrir el periodo del registro | Responsable laboral/compliance | Inmutables, con acceso restringido | Solo con plazo y expediente de bloqueo aprobados |
| Contratos y anexos | Ejecución/obligación laboral | Fin de vigencia o relación, según documento | Por determinar por asesoría | RR. HH. | Versiones inmutables; bloqueo legal separado | No automático; supresión/anonimización autorizada |
| Nóminas y recibos | Obligaciones laboral/fiscal/mercantil | Devengo, cierre fiscal o fin de obligación | Por tipo de documento; no asumir 4/6 años universal | Responsable salarial/fiscal | Bucket privado, capacidad salarial | Solo tras plazo específico y excepciones |
| Certificados/formación/PRL | Cumplimiento preventivo/formativo | Caducidad o fin de relación, según certificado | Por determinar | Responsable PRL/RR. HH. | Archivo y revisión de vigencia | Según norma/contrato y sin afectar evidencia requerida |
| Documentos bloqueados | Art. 32 LOPDGDD | Fecha de bloqueo | Hasta fin del plazo de responsabilidad aplicable | DPO/compliance | Sin tratamiento ordinario; acceso excepcional trazado | Destrucción segura al vencer el bloqueo |
| Borradores CM y ajustes | Control interno, no nómina oficial | Cierre/revisión del periodo | Por determinar; conservar trazabilidad mientras sirva a la finalidad | Administración laboral/salarial | Versionado y fingerprint | No borrar si sustenta un informe o auditoría |
| Presupuestos y justificantes | Actividad mercantil/contable | Último asiento o cierre del documento | **6 años cuando aplique art. 30 CCom** | Responsable financiero | Archivo separado de laboral | Validar norma especial antes de eliminar |
| Backups | Recuperación y continuidad | Fecha de copia | Según política operativa aprobada | Operaciones | Cifrados, hash y acceso restringido | Rotación solo tras comprobar bloqueos/retención |

## 5. Estados operativos

1. **Vigente:** uso ordinario permitido para la finalidad y rol autorizado.
2. **Archivado:** fuera del flujo operativo; no implica supresión ni bloqueo legal.
3. **Pendiente de revisión:** falta clasificar, completar metadatos o resolver una excepción.
4. **Bloqueado:** reservado, sin visualización ni uso ordinario; solo acceso excepcional legal y auditado.
5. **Candidato a eliminación:** ha vencido el plazo propuesto, pero requiere revisión jurídica, reclamaciones, backups y aprobación dual.
6. **Eliminado/anonimizado:** solo después de una orden aprobada, evidencia de ejecución y comprobación de referencias/exports/backups.

La baja o archivo de un trabajador solo cambia su disponibilidad operativa. No dispara por sí sola el borrado de contrato, jornada, auditoría o documentos.

## 6. Preservación, versiones e integridad

- No sobrescribir contratos ni documentos: cada versión conserva `created_at`, actor, motivo, hash y referencia lógica.
- Mantener `worker_documents` y `storage.objects` privados; las rutas no son autorización.
- Generar URLs firmadas solo tras autorización de servidor, con duración limitada; no registrarlas en auditoría.
- Registrar operaciones sensibles (subida, publicación, archivo, bloqueo y descarga cuando exista mecanismo fiable) sin contenido ni secretos.
- No permitir UPDATE/DELETE directo de fichajes, auditorías ni documentos bloqueados desde roles de aplicación.
- Usar revisión optimista y registrar conflictos sin reintentos que sobrescriban datos.
- Para auditoría, conservar actor, organización, trabajador, operación, motivo, revisión y fecha de servidor; limitar exposición de datos personales.

## 7. Backups y restauraciones (relación con SEG-1)

SEG-1 demostró localmente que PostgreSQL/Auth y Storage pueden restaurarse en volúmenes nuevos, y que los 13 archivos ficticios se recuperan funcionalmente creando buckets/objetos por la API oficial. El dump PostgreSQL no contiene los bytes binarios de Storage; el `tar` crudo no debe considerarse suficiente para una recuperación funcional.

Ante un bloqueo o supresión:

1. Registrar la decisión, alcance, fecha de bloqueo y referencias afectadas.
2. Marcar el estado lógico en el sistema sin destruir historia.
3. Verificar cada backup: hashes, metadatos, referencias y estado de bloqueo.
4. Restaurar siempre en un entorno temporal; nunca sobre el origen.
5. Ejecutar una conciliación post-restauración que compare documentos bloqueados/suprimidos con el inventario legal actual.
6. Impedir que una restauración reactive automáticamente un documento bloqueado; aplicar una lista de exclusión o estado de bloqueo después de restaurar y antes de exponer Storage.
7. Registrar el resultado y destruir el entorno temporal conforme a la política aprobada.

No se modificaron los scripts SEG-1 en DOC-1.

## 8. Seguridad y capacidades

- Owner y admin laboral: solo expedientes/documentos laborales de su organización y según capacidad.
- Admin salarial: documentos salariales solo con capacidad específica; un admin general no hereda este acceso.
- Employee: únicamente documentos propios publicados y jornadas propias.
- Anon/externos/otra organización: denegado.
- Bloqueados: sin acceso ordinario incluso para administradores; solo procedimiento excepcional legal.
- Storage: buckets privados, RLS y autorización server-side; nunca URLs públicas ni `service_role` en React.

## 9. Riesgos y decisiones pendientes

1. Validar jurídicamente cada plazo de contratos, nóminas, PRL, Seguridad Social, fiscales y obras.
2. Designar responsable de conservación, DPO/compliance y aprobador de destrucción.
3. Definir qué se entiende por “cierre” del registro y del periodo salarial.
4. Aprobar bloqueo, cadena de custodia, exportación probatoria y acceso excepcional.
5. Definir cifrado, ubicación y retención de backups del destino real.
6. Determinar si las auditorías se conservan durante el plazo del dato fuente o uno propio.
7. Confirmar requisitos de Sage 200 y de inspección antes de exportar datos.

## 10. Plan posterior (sin ejecutar en DOC-1)

- **DOC-2:** aprobación jurídica de matriz y responsables.
- **DOC-3:** modelo técnico de estados/retención/bloqueo, sin eliminación.
- **DOC-4:** UI administrativa de revisión y excepciones, solo lectura/acciones no destructivas.
- **DOC-5:** pruebas E2E de aislamiento, bloqueo y restauración conciliada.
- **DOC-6:** propuesta separada para eliminación/anonimización, únicamente tras aprobación legal.

## Estado

**DOC-1: DISEÑO COMPLETADO, PENDIENTE DE VALIDACIÓN JURÍDICA.** No se han creado migraciones, políticas, pantallas ni automatizaciones destructivas.
\n