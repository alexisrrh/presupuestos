# PRITECA Gestión — principios UX/UI globales

Estado: **directriz obligatoria de diseño; auditoría inicial completada; mejoras pendientes de priorización**.

## Principio rector

> **PRITECA prepara automáticamente el trabajo; cada usuario únicamente revisa, corrige excepciones y confirma lo necesario.**

Este principio aplica a trabajadores, expedientes, fichajes, jornadas, incidencias, documentos, control mensual, presupuestos, licitaciones, obras e iteraciones futuras.

## Reglas permanentes

1. Mobile First, responsive y usable con pulgar, teclado y lector de pantalla.
2. Apariencia tecnológica, limpia y coherente con la identidad PRITECA.
3. Tarjetas, calendarios, paneles inteligentes, drawers y acciones contextuales antes que formularios extensos.
4. Reutilización automática de información ya persistida; no pedir de nuevo datos disponibles.
5. Priorización de excepciones, tareas pendientes y acciones importantes.
6. Una acción principal clara por pantalla.
7. Revelación progresiva de detalles avanzados.
8. Asistentes breves para operaciones complejas.
9. Estados de carga, vacío, error, éxito y confirmación comprensibles.
10. Menús, rutas y acciones filtrados por autorización real, sin confiar en el ocultamiento visual.
11. Contraste, foco visible, teclado, etiquetas accesibles y controles táctiles adecuados.
12. Animaciones discretas y funcionales; sin decoración que distraiga.
13. Nunca mostrar estadísticas, datos o estados ficticios en una pantalla conectada a persistencia.
14. Operaciones sensibles con confirmación, motivo cuando corresponda, auditoría y trazabilidad.
15. Reducir pasos no puede debilitar RLS, precisión, integridad ni requisitos legales.

## Criterio de aceptación común

Antes de aprobar una pantalla se debe comprobar con datos ficticios reales del entorno E2E:

- que el recorrido habitual sea comprensible sin instrucciones externas;
- que la plataforma prepare automáticamente el contexto disponible;
- que las excepciones sean visibles y priorizadas;
- que el usuario solo vea acciones autorizadas y pertinentes al estado;
- que la interfaz funcione a 360, 390 y escritorio sin desplazamiento horizontal;
- que carga, vacío, error, confirmación, foco y teclado sean verificables;
- que una operación rechazada no genere un estado de éxito ficticio;
- que las operaciones sensibles conserven auditoría y revisión.

## Auditoría UX/UI inicial — estado actual

La auditoría es estática y no modifica funcionamiento. Las conclusiones visuales definitivas requieren repetir las capturas E2E tras cada cambio.

### P0 — revisar antes de la siguiente pantalla laboral

| Área | Observación | Mejora propuesta | Riesgo |
| --- | --- | --- | --- |
| Jornadas administrativas | `WorkSessions.jsx` combina filtros de fechas/estado, buscador, calendario, lista, detalle y corrección en una misma vista | Mantener resumen automático al seleccionar periodo; mover filtros secundarios a revelación progresiva y priorizar trabajadores/incidencias que requieren revisión | Cambiar consultas o estados sin alterar RPC/RLS |
| Correcciones | El drawer contiene varios campos y operaciones posibles | Mostrar solo la operación válida para el estado, con valores anteriores/propuestos y motivo contextual | Perder revisión optimista o auditoría |
| Control mensual futuro | No existe todavía | Diseñar primero el contrato agregado por trabajador con origen, bloqueos y estado; luego construir la UI | Inventar estimaciones o pedir datos duplicados |

### P1 — mejoras de experiencia

| Área | Observación | Mejora propuesta |
| --- | --- | --- |
| Documentos | La subida administrativa concentra trabajador, categoría, nombre, archivo y publicación en un formulario | Convertir en flujo contextual desde el trabajador seleccionado; dejar opciones avanzadas bajo revelación progresiva |
| Informes | Consulta basada en trabajador/desde/hasta requiere varios controles antes de ver el resultado | Recordar periodo autorizado, proponer el mes actual y mostrar primero KPIs; mantener filtros avanzados opcionales |
| Presupuestos | `Dashboard`/`NewBudget` conservan formularios de negocio extensos | Auditar por pasos y defaults derivados de datos existentes sin alterar el contrato presupuestario |
| Navegación | Existen navegación administrativa y navegación personal distintas; debe evitarse duplicación según rol | Validar cada ruta con empleado, owner y admin; mostrar solo el módulo permitido y una acción principal |

### P2 — consistencia y accesibilidad

- Unificar estados de carga, vacío, error y confirmación entre trabajadores, fichajes, jornadas, documentos e informes.
- Revisar nombres accesibles, foco al abrir/cerrar drawers, Escape, restauración de foco y orden de tabulación.
- Revisar tamaños táctiles mínimos, safe areas y contraste en 360/390 px.
- Evitar textos técnicos (`open`, `voided`, nombres RPC) en superficies de usuario.
- Confirmar que las capturas no presenten botones de presupuestos dentro del área de fichaje.
- Mantener el logo y la jerarquía visual sin aumentar densidad ni ocultar estados importantes.

## Orden recomendado

1. Definir contratos de datos agregados y estados antes de cambiar componentes.
2. Resolver P0 en Jornadas y Control mensual.
3. Aplicar patrones reutilizables de tarjetas, estados, drawers y confirmaciones.
4. Simplificar Documentos e Informes sin tocar permisos ni RPC.
5. Auditar Presupuestos por separado para conservar su funcionalidad.
6. Repetir E2E visual y accesibilidad en cada módulo afectado.

No se implementa ninguna de estas mejoras en esta auditoría.
