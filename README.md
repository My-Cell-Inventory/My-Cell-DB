# My-Cell-DB

Base PostgreSQL del inventario MY CELL. El repositorio arranca con una arquitectura vacía para implementar las historias HU-DB de forma incremental.

## Arranque local

Con Docker Desktop iniciado, abre PowerShell en la raíz del repositorio.

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Abre `.env` y sustituye la contraseña de ejemplo por un valor local. Luego inicia PostgreSQL, valida el changelog y aplica las migraciones.

```powershell
docker compose -p my-cell-db up -d --wait postgres
docker compose -p my-cell-db --profile tooling run --rm --build liquibase validate
docker compose -p my-cell-db --profile tooling run --rm liquibase update
```

### Reiniciar la base local desde cero

El siguiente comando **borra el volumen de PostgreSQL y todos sus datos locales**. Úsalo cuando quieras reconstruir la base desde cero. Después, repite los tres comandos de arranque.

```powershell
docker compose -p my-cell-db down --volumes --remove-orphans
```

Abre pgAdmin instalado en Windows. En **Register → Server**, usa estos valores.

| Campo | Valor |
| --- | --- |
| Name | MY CELL local |
| Host name/address | `localhost` |
| Port | `POSTGRES_PORT` (por defecto, `5439`) |
| Maintenance database | `POSTGRES_DB` |
| Username | `POSTGRES_USER` |
| Password | `POSTGRES_PASSWORD` |

PostgreSQL escucha en el puerto 5432 dentro de Docker. Si el puerto 5439 ya está ocupado en Windows, cambia `POSTGRES_PORT` en `.env` y usa ese valor en pgAdmin. Docker guarda los datos de PostgreSQL en un volumen. La imagen de Liquibase instala el driver JDBC de PostgreSQL durante la compilación.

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

El changelog maestro incluye los índices DDL, DML, DCL y migraciones. Registra cada changeset de una HU en su índice, en orden de dependencias. Usa `04_tcl/` y `05_rollbacks/` para intervenciones documentadas. Aplica los changesets con el comando de arranque indicado arriba.

## Esquemas del MER

| Módulo | Esquema | Datos del dominio |
| --- | --- | --- |
| RF-1 | `identity` | Usuarios, roles, permisos y sesiones. |
| RF-2 | `stores` | Locales y vendedores. |
| RF-3 | `catalog` | Productos, categorías, precios e historial de precios. |
| RF-4 | `inventory` | Entradas de mercancía, existencias y movimientos. |
| RF-5 | `sales` | Ventas, medios de pago, movimientos y cierres de caja. |
| RF-6 | `after_sales` | Cambios y garantías. |
| RF-7 | `stock_control` | Dañados, faltantes y conteos físicos. |
| RF-9 | `audit` | Notificaciones, configuración de correo y bitácora. |

RF-8 consulta datos de los módulos operativos y no tiene un paquete de entidades propio en el MER. Crea las tablas de cada HU en su esquema y califica las referencias entre esquemas, por ejemplo `stores.store`. Para columnas UUID que requieran generación automática, el changeset de extensiones habilita `public.uuid_generate_v4()`. Liquibase aplica la extensión antes de crear los ocho esquemas.

## Historias de base de datos

- [HU-DB-002 · Roles, permisos y módulos](tests/constraints/hu-db-002.md)

## GitHub Actions

El workflow **Database CI** valida Liquibase en PostgreSQL 16, aplica y revierte las migraciones, comprueba una segunda ejecución sin cambios y ejecuta las pruebas de contrato SQL. Se ejecuta en los pull requests hacia develop, qa y main y en los pushes configurados en el workflow. Revisa el resultado en la pestaña **Actions** o en **Checks** del pull request.

## Ramas

Crea cada rama de trabajo desde `develop`. Integra las historias mediante PR hacia `develop` y promueve los cambios a `qa` y después a `main`.

## Comandos útiles

### 1. Ir a la carpeta del proyecto

```powershell
cd "C:\Users\USUARIO\Downloads\matematicas\main\OneDrive\Desktop\My Cell\My-Cell-DB"
```

### 2. Arranque completo (iniciar, validar y migrar)

```powershell
docker compose -p my-cell-db up -d --wait postgres
docker compose -p my-cell-db --profile tooling run --rm --build liquibase validate
docker compose -p my-cell-db --profile tooling run --rm liquibase update
```

### 3. Solo validar y migrar (PostgreSQL ya está corriendo)

```powershell
docker compose -p my-cell-db --profile tooling run --rm liquibase validate
docker compose -p my-cell-db --profile tooling run --rm liquibase update
```

### 4. Ver estado y logs

```powershell
docker compose -p my-cell-db ps
docker compose -p my-cell-db logs --tail=100 postgres
```