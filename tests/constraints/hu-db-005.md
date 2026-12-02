# HU-DB-005 · Recuperación de acceso y configuración SMTP

Rama `hu-05-develop`, creada desde `develop`. Contrato PostgreSQL para RF-1.3, RF-9.6 y RN-1.11.

- `identity.verification_codes` guarda el hash, la cuenta, la vigencia, los intentos y el momento de consumo. PostgreSQL exige intentos no negativos y vencimiento posterior a la creación.
- `audit.smtp_configuration` admite una sola fila con clave `1`, puerto entre 1 y 65535 y contraseña cifrada. La clave foránea `updated_by_user_id` identifica al usuario que configura SMTP. La migración no carga credenciales.
- Ambas tablas incluyen los seis campos de auditoría. Sus tablas y claves se agregan a los archivos `001` de `identity` y `008` de `audit` y a sus rollbacks. Los `0000changelog.yaml` existentes siguen apuntando a esos archivos.

## Contrato de PostgreSQL

| Caso | Resultado |
| --- | --- |
| Código vigente y sin consumir | La prueba escribe el nuevo hash y consume el código en una sola sentencia. |
| Código vencido, agotado o consumido | La sentencia de prueba no modifica la cuenta. |
| Intentos negativos, vencimiento inválido, clave SMTP distinta de 1 o puerto fuera de rango | PostgreSQL rechaza el cambio por una restricción CHECK. |

Los 10 minutos y 5 intentos son valores de prueba. La vigencia definitiva, la revocación de sesiones y la gestión de la clave de cifrado quedan por definir. La prueba SQL verifica la persistencia transaccional sin enviar correos ni validar códigos reales. La integración del flujo queda pendiente.

## Historial de migraciones

La consolidación por esquema cambia los checksums de los cambios de tablas y claves foráneas de `identity` y `audit`. Para actualizar una base que ya los ejecutó y cuyos datos deban conservarse, prepara una migración de transición.

## Evidencia de ejecución

En PostgreSQL 16, con Docker Compose y Liquibase 5.0.2, pasaron la validación, el rollback y la reaplicación. El siguiente `update` aplicó cero changesets. Pasaron las pruebas SQL de HU-01 a HU-05.
