# HU-31 · Estado de correo y consulta de bitácora

La vista audit.audit_log_history permite filtrar por usuario, local, acción e intervalo semiabierto de instantes. Conserva autores desactivados y eventos globales. Un filtro por local excluye los eventos globales. Para paginar, el consumidor ordena por recorded_at y audit_log_id. No se agregaron índices sin un plan medido con datos representativos.

La alerta y sus destinatarios se persisten antes de enviar el correo. El contrato verifica que el panel conserva los dos avisos, tanto con email_sent_at informado tras un éxito simulado como con email_sent_at nulo ante un fallo simulado. Se reutiliza la configuración SMTP vigente y el estado global de la notificación.

Quedan para FastAPI la autorización, la retención y el transporte SMTP, incluidos destinatario operativo, reintentos y alcance de las alertas por venta bajo costo. La reversión retira la vista.

## Evidencia de ejecución

En Docker Compose pasaron la validación, el rollback, la reaplicación y los 31 contratos SQL. La segunda actualización ejecutó 0 changesets.
