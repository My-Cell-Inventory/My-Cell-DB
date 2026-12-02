# HU-DB-010 · Catálogo y nombre normalizado

La rama `hu-10-develop` parte de `develop`. Los SQL `003` crean las tablas de catálogo, su clave foránea opcional, la función de normalización y el índice único. Cada changeset tiene su rollback. Las tablas incluyen los seis campos de auditoría y el modelo identifica productos por nombre, sin SKU.

Un producto con `sale_price IS NULL` está pendiente. El stock mínimo y los días de garantía empiezan en cero y aceptan valores no negativos. La normalización de producto descompone Unicode, elimina marcas del bloque U+0300–U+036F, convierte las mayúsculas ASCII resultantes y unifica espacios, incluidos los espacios Unicode enumerados en la función. El nombre original se conserva. La unicidad incluye productos desactivados. La categoría usa unicidad sobre el nombre almacenado. La normalización de proveedores queda para su propia historia.

## Evidencia en PostgreSQL

- Un producto con categoría queda pendiente al crearse sin precio. Una categoría inexistente se rechaza.
- «Fúnda  Negra» y « funda negra » colisionan. También se probó una tilde descompuesta, un espacio no separable y un renombrado que colisiona con un producto desactivado.
- PostgreSQL rechaza cantidades negativas de stock mínimo y días de garantía.

Con PostgreSQL 16 y Liquibase 5.0.2 en Docker Compose pasaron la validación, el rollback, la reaplicación y las pruebas SQL de HU-01 a HU-10. El siguiente update ejecutó cero changesets. El aviso previo al renombrado queda para la integración.
