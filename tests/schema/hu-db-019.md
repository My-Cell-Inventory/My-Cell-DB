# HU-DB-019 · Ventas y caja del día

El SQL 005 de vistas crea sales.daily_sale_details y sales.daily_cash_summary. Ambas permiten filtrar por store_id y business_date. La fecha se calcula en America/Bogota aunque la sesión use UTC. El detalle excluye ventas anuladas y filas eliminadas lógicamente y muestra producto, cantidad, precio y subtotal sin costo ni margen.

El resumen muestra ingresos, egresos y neto por local, fecha y medio de pago a partir de los movimientos vigentes. Una anulación de venta solo cambia la caja cuando se registra el movimiento correspondiente. Los medios sin movimientos no generan fila.

En PostgreSQL con Docker Compose, la prueba verificó ambos límites de medianoche, exclusión de otro local y de una venta anulada, y netos de 70 en efectivo y 200 en transferencia. Liquibase completó el rollback y reaplicó el changelog. El segundo update ejecutó cero cambios. El rollback retira ambas vistas.

La autorización por local y día queda para FastAPI. HU-20 incorpora la diferencia de cierre. Los índices candidatos quedan por evaluar con datos representativos.
