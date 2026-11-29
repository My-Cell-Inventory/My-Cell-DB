# My-Cell-DB

Base PostgreSQL del inventario MY CELL. El repositorio arranca con una arquitectura vacía para implementar las historias HU-DB de forma incremental.

## Arranque local

Con Docker Desktop iniciado, abre PowerShell en la raíz del repositorio.

```powershell
Copy-Item .env.example .env
```

Abre `.env` y sustituye las dos contraseñas de ejemplo por valores locales. Después ejecuta:

```powershell
docker compose up -d
docker compose run --rm --build liquibase validate
```

Abre pgAdmin en http://localhost:5050 y usa `PGADMIN_DEFAULT_EMAIL` y `PGADMIN_DEFAULT_PASSWORD`. En **Register → Server**, usa estos valores.

| Campo | Valor |
| --- | --- |
| Name | MY CELL local |
| Host name/address | `postgres` |
| Port | `5432` |
| Maintenance database | `POSTGRES_DB` |
| Username | `POSTGRES_USER` |
| Password | `POSTGRES_PASSWORD` |

Para conectarte desde una herramienta instalada en Windows, usa `localhost` y el valor de `POSTGRES_PORT`. Docker persiste los datos de PostgreSQL y pgAdmin en volúmenes. La imagen de Liquibase instala el driver JDBC de PostgreSQL durante la compilación.

## Carpetas

| Ruta | Uso |
| --- | --- |
| `01_ddl/` | Extensiones, esquemas, tipos, tablas, alteraciones, vistas, funciones, procedimientos, disparadores e índices. |
| `02_dml/` | Datos iniciales y cambios de datos. |
| `03_dcl/` | Roles, permisos y políticas. |
| `04_tcl/` | Transacciones y procedimientos de recuperación manual. |
| `05_rollbacks/` | Reversiones por categoría. |
| `06_migrations/` | Evolución de bases instaladas. |
| `docker/liquibase/` | Imagen de Liquibase con el driver JDBC. |
| `scripts/` | Scripts de soporte. |
| `tests/` | Pruebas de esquema, restricciones, migraciones y datos de prueba. |

El changelog maestro incluye los índices DDL, DML, DCL y migraciones. Registra cada changeset de una HU en su índice, en orden de dependencias. Usa `04_tcl/` y `05_rollbacks/` para intervenciones documentadas. Cuando existan changesets, ejecuta `docker compose run --rm liquibase update` para aplicarlos.

## Ramas

Crea cada rama de trabajo desde `develop`. Integra las historias mediante PR hacia `develop` y promueve los cambios a `qa` y después a `main`.
