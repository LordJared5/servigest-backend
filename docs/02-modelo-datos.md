# 02 — Modelo de datos

PostgreSQL 16+, esquema `public`, extensiones `uuid-ossp` (UUID v4) y `citext` (correo insensible a
mayúsculas). El esquema Prisma está en `prisma/schema.prisma`; los SQL canónicos (extensiones, roles,
estados y datos demo) en `database/01-init-schema.sql` y `database/02-seed-data.sql`.

> El diagrama entidad-relación completo está en
> [10 — Diagramas](10-diagramas.md#7-diagrama-entidad-relación).

Convenciones:

- Nombres de tabla y columna en `snake_case`; Prisma los mapea desde `camelCase`.
- Claves primarias UUID (`uuid_generate_v4()`) salvo catálogos (`SMALLINT`) e historial (`BIGSERIAL`).
- Fechas en `timestamptz`.
- Estados y enums se guardan como `VARCHAR` con verificación en la capa de aplicación (Zod) y, en el
  SQL canónico, con restricciones `CHECK`.
- Bajas lógicas mediante `status`; no se borran entidades referenciadas (`ON DELETE RESTRICT`).

---

## 1. Resumen de entidades

| Tabla | Descripción |
| :--- | :--- |
| `roles` | Roles inmutables: ADMIN, COORDINADOR, TECNICO, CLIENTE. |
| `clients` | Organizaciones clientes (RUC, razón social, estado). |
| `users` | Usuarios con credenciales, rol, cliente opcional, intentos y bloqueo. |
| `client_sites` | Sedes de cada cliente (única por cliente + nombre). |
| `assets` | Equipos por sede (código único por sede). |
| `technicians` | Empleados técnicos con disponibilidad y carga máxima. |
| `specialties` | Especialidades técnicas (código y nombre únicos). |
| `technician_specialties` | Relación técnico–especialidad con nivel. |
| `service_categories` | Categorías de servicio ligadas a una especialidad y prioridad por defecto. |
| `request_statuses` | Catálogo de estados con `is_terminal` y orden. |
| `request_code_sequences` | Secuencia mensual de códigos `SOL-AAAAMM-NNNNN`. |
| `service_requests` | Solicitudes: cliente, sede, equipo, categoría, prioridad, estado, SLA y versión. |
| `request_assignments` | Asignaciones con estado `VIGENTE`/`FINALIZADA`. |
| `request_history` | Historial inmutable de acciones. |
| `request_attachments` | Metadatos de adjuntos y clave de almacenamiento. |
| `notifications` | Notificaciones por usuario. |
| `refresh_tokens` | Refresh tokens (hash), expiración y revocación. |
| `password_reset_tokens` | Tokens de recuperación (hash), expiración y uso. |
| `system_parameters` | Parámetros JSON (SLA, calendario, límites) con auditoría. |
| `holidays` | Feriados excluidos del cálculo de plazos. |

---

## 2. Diccionario de datos

### 2.1 `roles`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `SMALLINT` | No | — | PK. |
| `code` | `VARCHAR(20)` | No | — | Único. `ADMIN`, `COORDINADOR`, `TECNICO`, `CLIENTE`. |
| `name` | `VARCHAR(60)` | No | — | Nombre legible. |

Datos: `1 ADMIN`, `2 COORDINADOR`, `3 TECNICO`, `4 CLIENTE`.

### 2.2 `clients`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `ruc` | `VARCHAR(13)` | No | — | Único; 13 dígitos. |
| `business_name` | `VARCHAR(160)` | No | — | Razón social. |
| `trade_name` | `VARCHAR(160)` | Sí | — | Nombre comercial. |
| `email` | `CITEXT` | No | — | Correo de contacto. |
| `phone` | `VARCHAR(20)` | Sí | — | Teléfono. |
| `address` | `TEXT` | Sí | — | Dirección. |
| `status` | `VARCHAR(15)` | No | `ACTIVO` | `ACTIVO` / `INACTIVO`. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | Se actualiza en cada cambio. |

### 2.3 `users`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `email` | `CITEXT` | No | — | Único. |
| `password_hash` | `TEXT` | No | — | bcrypt. |
| `full_name` | `VARCHAR(120)` | No | — | — |
| `phone` | `VARCHAR(20)` | Sí | — | — |
| `role_id` | `SMALLINT` | No | — | FK → `roles.id`. |
| `client_id` | `UUID` | Sí | — | FK → `clients.id`. Solo para rol CLIENTE. |
| `status` | `VARCHAR(15)` | No | `ACTIVO` | `ACTIVO` / `INACTIVO`. |
| `must_change_password` | `BOOLEAN` | No | `false` | Fuerza cambio en el próximo acceso. |
| `failed_attempts` | `SMALLINT` | No | `0` | Intentos fallidos consecutivos. |
| `locked_until` | `TIMESTAMPTZ` | Sí | — | Bloqueo temporal (5 fallos → 15 min). |
| `last_login_at` | `TIMESTAMPTZ` | Sí | — | Último acceso exitoso. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

Índices: `role_id`, `client_id`, `status`.

### 2.4 `client_sites`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `client_id` | `UUID` | No | — | FK → `clients.id` (`RESTRICT`). |
| `name` | `VARCHAR(120)` | No | — | Único por cliente. |
| `address` | `TEXT` | No | — | — |
| `city` | `VARCHAR(80)` | No | `Guayaquil` | — |
| `contact_name` | `VARCHAR(120)` | Sí | — | — |
| `contact_phone` | `VARCHAR(20)` | Sí | — | — |
| `status` | `VARCHAR(15)` | No | `ACTIVA` | `ACTIVA` / `INACTIVA`. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

Restricción única: `(client_id, name)`.

### 2.5 `assets`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `site_id` | `UUID` | No | — | FK → `client_sites.id` (`RESTRICT`). |
| `code` | `VARCHAR(40)` | No | — | Único por sede. |
| `name` | `VARCHAR(120)` | No | — | — |
| `asset_type` | `VARCHAR(60)` | Sí | — | Servidor, Redes, Climatización, etc. |
| `serial_number` | `VARCHAR(80)` | Sí | — | — |
| `status` | `VARCHAR(20)` | No | `OPERATIVO` | `OPERATIVO` / `FUERA_SERVICIO`. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

Restricción única: `(site_id, code)`.

### 2.6 `technicians`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `user_id` | `UUID` | No | — | FK → `users.id` (`CASCADE`); único. |
| `employee_code` | `VARCHAR(20)` | No | — | Único. |
| `availability` | `VARCHAR(20)` | No | `DISPONIBLE` | `DISPONIBLE` / `NO_DISPONIBLE`. |
| `max_concurrent_load` | `SMALLINT` | No | `5` | 1–50. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

### 2.7 `specialties`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `SMALLINT` | No | autoincrement | PK. |
| `code` | `VARCHAR(30)` | No | — | Único. |
| `name` | `VARCHAR(100)` | No | — | Único. |
| `description` | `TEXT` | Sí | — | — |
| `status` | `VARCHAR(15)` | No | `ACTIVA` | `ACTIVA` / `INACTIVA`. |

Semilla: `REDES_COM`, `CLIMATIZACION`, `SERVIDORES`, `ELECTRICIDAD`.

### 2.8 `technician_specialties`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `technician_id` | `UUID` | No | — | PK compuesta; FK → `technicians.id` (`CASCADE`). |
| `specialty_id` | `SMALLINT` | No | — | PK compuesta; FK → `specialties.id` (`RESTRICT`). |
| `level` | `VARCHAR(15)` | No | `INTERMEDIO` | `BASICO` / `INTERMEDIO` / `AVANZADO`. |

Clave primaria: `(technician_id, specialty_id)`.

### 2.9 `service_categories`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `SMALLINT` | No | autoincrement | PK. |
| `code` | `VARCHAR(30)` | No | — | Único. |
| `name` | `VARCHAR(120)` | No | — | — |
| `specialty_id` | `SMALLINT` | No | — | FK → `specialties.id` (`RESTRICT`). |
| `default_priority` | `VARCHAR(10)` | No | `MEDIA` | `CRITICA` / `ALTA` / `MEDIA` / `BAJA`. |
| `status` | `VARCHAR(15)` | No | `ACTIVA` | `ACTIVA` / `INACTIVA`. |

Semilla: `FALLA_CONECTIVIDAD`, `MANT_CLIMA_SALA_SERV`, `CAIDA_SERVIDOR`,
`MANT_PREVENTIVO_UPS`, `INSTALACION_PUESTO_RED`.

### 2.10 `request_statuses`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `SMALLINT` | No | — | PK. |
| `code` | `VARCHAR(20)` | No | — | Único. |
| `name` | `VARCHAR(60)` | No | — | — |
| `is_terminal` | `BOOLEAN` | No | `false` | `CERRADA` y `CANCELADA` son terminales. |
| `sort_order` | `SMALLINT` | No | — | Orden de presentación. |

Datos: `REGISTRADA(1)`, `APROBADA(2)`, `ASIGNADA(3)`, `EN_PROCESO(4)`, `PENDIENTE_INFO(5)`,
`RESUELTA(6)`, `CERRADA(7)`, `CANCELADA(8)`.

### 2.11 `request_code_sequences`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `period` | `VARCHAR(6)` | No | — | PK. `AAAAMM` en zona Ecuador. |
| `last_value` | `INTEGER` | No | `0` | Último consecutivo usado. |

El código resultante es `SOL-<periodo>-<last_value con 5 dígitos>`.

### 2.12 `service_requests`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `code` | `VARCHAR(20)` | No | — | Único. `SOL-AAAAMM-NNNNN`. |
| `client_id` | `UUID` | No | — | FK → `clients.id` (`RESTRICT`). |
| `site_id` | `UUID` | No | — | FK → `client_sites.id` (`RESTRICT`). |
| `asset_id` | `UUID` | Sí | — | FK → `assets.id` (`SET NULL`). |
| `category_id` | `SMALLINT` | No | — | FK → `service_categories.id` (`RESTRICT`). |
| `priority` | `VARCHAR(10)` | No | — | `CRITICA` / `ALTA` / `MEDIA` / `BAJA`. |
| `status_id` | `SMALLINT` | No | — | FK → `request_statuses.id` (`RESTRICT`). |
| `description` | `TEXT` | No | — | 20–2000 caracteres. |
| `resolution` | `TEXT` | Sí | — | ≥ 30 para resolver/cerrar. |
| `cancellation_reason` | `TEXT` | Sí | — | ≥ 10 al cancelar. |
| `created_by` | `UUID` | No | — | FK → `users.id` (`RESTRICT`). |
| `assigned_technician_id` | `UUID` | Sí | — | FK → `technicians.id` (`SET NULL`); técnico vigente. |
| `due_at` | `TIMESTAMPTZ` | No | — | Vencimiento calculado por SLA. |
| `sla_paused_minutes` | `INTEGER` | No | `0` | Minutos laborables acumulados en pausa. |
| `paused_at` | `TIMESTAMPTZ` | Sí | — | Inicio de pausa (`PENDIENTE_INFO`). |
| `approved_at` | `TIMESTAMPTZ` | Sí | — | Marca de aprobación. |
| `assigned_at` | `TIMESTAMPTZ` | Sí | — | Marca de asignación. |
| `started_at` | `TIMESTAMPTZ` | Sí | — | Marca de inicio. |
| `resolved_at` | `TIMESTAMPTZ` | Sí | — | Marca de resolución. |
| `closed_at` | `TIMESTAMPTZ` | Sí | — | Marca de cierre. |
| `version` | `INTEGER` | No | `1` | Bloqueo optimista. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

Índices: `status_id`, `priority`, `(client_id, created_at DESC)`,
`(assigned_technician_id, status_id)`, `due_at`, `created_at`.

### 2.13 `request_assignments`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `request_id` | `UUID` | No | — | FK → `service_requests.id` (`RESTRICT`). |
| `technician_id` | `UUID` | No | — | FK → `technicians.id` (`RESTRICT`). |
| `assigned_by` | `UUID` | No | — | FK → `users.id` (`RESTRICT`). |
| `reason` | `TEXT` | Sí | — | Obligatorio (≥ 10) en reasignación. |
| `status` | `VARCHAR(15)` | No | `VIGENTE` | `VIGENTE` / `FINALIZADA`. |
| `assigned_at` | `TIMESTAMPTZ` | No | `now()` | — |
| `ended_at` | `TIMESTAMPTZ` | Sí | — | Fin de la asignación. |

Solo puede haber una asignación `VIGENTE` por solicitud; la lógica lo garantiza dentro de la
transacción.

### 2.14 `request_history`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `BIGSERIAL` | No | autoincrement | PK. |
| `request_id` | `UUID` | No | — | FK → `service_requests.id` (`RESTRICT`). |
| `actor_id` | `UUID` | Sí | — | FK → `users.id` (`RESTRICT`); nulo si el sistema actúa. |
| `action` | `VARCHAR(30)` | No | — | `CREACION`, `EDICION`, `ASIGNACION`, `REASIGNACION`, `TRANSICION`, `REAPERTURA`, etc. |
| `from_status` | `VARCHAR(20)` | Sí | — | Estado origen. |
| `to_status` | `VARCHAR(20)` | Sí | — | Estado destino. |
| `comment` | `TEXT` | Sí | — | Comentario o motivo. |
| `metadata` | `JSONB` | Sí | — | Datos adicionales. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |

Índice: `(request_id, created_at)`. Inmutable: solo inserción.

### 2.15 `request_attachments`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `request_id` | `UUID` | No | — | FK → `service_requests.id` (`CASCADE`). |
| `uploaded_by` | `UUID` | No | — | FK → `users.id` (`RESTRICT`). |
| `file_name` | `VARCHAR(255)` | No | — | Nombre original saneado. |
| `mime_type` | `VARCHAR(100)` | No | — | PDF/PNG/JPEG/WebP. |
| `size_bytes` | `INTEGER` | No | — | Máx. 10 MB. |
| `storage_key` | `TEXT` | No | — | Único; ruta/clave en el almacenamiento. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |

### 2.16 `notifications`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `user_id` | `UUID` | No | — | FK → `users.id` (`CASCADE`). |
| `request_id` | `UUID` | Sí | — | FK → `service_requests.id` (`SET NULL`). |
| `type` | `VARCHAR(40)` | No | — | `SOLICITUD_REGISTRADA`, `ASIGNACION`, `CAMBIO_ESTADO`, `INFO_REQUERIDA`, `CIERRE`, `REAPERTURA`. |
| `title` | `VARCHAR(160)` | No | — | — |
| `body` | `TEXT` | No | — | — |
| `read_at` | `TIMESTAMPTZ` | Sí | — | Nulo si no se ha leído. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |

Índice: `(user_id, read_at, created_at DESC)`.

### 2.17 `refresh_tokens`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `user_id` | `UUID` | No | — | FK → `users.id` (`CASCADE`). |
| `token_hash` | `TEXT` | No | — | Único; SHA-256. |
| `expires_at` | `TIMESTAMPTZ` | No | — | 7 días por defecto. |
| `revoked_at` | `TIMESTAMPTZ` | Sí | — | Revocación explícita o rotación. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |

### 2.18 `password_reset_tokens`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `UUID` | No | `uuid_generate_v4()` | PK. |
| `user_id` | `UUID` | No | — | FK → `users.id` (`CASCADE`). |
| `token_hash` | `TEXT` | No | — | Único; SHA-256. |
| `expires_at` | `TIMESTAMPTZ` | No | — | Expiración corta. |
| `used_at` | `TIMESTAMPTZ` | Sí | — | Marca de uso; un token solo sirve una vez. |
| `created_at` | `TIMESTAMPTZ` | No | `now()` | — |

### 2.19 `system_parameters`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `key` | `VARCHAR(60)` | No | — | PK. |
| `value` | `JSONB` | No | — | Valor tipado. |
| `description` | `TEXT` | Sí | — | — |
| `updated_by` | `UUID` | Sí | — | FK → `users.id`. |
| `updated_at` | `TIMESTAMPTZ` | No | `now()` | — |

Claves sembradas: `sla.critica.hours`, `sla.alta.hours`, `sla.media.hours`, `sla.baja.hours`,
`work.calendar.start`, `work.calendar.end`, `work.calendar.lunch_start`,
`work.calendar.lunch_end`, `technician.default.max_load`.

### 2.20 `holidays`

| Campo | Tipo | Nulo | Por defecto | Notas |
| :--- | :--- | :--- | :--- | :--- |
| `date` | `DATE` | No | — | PK. |
| `name` | `VARCHAR(120)` | No | — | — |

Se excluyen del cálculo de SLA.

---

## 3. Relaciones principales

- Un `client` tiene muchos `users`, `client_sites` y `service_requests`.
- Un `client_site` pertenece a un cliente y tiene muchos `assets` y solicitudes.
- Un `user` tiene un `role`, opcionalmente un `client` y opcionalmente un `technician`.
- Un `technician` tiene muchas especialidades (con nivel) y muchas asignaciones.
- Una `service_request` pertenece a cliente, sede, categoría y estado; tiene un creador, un técnico
  asignado opcional, asignaciones, historial, adjuntos y notificaciones.

Reglas de borrado:

- `Restrict` en entidades referenciadas (cliente, sede, categoría, estado, usuario creador, técnico,
  actor de historial).
- `Cascade` en `technician_specialties` (al borrar técnico), `request_attachments` (al borrar
  solicitud), `notifications` (al borrar usuario), `refresh_tokens` y `password_reset_tokens`.
- `SetNull` en `asset_id`, `assigned_technician_id` y `notification.request_id`.

---

## 4. Control de concurrencia y auditoría

- `service_requests.version` empieza en 1 y se incrementa en cada edición, transición, asignación y
  reapertura. Si la versión enviada no coincide, la API responde `409 CONFLICTO_VERSION`.
- Las transiciones bloquean la fila con `SELECT ... FOR UPDATE` dentro de una transacción.
- Cada creación, edición, transición, asignación, reasignación y reapertura inserta un registro en
  `request_history`. El historial no se modifica ni se elimina.
- Cerrar o cancelar cierra la asignación vigente (`status = FINALIZADA`, `ended_at`).
- El `requestId` de cada petición HTTP se registra en logs, no en la base.

---

## 5. Datos semilla

`database/02-seed-data.sql` crea tres clientes, cuatro sedes, tres equipos, cuatro especialidades,
cinco categorías y cuatro usuarios demo con el mismo hash bcrypt (`ServiGest2026*`):

| Correo | Rol | Nombre |
| :--- | :--- | :--- |
| `admin@servigest.ec` | ADMIN | Administrador General |
| `coordinador@servigest.ec` | COORDINADOR | Ing. Ana Torres (Coordinación) |
| `tecnico@servigest.ec` | TECNICO | Luis Vera (Técnico Redes y Servidores) |
| `cliente@servigest.ec` | CLIENTE | Carlos Benites (Banco Guayaquil) |

Clientes demo:

| Cliente | RUC | Sede principal |
| :--- | :--- | :--- |
| Banco de Guayaquil S.A. | `0992345678001` | Matriz Centro |
| Corporación Favorita C.A. | `0991234567001` | Hipermercado Policentro |
| Universidad de Guayaquil | `0960000220001` | Campus Salvador Allende |

También siembra feriados de Ecuador 2026, parámetros de SLA/calendario y una solicitud demo
`SOL-202611-00001` en estado `REGISTRADA`.

> Las cuentas demo son **solo de desarrollo**. Deben deshabilitarse o cambiarse antes de publicar.

---

## 6. Migraciones

La migración inicial `prisma/migrations/20261129000000_init` crea el esquema completo, incluidas las
extensiones. Comandos:

```powershell
corepack pnpm exec prisma migrate deploy       # aplica migraciones pendientes
corepack pnpm exec prisma migrate status       # estado
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init  # si la base se creó por SQL
```

Si la base se creó ejecutando los SQL de `database/` en lugar de Prisma, marca la migración inicial
como aplicada para evitar el error `P3005` (ver [Runbook](07-runbook.md)).
