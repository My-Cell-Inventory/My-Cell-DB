# HU-DB-006 · Locales y consulta del Encargado actual

Rama `hu-06-develop`, basada en `develop`. Contrato PostgreSQL para RF-2.1–RF-2.2 y RN-2.1–RN-2.2.

- `stores.stores` registra el nombre, dirección opcional, fecha base del conteo semestral, estado y seis campos de auditoría. La restricción de nombre único compara el valor almacenado y rechaza nombres vacíos o de solo espacios.
- `04_alter/002_create_foreignkeys_stores.sql` completa las referencias opcionales de `identity.users.store_id` y `audit.audit_log.store_id`. Si existen valores previos, deben apuntar a locales válidos antes de aplicar la migración. Los SQL de los changesets previos conservan su checksum.
- `stores.stores_with_current_manager` muestra los locales y los Encargados activos asociados. Devuelve `NULL` si un local carece de un Encargado activo o se desactivó. La asignación y la regla de un solo Encargado activo por local corresponden al flujo de HU-07.
- La desactivación cambia `is_active` y conserva las referencias existentes. La autorización y las políticas sobre nuevas operaciones con locales desactivados corresponden a cada operación.
- Tabla, claves y vista tienen sus propios changesets y rollbacks. Liquibase revierte primero la vista, luego las claves y por último la tabla. No se agregan semillas.

| Caso | Verificación |
| --- | --- |
| Dos locales, con y sin Encargado | La vista conserva ambos y devuelve el identificador del Encargado activo donde existe. |
| Nombre duplicado | PostgreSQL rechaza el alta por unicidad. |
| Local inexistente | Cada clave foránea rechaza su referencia inválida. |
| Editar y desactivar con historial | La vista conserva el local desactivado y las referencias de usuarios y bitácora siguen intactas. |

La prueba SQL usa datos temporales. También se actualizó el fixture de HU-03 para referenciar un local existente.

## Evidencia de ejecución

En PostgreSQL 16 con Docker Compose y Liquibase 5.0.2 pasaron `validate` y `update-testing-rollback`. El siguiente `update` aplicó cero changesets. Pasaron las pruebas SQL de HU-01 a HU-06.
