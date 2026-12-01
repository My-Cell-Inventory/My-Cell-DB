# HU-DB-007 · Alta y asignación inicial de Encargado

Rama `hu-07-develop`, desde `develop`. Contrato PostgreSQL para RF-1.4, RN-1.2 y RN-1.10. Reutiliza `identity.users`, `identity.user_roles`, `identity.notice_acceptances` y `stores.stores`.

- `identity.users.manager_store_id` es un valor derivado. Los triggers lo sincronizan con el local, el estado de la cuenta y el rol vigente. Una asignación nueva requiere un local activo. Una desactivación del usuario libera el cupo. La desactivación del local conserva la referencia histórica, como en HU-06.
- El índice único parcial `users_one_active_manager_per_store` garantiza que solo se confirme un Encargado activo por local, incluso bajo concurrencia.
- La evidencia de aceptación se inserta en la misma transacción de alta. La prueba comprueba su persistencia junto con el rol y la asignación. La validación del aviso y los criterios de integración quedan para el flujo que ejecuta el alta.
- Los changesets de `04_alter`, `09_triggers` y `10_indexes` conservan los checksums publicados. Sus rollbacks retiran el índice, los triggers y por último la columna derivada. Si existen Encargados incompatibles con la unicidad o sin local, se deben corregir los datos antes de aplicar la migración.

| Caso | Resultado |
| --- | --- |
| Alta con local, rol y aceptación | La vista de HU-06 devuelve al Encargado y la evidencia conserva el registrador y la versión. |
| Local inexistente o ausente | PostgreSQL rechaza la referencia inválida o el alta del Encargado sin local. |
| Dos altas simultáneas | Solo una transacción confirma. La otra falla por el índice único y su cuenta se revierte. |
| Desactivación del Encargado | El cupo se libera y queda disponible para otra asignación. |

La prueba `tests/constraints/hu-db-007.sql` usa fixtures transaccionales. `bash tests/concurrency/hu-db-007.sh` usa dos conexiones y debe ejecutarse en una base desechable con las migraciones aplicadas. Database CI corre ambas pruebas.

## Evidencia de ejecución

Con PostgreSQL 16 y Liquibase 5.0.2 en Docker Compose pasaron `validate`, `update-testing-rollback` y las pruebas SQL de HU-01 a HU-07. El siguiente `update` aplicó cero changesets. La prueba independiente de concurrencia confirmó una sola cuenta después de dos altas al mismo local.
