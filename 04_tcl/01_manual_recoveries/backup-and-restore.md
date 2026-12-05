# Respaldo diario y recuperación de MY CELL

El responsable de operación programa al menos un respaldo al día con las herramientas de PostgreSQL 16. La ventana, destino externo cifrado, retención, alertas, RPO y RTO deben acordarse en el despliegue. Una frecuencia diaria implica que recuperar la última copia válida puede perder los cambios posteriores a esa copia. El tiempo de restauración se mide en un ensayo con un volumen representativo.

1. Ejecutar `pg_dump --format=custom --no-owner --no-acl --file="$backup_file" --dbname="$source_db"` desde un cliente con acceso autorizado. Guardar el archivo en el destino cifrado junto con un SHA-256, fecha, versión desplegada y registro de salida. Confirmar éxito y revisar el catálogo con `pg_restore --list "$backup_file"`.
2. Durante la recuperación, cotejar el SHA-256 y crear una base vacía con nombre distinto y acceso aislado. Restaurar con `pg_restore --single-transaction --exit-on-error --no-owner --no-acl --dbname="$restore_db" "$backup_file"`. Aplicar las concesiones requeridas para el entorno antes de habilitar acceso a la aplicación.
3. Comparar saldos del kardex, remisiones, ventas y caja contra las cifras verificadas del respaldo. Comprobar integridad referencial y revisar `databasechangelog`. Ejecutar `liquibase validate` y `liquibase update` apuntando explícitamente a la copia restaurada con el changelog de la versión objetivo. Registrar el resultado y volver a comprobar los totales.
4. Si falla la verificación, rechazar la copia y revisar el respaldo anterior. Con una copia verificada, obtener aprobación operativa y cambiar la conexión de la aplicación en una ventana controlada. Conservar la instancia anterior para la recuperación acordada.

En CI, `bash tests/migrations/hu-db-034.sh` prueba ambos escenarios en una instancia desechable con PostgreSQL iniciado y el changelog maestro aplicado.
