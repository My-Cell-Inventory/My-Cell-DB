# HU-DB-003 · Registro compartido de bitácora

Rama `hu-03-develop`, creada desde `develop`. Alcance de PostgreSQL para RF-9.7, RN-1.10 y RN-9.4.

| Archivo | Responsabilidad |
| --- | --- |
| `01_ddl/03_tables/008_create_audit_tables.sql` | Crea `audit.action_types` y `audit.audit_log` con los seis campos de auditoría del proyecto. |
| `01_ddl/04_alter/008_create_foreignkeys_audit.sql` | Vincula cada entrada con el usuario actor y el tipo de acción. |
| `02_dml/00_inserts/008_seed_audit_action_types.sql` | Registra códigos iniciales para cuentas, delegación de módulos y aceptación del aviso. |

Cada SQL está registrado en el `0000changelog.yaml` de su carpeta y tiene su inversa en `05_rollbacks`. El orden de reversión retira las semillas, las claves foráneas y las tablas. Las acciones de otros módulos se incorporan con sus HU. `store_id` admite nulos y su clave foránea se agregará en HU-DB-006.

## Contrato de registro

Cada operación auditada escribe el cambio y su entrada de bitácora en la misma transacción. La entrada incluye el usuario actor, código de acción, fecha, un detalle de negocio y el local cuando aplica. El detalle debe omitir contraseñas, hashes, códigos de verificación y otros secretos. La prueba cubre el contrato de PostgreSQL. El registro desde el servicio queda para la integración.

| Escenario | Verificación |
| --- | --- |
| Actualizar un usuario | La entrada contiene actor, acción, fecha y detalle. Se prueban registros con y sin local. |
| Tipo de acción o usuario inexistente | PostgreSQL rechaza cada inserción por su clave foránea. |
| Fallo después de escribir la entrada | PostgreSQL revierte el cambio y su registro de éxito dentro de la misma subtransacción. |

Para ejecutar la prueba en una base desechable con las migraciones aplicadas, usa PowerShell desde la raíz del repositorio.

```powershell
Get-Content -Raw tests/constraints/hu-db-003.sql | docker compose exec -T postgres sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

## Evidencia de ejecución

En una base temporal de PostgreSQL 16 con Docker Compose y Liquibase 5.0.2, pasaron `validate` y `update-testing-rollback`. El siguiente `update` aplicó cero changesets. Pasaron las pruebas de contrato de HU-01, HU-02 y HU-03.
