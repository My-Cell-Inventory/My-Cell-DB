# HU-DB-024 · Cambios y diferencia de caja

La migración habilita `exchange_return` como entrada y `exchange_delivery` como salida de inventario. Ambos movimientos apuntan al reclamo de la HU-23. Caja reutiliza importes positivos y distingue ingresos de egresos mediante el tipo de movimiento. Se reutiliza el tipo de alerta `exchange_approved`.

| Escenario de contrato | Resultado esperado |
| --- | --- |
| Reemplazo de 60 con precio original de 50 | Reingresa una unidad, sale el reemplazo, ingresa 10 a caja y queda un aviso al Dueño. |
| Reemplazo de 40 | Sale 10 de caja. |
| Reemplazo del mismo precio | El cambio y el aviso quedan registrados sin movimiento de caja. |
| Egreso o ingreso inválido después de modificar inventario, o reemplazo sin saldo | Sin consumo de unidades reclamables ni escrituras parciales. |

La prueba simula la transacción de FastAPI con datos de prueba. Toma como base el precio histórico de la línea y usa efectivo para verificar los ajustes. Quedan para FastAPI confirmar el medio de pago, validar y bloquear los saldos y la línea, calcular el ajuste y coordinar el aviso real. La devolución defectuosa corresponde a la HU-25.

El rollback restablece las restricciones previas. Con movimientos operativos de cambio, el rollback falla al validar esas restricciones y conserva los datos.

## Evidencia de ejecución

En Docker Compose pasaron la validación, la aplicación, el rollback, la reaplicación y las 24 pruebas SQL de contrato. La segunda actualización aplicó 0 changesets.
