# HU-DB-012 · Cargas manuales y libro de inventario

La rama `hu-012-develop` parte de `develop`. Los SQL `004` crean proveedores, cargas, líneas y movimientos en `inventory`, con claves foráneas separadas, vistas, índices y rollbacks. Las cuatro tablas incluyen los seis campos de auditoría. Los cambios se agregan al changelog sin editar SQL de migraciones anteriores.

El proveedor se identifica con la misma normalización que el nombre de producto. Una carga manual exige proveedor y local. El índice parcial impide repetir el número de documento activo de un proveedor. Para documentos sin número, `inventory.stock_receipt_totals` permite buscar coincidencias activas por proveedor, fecha y total sin prohibir su registro. Si se confirma la coincidencia, la advertencia corresponde al flujo de registro.

El total se deriva de cantidad por costo unitario. El saldo se deriva de los movimientos por producto y local. En esta etapa se habilita el movimiento positivo de una carga manual, asociado a su línea y local. Los orígenes de ventas, posventa, dañados y conteos quedan bloqueados hasta que se incorporen sus claves foráneas. La fecha del documento se conserva como referencia y la prueba registra el movimiento con la fecha de la carga.

La prueba SQL confirma 10 unidades a 100 y otras 10 a 200, saldo 20 y promedio 150. Verifica también el rechazo de un proveedor duplicado por normalización, un documento activo repetido, cantidad o costo cero, dos orígenes y un origen futuro. Al fallar una línea se revierte la cabecera dentro de la misma transacción.

El fixture calcula el costo de referencia con dos entradas y sin salidas. La confirmación operativa, el bloqueo por producto y local, la actualización del promedio sobre existencias y el registro de bitácora quedan para la integración de la transacción.

## Evidencia de ejecución

En PostgreSQL 16 con Docker Compose y Liquibase 5.0.2 pasaron la validación, el rollback y la reaplicación. El siguiente update aplicó cero changesets. Pasaron las pruebas SQL de HU-01 a HU-12.
