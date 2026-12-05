# HU-30 · Cierre físico y recordatorio semestral

Un cierre exige fecha, autor, monto y sentido coherentes. Monto cero usa none, y un monto positivo usa charge o credit. El ajuste, cuando se acuerde aplicarlo, admite una salida o entrada por línea de conteo. La vista de resultados ofrece monto, sentido y observación, con el alcance por local por aplicar en FastAPI. El comparativo con faltantes valora unidades al costo histórico de la línea y mantiene separado el monto manual.

La fecha base se toma del local. Un conteo cerrado posterior cambia el ancla a su fecha de conteo. Se suman seis meses calendario y PostgreSQL ajusta al último día de un mes más corto. Sin fecha base no se programa el aviso. La clave por local y vencimiento permite deduplicar recordatorios con ON CONFLICT. La prueba verifica fin de mes, cambio de ancla e idempotencia.

El contrato simula cierre y ajustes en una transacción y verifica que un ajuste inválido revierte el cierre completo. FastAPI debe autorizar y bloquear el cierre, resolver movimientos posteriores, registrar bitácora y gestionar el planificador y los destinatarios. Se propone avisar al vencimiento, con correo pendiente de su propia integración. Para datos operativos se requiere una recuperación acordada antes de revertir.

## Evidencia de ejecución

En Docker Compose pasaron validación, aplicación, rollback, reaplicación y los 30 contratos SQL. La segunda actualización ejecutó 0 changesets.
