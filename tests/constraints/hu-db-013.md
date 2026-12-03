# HU-DB-013 · Inventario inicial por local

La rama hu-013-develop parte de develop. Reutiliza las tablas de cargas, líneas y movimientos de HU-12. Los SQL 004 de inventario habilitan el tipo initial y un índice único parcial por local para cargas iniciales sin anular. El proveedor y la fecha del documento son opcionales para un inicial. Las cargas manuales siguen exigiendo proveedor.

En PostgreSQL, dos locales recibieron cargas iniciales independientes y mostraron saldos de 10 y 20. Una segunda carga inicial activa en el mismo local fue rechazada por el índice. También se comprobó que una carga manual sin proveedor sigue siendo inválida.

En Docker Compose pasaron validate, update-testing-rollback y las pruebas SQL de HU-01 a HU-13. El siguiente update ejecutó cero cambios.

La regla de que el inicial represente el punto de partida y la contabilización transaccional de líneas y costo corresponden a la integración. PostgreSQL admite una carga inicial aunque existan entradas manuales previas. El rollback restaura el dominio anterior y requiere que no haya filas de tipo initial en una base con datos operativos.

La consolidación modifica los checksums de los changesets de claves e índices de identity e inventory. Una instalación que ya los ejecutó necesita una migración de transición para conservar sus datos.
