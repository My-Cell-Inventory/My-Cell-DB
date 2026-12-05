# HU-27 · Reportes, stock valorizado y mínimos

El reporte de ventas usa una fila por línea vigente y admite filtros por local, producto e instantes del intervalo semiabierto. La prueba cubre el inicio y el final del día colombiano, dos locales y dos productos. Los importes y costos se basan en la instantánea de la línea.

El reporte de inventario reutiliza el saldo y costo promedio de la vista operativa, incluye productos activos con saldo registrado y conserva la valoración nula cuando falta costo. Saldo 3, mínimo 5 y costo 100 producen valor 300 y stock bajo. El saldo igual al mínimo queda fuera de la alerta. El contrato simula guardar una alerta para el Dueño usando el catálogo existente.

FastAPI debe validar permisos RF-8, rechazar rangos inválidos y excluir Encargados del reporte interno. El momento y la deduplicación de las alertas, el correo y la medición de RNF-4 quedan pendientes. El rollback retira las dos vistas.

## Evidencia de ejecución

En Docker Compose pasaron validación, aplicación, rollback, reaplicación y los 27 contratos SQL. La segunda actualización dejó la base al día.
