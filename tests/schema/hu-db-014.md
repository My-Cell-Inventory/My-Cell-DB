# HU-DB-014 · Consulta de inventario operativo

La vista inventory.operating_inventory se filtra por store_id y devuelve producto, saldo neto, costo promedio y valoración. Incluye productos con movimientos, incluso si llegan a saldo cero. Un costo ausente deja el saldo visible y el costo y la valoración en NULL. La vista reutiliza stock_balances y calcula la valoración con el costo del mismo local.

La vista y su rollback forman parte de los SQL 004 de vistas de inventory. La consolidación cambia el checksum del changeset de vistas de HU-12. Una base que ya lo aplicó requiere una transición para incorporar la vista y reconciliar su historial. El índice por local y producto queda como candidato hasta medir el plan con un volumen representativo.

La prueba espera saldo 7 y valor 700 en A, saldo 15 y valor 3000 en B y costo nulo para un producto sin costo. Para representar salidas futuras suspende una restricción solo dentro de la transacción del fixture y la restaura al revertirla. La restricción de acceso para el Encargado se verificará en la integración con FastAPI.

En Docker Compose pasaron las pruebas SQL de HU-01 a HU-14. Liquibase validó, revirtió y reaplicó los cambios. El siguiente update ejecutó cero changesets.
