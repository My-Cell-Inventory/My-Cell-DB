# HU-32 · Exportación e instalación versionada

El contrato de exportación reutiliza las vistas de ventas y rentabilidad. Comprueba filas filtradas por local, producto e intervalo colombiano, orden estable por fecha, recibo y producto, y un total de 200 en ambas consultas. FastAPI queda a cargo de la serialización CSV, permisos, límites y formato.

Database CI ya valida el changelog maestro, instala el esquema vacío, revierte y reaplica las migraciones y verifica que la segunda actualización no ejecute cambios. El nuevo contrato se ejecuta después de esas comprobaciones, sobre la base temporal ya instalada. Inyecta un error de división por cero, comprueba la reversión del DDL y la ausencia del changeset fallido en el historial, y verifica que el fixture anterior se conserva al aplicar una actualización válida. Revierte después el cambio de prueba. No se agregan roles, tablas operativas ni permisos de ejecución. El contrato requiere una base desechable de Docker Compose.

## Evidencia de ejecución

Docker Compose con PostgreSQL 16 y Liquibase 5.0.2. Pasaron validate, aplicación, reversión, reaplicación, segundo update con 0 changesets y los 32 contratos SQL. El fallo controlado dejó 0 objetos ni registros de migración fallida y se conservó el fixture durante la actualización válida.
