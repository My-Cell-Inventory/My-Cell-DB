# HU-DB-018 · Registro transaccional de ventas

Los SQL 005 crean medios de pago, ventas, líneas y movimientos de caja. El consecutivo es global y puede presentar huecos al revertir una operación. Los medios iniciales son efectivo y transferencia. Las líneas conservan precio, costo y vencimiento de garantía. Las relaciones verifican el local del vendedor y vinculan el kardex con la venta y su línea. Caja admite como máximo un origen y reserva postventa para HU-23.

La prueba usa una base desechable y conexiones independientes mediante dblink. Con stock 5, una venta de 2 a 90 con costo 100 dejó stock 3, ingreso 180 y alerta de venta bajo costo. La fecha de garantía se calculó sobre el día en America/Bogota. Un vendedor de otro local se rechazó.

Una conexión nueva comprobó, tras cada error inyectado en cabecera, línea, kardex y caja, que la venta no dejó filas y que stock y caja conservaron su estado. Dos conexiones compitieron por la última unidad. Solo una venta confirmó y el saldo quedó en cero.

El fixture bloquea la fila de costo por producto y local antes de revalidar existencias. FastAPI deberá compartir el mismo contrato de bloqueo con las demás operaciones de stock, ordenar las claves para ventas de varios productos y controlar la autorización y los datos visibles. El fixture implementa la transacción de prueba y la integración en FastAPI queda pendiente.

En PostgreSQL con Docker Compose pasaron las pruebas SQL de HU-01 a HU-18, el rollback y la reaplicación. El siguiente update ejecutó cero cambios. La reversión del esquema se probó en una base desechable. Para una base operativa con ventas se requiere una recuperación que preserve datos.
