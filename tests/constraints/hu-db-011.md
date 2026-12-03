# HU-DB-011 · Precios, margen e historial

La rama hu-011-develop parte de develop. Las tablas y sus claves se integran en los SQL 003 de catalog. La consolidación modifica los checksums de tablas y claves de HU-10. Las bases que ya aplicaron esos changesets requieren una transición para conservar sus datos. Los rollbacks retiran primero las referencias y luego las tablas. La PK de product_store_costs combina producto y local. La HU-12 actualizará el costo promedio con los datos de entrada.

El historial exige autor, fecha, valor nuevo y un único destino. El margen puede corresponder a producto o categoría. El precio de venta corresponde a producto. El valor previo puede ser nulo. La transición hacia un valor nuevo nulo y el rango definitivo del margen quedan por definir.

## Evidencia PostgreSQL

- Con costo 100 y margen de categoría de 20 %, el cálculo de referencia devuelve 120. El fixture aplica el margen de producto cuando está definido y usa el de categoría como respaldo.
- Al fijar 125, el historial conserva el autor y los valores. Un cambio de margen de categoría conserva 20 y 25.
- PostgreSQL rechaza el historial con dos destinos y el precio de venta de categoría. Un historial inválido revierte el cambio de precio cuando ambas escrituras pertenecen a la misma transacción.
- La base rechaza un costo duplicado para el mismo producto y local. Acepta el mismo producto con un costo distinto en otro local.

En PostgreSQL con Docker Compose, Liquibase 5.0.2 completó la validación, la reversión y la reaplicación. La segunda actualización aplicó cero cambios. Pasaron las pruebas SQL de HU-01 a HU-011. El cálculo de la prueba es una referencia de contrato. La integración en FastAPI y la política de redondeo COP quedan pendientes.
