# HU-DB-021 · Anulación de venta

La migración amplía el changelog de ALTER con un UUID nuevo. Conserva los changesets aplicados y las tablas existentes. Las claves compuestas de la HU-18 vinculan cada devolución con la línea original y el local.

| Caso | Resultado esperado en PostgreSQL |
| --- | --- |
| Anulación de una venta de dos unidades por 100 | Quedan el recibo y sus instantáneas, el autor, la fecha y el motivo. El saldo vuelve a 5 y la caja neta de la venta queda en 0. |
| Campos de anulación incompletos | Se rechaza la actualización. |
| Egreso inválido después de registrar la devolución | La venta permanece activa, el saldo sigue en 3 y se revierten ambas compensaciones. |
| Reintento | La actualización condicional afecta cero filas y los índices rechazan compensaciones duplicadas. |

La prueba automatizada simula la transacción de la aplicación con fixtures y revierte sus datos al terminar. Quedan para FastAPI la autorización, el bloqueo de saldos en orden estable, el cálculo de compensaciones desde los registros originales y la escritura de bitácora dentro de la misma transacción. La política de postventa, caja cerrada y costo de reincorporación queda pendiente de definición. Esta entrega conserva el costo histórico y no recalcula el costo promedio.

El rollback de la migración se verifica en una base de pruebas. Si hay devoluciones operativas, la restricción anterior impide el rollback y la transacción conserva los datos. En ese caso corresponde una corrección hacia adelante o una restauración acordada.

## Evidencia de ejecución

Docker Compose, PostgreSQL 16 y Liquibase 5.0.2. Validación, aplicación, reversión y reaplicación exitosas. La segunda ejecución aplicó 0 changesets. La prueba SQL terminó con BEGIN, DO y ROLLBACK sin errores.
