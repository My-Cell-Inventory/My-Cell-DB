# HU-DB-017 · Catálogo del Encargado

La vista catalog.manager_catalog devuelve únicamente name y sale_price. Incluye todos los productos activos con precio y sin baja lógica. El modelo vigente registra precios de catálogo globales. La consulta funciona sin depender del saldo ni de los movimientos del local.

En PostgreSQL con Docker Compose, el fixture devolvió «HU-017 Ready» a 125 y excluyó los productos pendiente, inactivo y eliminado. La prueba verificó las dos columnas de salida. Liquibase comprobó actualización, rollback y reaplicación. El siguiente update aplicó cero changesets.

El rollback retira la vista. La validación de permisos, sesión y local y el rechazo de solicitudes de costo corresponden a la integración en FastAPI.
