# HU-DB-020 · Retiros y cierre diario de caja

La tabla sales.cash_closures tiene un cierre por local y fecha. La vista sales.cash_closure_history calcula difference al consultar, como counted_amount menos expected_amount. Las referencias al local y al autor se declaran en el SQL 005 de claves foráneas de ventas.

El retiro se registra como egreso positivo sin venta ni posventa y con un medio existente. El fixture usa efectivo. Se eligió un único cierre agregado por local y día y la prueba calcula el esperado sumando el neto de sus medios. La política de movimientos posteriores o concurrentes con el cierre queda para la integración. FastAPI coordinará la transacción de caja y la alerta.

En PostgreSQL con Docker Compose se comprobó que el ingreso de 120 y retiro de 20 producen un esperado de 100. Con un conteo de 90 se obtiene una diferencia de -10. La prueba escribe una alerta con dos destinatarios dentro de la misma transacción, rechaza el cierre duplicado y el medio de retiro inexistente. Liquibase aplicó, revirtió y reaplicó el changelog. El siguiente update ejecutó cero cambios.

La consolidación en los SQL 005 de ventas modifica los checksums de tablas y claves foráneas. Una base que ya aplicó esos changesets requiere una transición para incorporar la tabla y conservar los datos. Las pruebas se ejecutaron en una base desechable.
