# HU-DB-008 · Relevo y desactivación de usuarios

Rama `hu-08-develop`, creada desde `develop`. Contrato de PostgreSQL para RF-1.5–RF-1.6, RF-1.9, RN-1.4, RN-1.6 y RN-1.9.

La prueba reutiliza usuarios, roles, sesiones, locales y bitácora. El contrato de relevo bloquea el local, desactiva al Encargado saliente conservando su referencia histórica, cierra sus sesiones abiertas, activa al reemplazo y añade la entrada de bitácora dentro de la misma transacción. La reactivación requiere un cupo disponible y conserva cerradas las sesiones anteriores. El motivo de cierre usado en la prueba es `manager_replaced`.

| Escenario | Verificación en PostgreSQL |
| --- | --- |
| Relevo válido | La vista muestra al reemplazo. El Encargado saliente queda inactivo, sin permiso efectivo, con su sesión cerrada y su local conservado. La bitácora guarda actor, local y acción. |
| Asignación del reemplazo a un local inexistente | La clave foránea rechaza el cambio y la subtransacción revierte la desactivación, el cierre de sesión y la entrada de éxito. |
| Desactivar al Dueño Principal | PostgreSQL rechaza la operación y la cuenta permanece activa. |
| Reactivar al Encargado saliente | El índice rechaza la operación si el local está ocupado. Al liberar el cupo, el usuario puede reactivarse y su sesión anterior sigue cerrada. |

La prueba automatizada usa fixtures aislados y revierte la transacción exterior. El cierre de sesiones y la bitácora son escrituras explícitas del flujo de relevo. Los criterios de integración quedan pendientes del flujo que ejecute esas escrituras.

Para reproducir el contrato en Docker Compose, aplica primero el changelog maestro en una base desechable y ejecuta desde PowerShell:

```powershell
Get-Content -Raw tests/schema/hu-db-008.sql |
    docker compose exec -T postgres sh -c 'psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
```

Database CI incluye esta prueba. La HU reutiliza el esquema vigente y el rollback comprobado corresponde a la transacción de relevo.

## Evidencia de ejecución

En PostgreSQL 16 con Docker Compose y Liquibase 5.0.2, `validate` pasó y el primer `update` aplicó los 17 changesets del esquema vigente. El segundo aplicó cero. Pasaron las pruebas SQL de HU-01 a HU-08, incluida la reversión del relevo fallido.
