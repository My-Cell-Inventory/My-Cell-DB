# HU-DB-009 · Vendedores por local

Rama `hu-09-develop`, basada en `develop`. Contrato PostgreSQL para RF-2.3–RF-2.5 y RN-2.3–RN-2.4.

`stores.sellers` guarda el vendedor, el local obligatorio, el estado y los seis campos de auditoría. La tabla se agrega al SQL `002` de `stores` y la clave foránea a su SQL de `04_alter`. El índice parcial de `10_indexes` permite buscar por local y ordenar por nombre e identificador sobre el conjunto activo. Liquibase revierte primero el índice, después la clave y al final la tabla.

```sql
SELECT seller_id, name
FROM stores.sellers
WHERE store_id = $1 AND is_active AND deleted_at IS NULL
ORDER BY name, seller_id;
```

| Caso | Verificación |
| --- | --- |
| Listar activos de un local | La consulta devuelve al vendedor activo del local A y excluye al desactivado y al de B. |
| Editar y desactivar | La prueba modifica el nombre y verifica que la baja lógica por estado conserva la fila, su identificador y la referencia al local. |
| Local inexistente o ausente | PostgreSQL rechaza la inserción por clave foránea o campo obligatorio. |

La conservación de referencias desde ventas y dañados se verificará cuando existan esas tablas en HU-18 y HU-26. La posibilidad de corregir el local de un vendedor con historial queda por definir. La prueba de PostgreSQL usa fixtures y revierte la transacción.

La consolidación en los archivos de `stores` cambia los checksums de los changesets de tabla y clave foránea de HU-06. Para actualizar una base que ya los ejecutó y cuyos datos deban conservarse, prepara una migración de transición.

## Evidencia de ejecución

En PostgreSQL 16 con Docker Compose y Liquibase 5.0.2 pasaron `validate` y `update-testing-rollback`. El siguiente `update` ejecutó cero changesets. Pasaron las pruebas SQL de HU-01 a HU-09.
