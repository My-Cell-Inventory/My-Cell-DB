# HU-DB-025 · Garantías y reemplazos

La migración habilita `warranty_delivery` como salida vinculada a un reclamo. El defecto queda en `after_sales.claims`. El producto original conserva su salida de la venta y queda fuera del inventario disponible. Se reutiliza la notificación `warranty_registered`.

| Escenario de contrato | Resultado esperado |
| --- | --- |
| Garantía con reemplazo | Reclamo con descripción, salida de una unidad de reemplazo y aviso al Dueño. El saldo del original queda en 3 y el del reemplazo baja de 2 a 1. |
| Garantía sin reemplazo | Quedan el reclamo y el aviso, sin otra salida de inventario. |
| Salida de reemplazo inválida | PostgreSQL rechaza el movimiento y la transacción de prueba revierte el reclamo completo. |
| Caja | Las garantías probadas no generan movimientos de caja. |

La prueba simula la operación de FastAPI. Para el contrato se usa un reemplazo opcional de una unidad por unidad reclamada. Quedan para FastAPI validar vigencia, unidades reclamables, descripción y disponibilidad, coordinar la transacción y emitir la alerta. El negocio aún debe confirmar cantidades distintas entre la devolución y el reemplazo.

El rollback restablece los tipos de movimiento previos. Si existen salidas operativas de garantía, la restricción previa bloquea el rollback y conserva esos registros.

## Evidencia de ejecución

En Docker Compose pasaron la validación, la aplicación, el rollback, la reaplicación y las 25 pruebas SQL de contrato. La segunda actualización aplicó 0 changesets.
