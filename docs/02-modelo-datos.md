# 02 — Modelo de datos

PostgreSQL 16+, esquema `public`, extensiones `uuid-ossp` y `citext`. El esquema Prisma está en `prisma/schema.prisma`; los SQL canónicos (extensiones, roles, estados y datos demo) en `database/01-init-schema.sql` y `database/02-seed-data.sql`.

## 1. Entidades

| Tabla | Descripción |
| :--- | :--- |
| `roles` | Roles inmutables: ADMIN, COORDINADOR, TECNICO, CLIENTE. |
| `clients` | Organizaciones clientes (RUC, razón social, estado). |
| `users` | Usuarios con `password_hash`, `role_id`, `client_id`, intentos fallidos y bloqueo. Correo `citext`. |
| `client_sites` | Sedes de cada cliente (única por `client_id` + nombre). |
| `assets` | Equipos por sede (código único por sede, serie, estado). |
| `technicians` | Empleados con código, disponibilidad y `max_concurrent_load`. |
| `specialties` | Especialidades técnicas (código y nombre únicos). |
| `technician_specialties` | Relación técnico–especialidad con nivel (BÁSICO/INTERMEDIO/AVANZADO). |
| `service_categories` | Categorías de servicio ligadas a una especialidad y prioridad por defecto. |
| `request_statuses` | Catálogo de estados con `is_terminal` y orden. |
| `request_code_sequences` | Secuencia anual de códigos `SOL-AAAA-NNNN`. |
| `service_requests` | Solicitudes: cliente, sede, equipo, categoría, prioridad, estado, descripción, resolución, fechas de ciclo, `version` y SLA. |
| `request_assignments` | Asignaciones con estado `VIGENTE`/`FINALIZADA`, motivo y fechas. |
| `request_history` | Historial inmutable con actor, acción, estado origen/destino, comentario y metadata JSONB. |
| `request_attachments` | Adjuntos con clave de almacenamiento única. |
| `notifications` | Notificaciones por usuario, tipo, título, cuerpo y `read_at`. |
| `refresh_tokens` | Tokens de refresco con hash, expiración y revocación. |
| `password_reset_tokens` | Tokens de recuperación con hash, expiración y uso. |
| `system_parameters` | Parámetros JSON (SLA, calendario, límites) con auditoría de actualización. |
| `holidays` | Feriados excluidos del cálculo de plazos. |

## 2. Relaciones principales

- Un `client` tiene muchos `users`, `client_sites` y `service_requests`.
- Un `client_site` pertenece a un cliente y tiene muchos `assets` y solicitudes.
- Un `user` tiene un `role`, opcionalmente un `client` y opcionalmente un `technician`.
- Un `technician` tiene muchas especialidades (con nivel) y muchas asignaciones.
- Una `service_request` pertenece a cliente, sede, categoría y estado; tiene un creador, un técnico asignado opcional, asignaciones, historial, adjuntos y notificaciones.
- Las eliminaciones se restringen (`Restrict`) en entidades referenciadas; adjuntos y tokens se eliminan en cascada; el técnico asignado y el equipo se ponen a `NULL` (`SetNull`) si se eliminan.

## 3. Índices

- `users`: `role_id`, `client_id`, `status`.
- `service_requests`: `status_id`, `priority`, `(client_id, created_at DESC)`, `(assigned_technician_id, status_id)`, `due_at`, `created_at`.
- `request_history`: `(request_id, created_at)`.
- `notifications`: `(user_id, read_at, created_at DESC)`.
- Claves únicas en códigos de cliente, equipo, técnico, especialidad, solicitud y token.

## 4. Control de concurrencia y auditoría

- `service_requests.version` empieza en 1 y se incrementa en cada edición/transición/asignación. Si la versión enviada no coincide, la API responde 409.
- Las transiciones usan `SELECT ... FOR UPDATE` sobre la solicitud dentro de una transacción.
- Cada creación, edición, transición, asignación, reasignación y reapertura inserta un registro en `request_history`. El historial no se modifica ni se elimina.
- Las operaciones que cierran una solicitud o la cancelan cierran la asignación vigente.

## 5. Datos semilla

`02-seed-data.sql` crea cuatro usuarios demo con el mismo hash bcrypt (`ServiGest2026*`):

| Correo | Rol | Nombre |
| :--- | :--- | :--- |
| `admin@servigest.ec` | ADMIN | Administrador General |
| `coordinador@servigest.ec` | COORDINADOR | Ing. Ana Torres (Coordinación) |
| `tecnico@servigest.ec` | TECNICO | Luis Vera (Técnico Redes y Servidores) |
| `cliente@servigest.ec` | CLIENTE | Carlos Benites (Banco Guayaquil) |

También siembra especialidades (REDES_COM, CLIMATIZACION, SERVIDORES, ELECTRICIDAD), categorías, feriados y parámetros SLA. Las cuentas demo son **solo de desarrollo** y deben deshabilitarse o cambiarse antes de publicar.
