# HU-DB-016 · Panel y lectura por destinatario

El esquema audit guarda los tipos, las notificaciones y los destinatarios. La lectura se registra en read_at por cada par de notificación y usuario. El índice parcial facilita las consultas de no leídas por usuario. Los SQL 008 incluyen siete tipos iniciales para venta bajo costo, diferencia de caja, cambio, garantía, dañado, stock bajo y conteo físico.

En Docker Compose, PostgreSQL confirmó que marcar al primer destinatario conserva al segundo como no leído y que la clave primaria rechaza destinatarios duplicados. Pasaron las pruebas SQL hasta HU-16, el rollback y la reaplicación. El siguiente update ejecutó cero cambios.

FastAPI seleccionará destinatarios autorizados, limitará al Encargado a las alertas de caja de su local e impedirá marcar alertas ajenas. El envío de correo se completa en HU-36.

Las tablas y relaciones se consolidan en los SQL 008 publicados de audit, por lo que cambian sus checksums. Una base que ya los aplicó requiere una transición para crear los objetos faltantes y conservar sus datos.
