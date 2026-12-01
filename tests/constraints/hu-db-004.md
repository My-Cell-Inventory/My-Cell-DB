# HU-DB-004 · Alta de Dueños y aceptación del aviso

Rama `hu-04-develop`, basada en `develop`. Contrato PostgreSQL para RF-1.8–RF-1.10, RN-1.7 y RN-1.9–RN-1.10.

- `identity.notice_acceptances` guarda el usuario registrado, el registrador, la versión del aviso y la fecha de aceptación. Incluye los seis campos de auditoría.
- Las dos claves foráneas apuntan a `identity.users`. La fecha de aceptación se debe suministrar explícitamente. La versión es obligatoria y debe contener texto.
- La tabla se incluye en `001_create_identity_tables.sql` y sus claves en `001_create_foreignkeys_identity.sql`. Los rollbacks correspondientes retiran primero las claves y luego la tabla.
- La misma tabla queda disponible para HU-DB-007. Las pruebas reutilizan catálogos de HU-02 y el código `identity.age_notice_accepted` de HU-03. La versión `test-v1` y las cuentas de prueba son fixtures.

| Caso | Verificación |
| --- | --- |
| Alta con aceptación explícita | PostgreSQL guarda la cuenta, su rol y módulo, la versión y fecha del aviso, el registrador y la entrada de bitácora. |
| Registrador o usuario registrado inexistente | La clave foránea correspondiente rechaza la inserción. |
| Aceptación sin fecha dentro de la transacción de alta | PostgreSQL rechaza la evidencia y revierte la cuenta creada dentro de esa transacción. |

El flujo de registro debe enviar la aceptación y guardar la cuenta, la evidencia y su bitácora en una misma transacción. La prueba ejecuta ese contrato directamente en PostgreSQL. La validación del aviso y del flujo de alta queda pendiente de la integración correspondiente.

## Historial de migraciones

La consolidación cambia los checksums de los changesets de tablas y claves foráneas de identity. Una base que ya los ejecutó requiere una transición para conservar sus datos. La aplicación y el rollback se verifican en una base nueva.

## Evidencia de ejecución

En PostgreSQL 16 con Docker Compose y Liquibase 5.0.2 pasaron `validate` y `update-testing-rollback`. La siguiente ejecución de `update` aplicó cero changesets. Pasaron las pruebas SQL de HU-01 a HU-04.
