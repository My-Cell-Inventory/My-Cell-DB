# HU-DB-015 · Confirmación atómica de cargas CSV

Contrato PostgreSQL sobre el esquema existente. El fixture representa filas ya interpretadas y usa la modalidad manual de carga de proveedor. La identidad del producto se resuelve por nombre normalizado, según HU-10. Un producto nuevo queda pendiente al guardar el precio de venta en NULL.

| Caso | Resultado verificado |
| --- | --- |
| Descripción conocida y otra nueva | Reutiliza el identificador existente y crea un producto pendiente. Los saldos son 3 y 5 y el total es 1300. |
| Descripción duplicada tras normalizar | La unicidad del catálogo rechaza la escritura. |
| Última línea con cantidad o costo cero | PostgreSQL rechaza la escritura por CHECK. |
| Fallo después de escrituras previas | La subtransacción revierte proveedor, producto, carga, líneas, movimientos y costo. |

En una base temporal de Docker Compose, Liquibase aplicó 24 changesets y la segunda ejecución aplicó cero. Pasaron las pruebas SQL de HU-01 a HU-15. El fixture revierte sus datos al terminar.

Quedan para la integración en FastAPI la plantilla, los encabezados, el formato de fechas y decimales, la vista previa, el reporte de errores por fila, los límites del archivo y la política de reintento.
