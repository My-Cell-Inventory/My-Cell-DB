# HU-29 · Kardex y conteo físico

El Kardex reutiliza el libro de inventario. El saldo acumulado conserva los movimientos anteriores al inicio de un filtro de fechas. Las páginas usan el cursor compuesto (recorded_at, movement_id) y los filtros de local y producto. El contrato verifica dos páginas, movimientos con la misma hora, una entrada, una venta, su compensación y un local ajeno al filtro.

El conteo guarda una instantánea de cantidad y costo. La prueba verifica faltante 2 con conteo 8 y sobrante 2 con conteo 12, ambos contra saldo 10. PostgreSQL rechaza conteos negativos, productos inexistentes y líneas duplicadas. Las referencias del Kardex enlazan con el local y la línea de conteo.

El cierre habilitará los movimientos de ajuste físico. Quedan pendientes la captura transaccional de la instantánea, el tratamiento de ventas entre conteo y cierre y la navegación en FastAPI. El rollback retira el índice, la vista y las referencias antes de retirar las tablas.

## Evidencia de ejecución

En Docker Compose pasaron validación, aplicación, rollback, reaplicación y los 29 contratos SQL. La segunda actualización ejecutó 0 changesets.
