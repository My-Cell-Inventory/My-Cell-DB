# HU-28 · Rentabilidad, rotación e incidencias

La rentabilidad se agrupa por local, producto y fecha de negocio. Para comparar locales, sumar los componentes por local y periodo. Se usa el costo histórico de venta y daño. La venta bajo costo se resta una vez, los recibos anulados se excluyen con la fuente de la HU-27 y las garantías aparecen solo en incidencias. Los faltantes cerrados se agregarán cuando exista su fuente.

Los más vendidos se obtienen sumando unidades y ordenando en forma descendente. La inactividad usa un intervalo semiabierto y productos activos con al menos un movimiento previo en el local. Cualquier movimiento vigente del kardex dentro del intervalo cuenta como actividad. Las incidencias se agregan por vendedor para dañados y por tipo para postventa.

La prueba verifica ganancia 40, venta bajo costo 10, daño 100 y resultado -70 tras cambiar el costo actual. También verifica unidades vendidas, productos sin movimiento y separación de incidencias por local y tipo. El porcentaje de margen, la autorización y la presentación quedan pendientes en FastAPI. El rollback elimina las vistas y la función.

## Evidencia de ejecución

En Docker Compose pasaron validación, aplicación, rollback, reaplicación y los 28 contratos SQL. La segunda actualización ejecutó 0 changesets.
