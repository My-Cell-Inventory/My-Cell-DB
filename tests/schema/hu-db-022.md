# HU-DB-022 · Historial de ventas y cierres

`sales.sale_history` devuelve una fila por recibo. Su importe se calcula a partir de las líneas vigentes y conserva la instantánea de precio de la venta. Los recibos anulados se identifican como `voided`. Para calcular ventas vigentes se filtra por `active`.

`sales.cash_closure_history` devuelve una fila por cierre vigente y reutiliza la diferencia calculada en la HU-20. Los totales de ventas y cierres se consultan por separado para evitar que una venta con varias líneas multiplique importes de cierre.

El contrato de fechas incluye ambos días en hora de Colombia. Para ventas se compara `sold_at` con el intervalo semiabierto entre el inicio del primer día y el inicio del día posterior al último. Para cierres se filtra la fecha de negocio directamente. Para paginar, el consumidor debe ordenar de forma estable por fecha e identificador. La política de tamaño de página, el rechazo de rangos invertidos y el permiso de consulta exclusiva del Dueño se verifican en FastAPI.

| Caso | Resultado esperado |
| --- | --- |
| Ventas vigentes del local A en dos días | 2 recibos, total 150. Un recibo con dos líneas aparece una sola vez. |
| Ventas anuladas, borrado lógico y límites | La anulada conserva su importe de 75 y queda fuera del total vigente. Se excluyen filas borradas, del otro local o fuera del intervalo. |
| Cierres del local A en los mismos días | 2 cierres, esperado 150, contado 145 y diferencia acumulada de -5. |

La migración agrega las dos vistas al changelog de vistas con un UUID propio y revierte únicamente esos objetos. Se reutilizan la clave de las líneas por venta y la unicidad de cierre por local y fecha. No se encontró un índice por fecha de venta de la HU-19 en develop, por lo que queda por medir si hace falta uno con datos representativos.

## Evidencia de ejecución

En Docker Compose con PostgreSQL 16 y Liquibase 5.0.2 pasaron la validación, la aplicación, la reversión y la reaplicación. La segunda actualización ejecutó 0 changesets. Pasaron las 22 pruebas SQL de contrato, incluida la de la HU-22.
