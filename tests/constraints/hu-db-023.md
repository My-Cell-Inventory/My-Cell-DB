# HU-DB-023 · Búsqueda de recibo y postventa

`after_sales.claims` guarda cambios y garantías. La clave compuesta vincula el producto devuelto con su línea de venta. El producto entregado es opcional y, cuando se informa, debe existir. El autor es obligatorio. Los cambios y garantías consumen unidades del mismo saldo reclamable.

| Caso de PostgreSQL | Resultado esperado |
| --- | --- |
| Venta de tres unidades con una garantía registrada | Quedan dos unidades reclamables y se recuperan la fecha de venta y el vencimiento de la línea. |
| Producto existente que no pertenece al recibo | La clave compuesta rechaza el reclamo. |
| Cantidad cero | La restricción de cantidad rechaza el reclamo. |
| Egreso con origen de postventa | Se admite la referencia válida y se rechaza un reclamo inexistente. |
| Movimientos de inventario | La FK queda instalada. Los tipos y signos de movimiento de posventa se habilitan con las reglas de cambios y garantías. |

FastAPI queda a cargo de buscar por recibo dentro del local autorizado y devolver únicamente producto, fecha y vigencia. En la misma transacción debe bloquear la línea antes de sumar ambos tipos de reclamo. La validación del vencimiento, los reclamos concurrentes, el tratamiento de garantía de cero días y las ventas anuladas quedan pendientes de integración y definición donde corresponda.

El rollback retira las referencias antes de retirar la tabla. Si hay egresos de postventa, la restauración de la restricción anterior impide el rollback. Para datos operativos se requiere una corrección hacia adelante o una restauración acordada.

## Evidencia de ejecución

En Docker Compose con PostgreSQL 16 y Liquibase 5.0.2 pasaron la validación, la aplicación, la reversión y la reaplicación. La segunda actualización ejecutó 0 changesets. Pasaron las 23 pruebas SQL de contrato, incluida la de la HU-23.
