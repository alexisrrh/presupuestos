# Candidato de publicación: solo fichaje

Base publicada comprobada: `fbff34bc27c1a984a518ca9b29406a7d21067ec3`. Este candidato no incluye cambios de Obras, Expedientes, Facturas, Licitaciones ni Presupuestos. No configura producción.

## Qué cambia

- Mi fichaje explica que basta fichar al entrar y al salir. Personal conserva un acceso claro, sin duplicar la acción. Los registros reales, su historial, las correcciones y el motor de fichaje de la base publicada se conservan.
- Control mensual distingue un mes no preparado, evita mostrar o exportar datos de otro mes durante la carga y ofrece recordatorios individuales con fechas de revisión.
- Solo se preparan borradores. La aplicación no envía correos ni verifica la propiedad de las direcciones. El operador revisa el destinatario. No se infieren faltas a partir de días sin planificación.
- Se retira el alta pública en la interfaz; se conservan DNI/NIE, recuperación de cuenta y el alta por Administración. El ajuste de altas públicas de Supabase Auth es independiente y debe verificarse por separado.
- La única migración nueva es `20261204174000_time_clock_reminder_preview.sql`. No reaplicar migraciones históricas cuyo registro remoto pueda tener otra marca de tiempo.

## Antes de autorizar un despliegue

1. Ejecutar el flujo integrado del candidato exacto con organización, usuarios y calendario sintéticos: acceso de trabajador y administrador, entrada/salida, doble pulsación, corrección, cierre mensual y descarga, borrador, ausencia y festivo. No usar datos de empleados reales.
2. Verificar de forma selectiva el RPC y sus dependencias en el catálogo, disponibilidad del entorno y respaldo reversible. Si se autoriza el cambio, aplicar únicamente la migración nueva antes del cliente que la invoca. Un rollback de Vercel no deshace migraciones.
3. En el piloto de PRITECA comprobar asignaciones efectivas: lunes a viernes de 08:00 a 17:00 con una hora de comida sin fichaje adicional. Diferenciar tiempo transcurrido de horas computables para nómina. Verificar festivos y mantener cualquier corrección asociada a la hora real. Validar solo lectura con sesiones autorizadas y no emitir recordatorios ni escribir fichajes ficticios en producción.
