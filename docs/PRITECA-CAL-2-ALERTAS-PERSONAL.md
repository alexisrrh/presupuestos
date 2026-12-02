# PRITECA Gestión — diseño de alertas de personal

Estado: CAL-2A implementada técnicamente en E2E local. La validación funcional,
laboral y jurídica de reglas de ausencia, festivos, tolerancias y retención
continúa pendiente. No se implementan scheduler, cron, correo ni comunicaciones
automáticas.

## Objetivo

Preparar alertas internas explicables cuando existan tres jornadas programadas
consecutivas sin fichaje. La plataforma debe presentar excepciones para que el
administrativo revise y confirme; nunca debe deducir una sanción, descuento,
ausencia injustificada o salario.

## Regla de tres jornadas

La unidad de cómputo es una jornada planificada resuelta por
`get_effective_labor_calendar` y `detect_labor_calendar_exceptions`, no tres
días naturales. Solo se cuentan fechas que:

1. tienen una asignación y regla vigente inequívoca;
2. han terminado todos sus segmentos en la zona IANA efectiva;
3. no tienen fichajes computables para ese día;
4. no están cubiertas por una ausencia aprobada, descanso o festivo configurado;
5. no tienen una solicitud pendiente o corrección pendiente que explique el
   hueco;
6. pertenecen a un contrato vigente.

Turnos partidos se evalúan como una fecha con todos sus segmentos. Los turnos
nocturnos conservan el instante real y `ends_next_day`; DST se revisa usando la
zona IANA. `unknown_planning` no entra en el contador.

## Exclusiones y falsos positivos

No generar alerta por una jornada futura/en curso, día sin planificación,
vacaciones o ausencia aprobada, solicitud pendiente, corrección pendiente,
contrato fuera de vigencia, descanso/festivo no validado o datos ambiguos por
DST. Una corrección aprobada posterior debe invalidar el cálculo anterior y
forzar nueva revisión, no duplicar la alerta.

## Arquitectura propuesta

- Lectura determinista de planificación y jornadas mediante RPC de solo lectura.
- Servicio de detección que devuelve hechos, fechas, fuentes y explicación.
- Tabla `labor_alerts` con auditoría append-only en `labor_alert_audit_log` y
  clave de idempotencia `(worker_id, alert_type, source_fingerprint)`.
- Estados: `candidate`, `pending_review`, `acknowledged`, `resolved`,
  `dismissed`, `superseded`.
- Toda transición registra actor, organización, motivo, revisión y fecha de
  servidor. La alerta no escribe `work_sessions`.
- El fingerprint de las fuentes permite invalidar una alerta cuando cambia la
  planificación, una jornada, una corrección o una ausencia.

## Seguridad y destinatarios

La organización y el trabajador se obtienen de PostgreSQL y `auth.uid()`.
Owner y administración con capacidad laboral pueden consultar y resolver
alertas de su organización. Un employee solo podría consultar una alerta propia
si se aprueba expresamente; no recibe el listado administrativo. Anon,
organizaciones ajenas y administradores sin capacidad quedan denegados por RLS.
No se incluyen datos salariales ni contenido documental innecesario.

## Canales y política

La primera entrega recomendada es una bandeja interna revisable. El correo se
deja para una fase posterior, con proveedor aprobado, consentimiento/opt-out,
horarios de envío, límites de frecuencia y registro de entrega. No se envían
comunicaciones disciplinarias automáticamente.

## Fases futuras

1. Aprobar reglas laborales, catálogo de festivos, responsables y retención.
2. ~~Implementar contrato SQL/RLS y auditoría append-only.~~ **Completado en
   CAL-2A** mediante `20261127200000_phase_cal2a_internal_labor_alerts.sql`.
3. ~~Implementar detección idempotente y pruebas de medianoche/DST.~~
   **Completado técnicamente en CAL-2A**; las reglas laborales siguen sujetas a
   validación.
4. Crear bandeja interna Mobile First y acciones de revisión/resolución.
5. Validar concurrencia distribuida, cambios adicionales de fingerprint y
   regresiones integradas.
6. Evaluar correo opt-in sin activarlo por defecto.

### CAL-2C — evaluación controlada

La evaluación interna por organización está implementada mediante
`evaluate_labor_alerts_for_organization` y se ejecuta únicamente bajo demanda
desde un proceso autorizado. No se activa ningún scheduler, cron ni canal
externo. La función reutiliza el motor CAL-2A, serializa la ventana evaluada y
mantiene la idempotencia y las revisiones administrativas.

### CAL-2D — estado de alcance

No existe una definición aprobada de CAL-2D en la hoja de ruta vigente. El
requisito documentado más cercano es `ALERT-01`: diseñar avisos internos y,
solo después, valorar correo programado con proveedor autorizado. Ese trabajo
requiere decidir consentimiento/opt-out, responsables, horario, límites de
reintento, retención y auditoría de entrega. Por tanto, no se implementan
scheduler, cron, colas, correo ni notificaciones en esta entrega.

## Decisiones pendientes

- Definición laboral de jornada programada y tolerancias.
- Fuente y mantenimiento de festivos por territorio.
- Tratamiento de turnos multi-centro y delegaciones.
- Destinatarios alternativos cuando el owner sea el trabajador afectado.
- Retención de alertas y datos de auditoría conforme a DOC-1.
- Proveedor de correo, consentimiento, horario y límites de reintento.
