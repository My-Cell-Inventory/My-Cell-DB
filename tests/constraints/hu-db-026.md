# HU-26 · Dañados e historial de postventa

El contrato verifica una salida de stock de una unidad, pérdida histórica de 100, aviso al Dueño, rechazo de vendedor nulo o de otro local, y consultas de cambios, garantías y dañados por local y fecha. El historial conserva vendedores desactivados.

La fecha del dañado se registra por separado del instante de escritura. La fecha de postventa se calcula en hora de Colombia. La observación admite NULL. FastAPI debe validar permisos, vendedor activo y saldo, y coordinar el registro de costo, salida y aviso en una transacción. La autorización y la prueba de saldo insuficiente quedan pendientes de integración.

El rollback retira las vistas, restaura las restricciones de inventario y retira las referencias antes de eliminar la tabla. Para datos operativos se requiere una recuperación acordada.

## Evidencia de ejecución

En Docker Compose pasaron validate, aplicación, rollback, reaplicación y los 26 contratos SQL. La segunda actualización ejecutó 0 changesets.
