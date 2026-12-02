# HU-DB-002 · Roles, permisos y módulos

La rama `hu-02-develop` parte de `develop` con HU-DB-001 integrada. Las ocho tablas de `identity` se agrupan en `03_tables/001_create_identity_tables.sql`. Sus claves foráneas, función de permisos, disparadores e índice tienen SQL y rollback propios en `04_alter`, `07_functions`, `09_triggers` y `10_indexes`. Cada carpeta usa `0000changelog.yaml`. Los catálogos y las asignaciones iniciales se registran en `02_dml/00_inserts/0000changelog.yaml`. Cada changeset tiene UUID propio y rollback separado.

- `owner` y `manager` son los dos roles. `user_roles.is_principal` distingue al Dueño Principal. PostgreSQL impide duplicar el rol de una cuenta, asignar un segundo Principal y desactivar al Principal.
- Se cargan los módulos RF-1 a RF-9 y permisos de operación. `identity.has_permission` comprueba el rol, el módulo otorgado al Dueño secundario y las bajas lógicas. RF-4 requiere una asignación explícita para un Dueño secundario. La función comprueba permisos por módulo. El filtro por local se incorpora cuando exista el modelo de locales.
- Todas las tablas de negocio incorporadas hasta HU-02 tienen `created_at`, `created_by`, `updated_at`, `updated_by`, `deleted_by` y `deleted_at`. Los campos de actualización y baja los llena la operación que modifica la fila. En `identity.users`, `created_by_user_id` conserva la referencia de HU-01 y `created_by` identifica al actor como texto. `user_modules.granted_by` conserva el vínculo con el usuario que otorgó el módulo.

## Historial de migración

La consolidación cambia el contenido del changeset de tablas de HU-01. Una base que ya lo ejecutó conserva el checksum anterior y Liquibase detiene la actualización. La estructura consolidada se aplica directamente a una base nueva. Para conservar datos de una instalación anterior, prepara una migración de transición antes de actualizar.

## Aprovisionar al Dueño Principal

Aplica las migraciones con Liquibase. Después, configura en el proceso local `MYCELL_PRINCIPAL_DOCUMENT`, `MYCELL_PRINCIPAL_FIRST_NAMES`, `MYCELL_PRINCIPAL_LAST_NAMES`, `MYCELL_PRINCIPAL_EMAIL` y `MYCELL_PRINCIPAL_PASSWORD_HASH`. El último valor es un hash ya generado. Conserva estos valores fuera del repositorio.

Desde PowerShell, con PostgreSQL en Docker Compose:

```powershell
Get-Content -Raw scripts/provision_principal.sql | docker compose exec -T -e MYCELL_PRINCIPAL_DOCUMENT -e MYCELL_PRINCIPAL_FIRST_NAMES -e MYCELL_PRINCIPAL_LAST_NAMES -e MYCELL_PRINCIPAL_EMAIL -e MYCELL_PRINCIPAL_PASSWORD_HASH postgres sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

El script crea la cuenta y su rol en una transacción. Repetir la instalación con el mismo documento conserva el registro existente. Un documento distinto se rechaza si ya hay un Dueño Principal.

## Prueba de contrato

Ejecuta en una base desechable con las migraciones aplicadas y antes de aprovisionar una cuenta real.

```powershell
Get-Content -Raw tests/constraints/hu-db-002.sql | docker compose exec -T postgres sh -c 'psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

| Escenario | Resultado esperado |
| --- | --- |
| Dueño secundario con RF-3 | Devuelve su rol, el módulo y el autor. Puede gestionar catálogo y carece del permiso de registrar entradas RF-4. |
| Segundo rol o segundo Principal | PostgreSQL rechaza la duplicación. |
| Desactivación del Principal o concesión con autor inválido | PostgreSQL rechaza la operación. |
| Revocación lógica del módulo | El permiso deja de estar disponible. |

Liquibase puede revertir los changesets en una base de prueba. Para una base con un Principal aprovisionado u otros datos operativos, usa una recuperación acordada a partir de una copia verificada. El rollback de los catálogos respeta las claves foráneas.

## Evidencia de ejecución

En una base temporal de PostgreSQL 16 con Liquibase 5.0.2, `validate` y `update-testing-rollback` terminaron correctamente. La siguiente ejecución de `update` aplicó cero changesets. Pasaron las pruebas de HU-01 y HU-02. Dos ejecuciones del aprovisionamiento dejaron un solo Principal y se verificaron los seis campos de auditoría en cada una de las ocho tablas de `identity`.
