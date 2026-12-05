# HU-34 · Respaldo diario y restauración comprobada

Esta ficha conserva la trazabilidad de la HU original 042. El contrato se ejecuta desde Docker Compose después de la instalación de Liquibase. Usa una copia de la base de CI y dos destinos temporales de restauración.

| Caso | Resultado esperado |
| --- | --- |
| Restaurar un respaldo completo | Saldo de 3 unidades, carga 150, venta 100 y caja 100. Las FK rechazan líneas huérfanas. Las identidades y checksums de Liquibase coinciden con el origen. |
| Validar y ejecutar Liquibase en el destino | El historial y los datos se conservan en la versión actual. |
| Restaurar una copia truncada | PostgreSQL rechaza la copia, revierte la restauración y la base fuente conserva saldo, recibos, caja e historial. |

La prueba se incorpora a Database CI. La programación diaria y la promoción son responsabilidad del despliegue. El procedimiento operativo se encuentra en 04_tcl/01_manual_recoveries/backup-and-restore.md.

## Evidencia de ejecución

En Docker Compose, el destino restaurado devolvió saldo 3, carga 150.00, venta 100.00, caja 100.00 y 55 changesets. Se verificaron las FK, validate y update con 0 cambios. pg_restore rechazó el archivo truncado por fin de archivo, revirtió la restauración y conservó la base fuente.
