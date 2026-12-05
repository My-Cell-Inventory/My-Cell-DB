# HU-33 · Eliminación de productos y anulación de cargas

El listado reúne proveedor, documento, local, total histórico y estado. La anulación exige autor, fecha y motivo y habilita una compensación negativa por línea. La unicidad de documentos activos permite reutilizar una remisión anulada. Las referencias existentes conservan el producto aunque solo aparezca en las líneas de una carga anulada. Los productos sin referencias se pueden eliminar. Las referencias de historial de precios también bloquean la eliminación.

El contrato simula el ajuste transaccional y el costo recalculado sin modificar el costo histórico de venta. FastAPI debe bloquear la carga y los saldos, rechazar saldos negativos, ejecutar el replay contable, registrar bitácora y proteger la carrera con la primera entrada. Quedan por acordar el replay, el costo con saldo cero y si se permitirá anular el inventario inicial. El rollback conserva los changesets previos y debe probarse antes de usarlo con datos operativos.

## Evidencia de ejecución

En Docker Compose pasaron validación, reversión, reaplicación y los 33 contratos SQL. La segunda actualización ejecutó 0 changesets.
