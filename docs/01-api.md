# 01 — API

Base URL en desarrollo: `http://localhost:3000/api`. Documentación interactiva: `/api/openapi.json` y Swagger UI en desarrollo (`/api/docs`). Health check: `/api/health` → `{ status, db, uptime, version, service, timestamp }`.

## 1. Autenticación

Todas las rutas excepto `auth/login`, `auth/refresh`, `auth/forgot-password`, `auth/reset-password`, health y docs exigen `Authorization: Bearer <accessToken>`.

| Método | Ruta | Descripción |
| :--- | :--- | :--- |
| POST | `/auth/login` | Login con `{ email, password }`. Devuelve `accessToken`, `expiresIn` y `user`. Aplica rate limit. |
| POST | `/auth/refresh` | Rota el refresh token (cookie) y emite nuevo access token. |
| POST | `/auth/logout` | Revoca el refresh token y limpia la cookie. |
| POST | `/auth/forgot-password` | Genera token de restablecimiento; envía correo si hay SMTP y no revela si el correo existe. |
| POST | `/auth/reset-password` | Cambia la contraseña usando el token. |
| GET | `/auth/me` | Perfil del usuario autenticado. |
| PATCH | `/auth/me` | Actualiza el perfil. |
| PATCH | `/auth/me/password` | Cambia la contraseña. |

El JWT incluye `sub`, `role`, `clientId`, `technicianId`, `jti`, `iss` (`servigest-api`) y `aud` (`servigest-web`). El middleware `autenticar` verifica firma, emisor y audiencia; `autorizar(...roles)` comprueba permisos por rol.

## 2. Usuarios y maestros

| Método | Ruta | Roles |
| :--- | :--- | :--- |
| GET/POST | `/usuarios` | ADMIN (lectura según permisos del controller) |
| PATCH | `/usuarios/:id` | ADMIN |
| GET | `/roles` | Autenticados |
| GET/POST/PATCH | `/clientes`, `/sedes`, `/equipos` | ADMIN, COORDINADOR según operación |
| GET/POST/PATCH | `/tecnicos` | ADMIN, COORDINADOR |
| GET/POST/PATCH | `/especialidades`, `/categorias-servicio`, `/parametros`, `/feriados`, `/estados` | ADMIN, COORDINADOR |

Las operaciones de desactivación usan `PATCH` con cambio de `status` a `INACTIVO` / `INACTIVA`, nunca borrado físico cuando hay relaciones.

## 3. Solicitudes

| Método | Ruta | Descripción |
| :--- | :--- | :--- |
| POST | `/solicitudes` | Crear solicitud. Roles: CLIENTE, COORDINADOR, ADMIN. |
| GET | `/solicitudes` | Listado paginado y filtrado (state, prioridad, búsqueda, vencidas). |
| GET | `/solicitudes/:id` | Detalle. |
| PATCH | `/solicitudes/:id` | Edición controlada con `version`. |
| PATCH | `/solicitudes/:id/estado` | Transición `{ action, version, comment?, reason?, resolution? }`. |
| POST | `/solicitudes/:id/asignaciones` | Asignar/reasignar `{ technicianId, version, reason? }`. ADMIN/COORDINADOR. |
| POST | `/solicitudes/:id/reabrir` | Reapertura auditada `{ reason, version }`. ADMIN/COORDINADOR. |
| GET | `/solicitudes/:id/historial` | Historial inmutable. |
| — | `/solicitudes/:id/adjuntos` | Subida, listado y descarga de adjuntos. |

La asignación **no** se hace por `PATCH /estado`: el servicio rechaza `action: 'asignar'` con 409 y exige el endpoint específico.

## 4. Notificaciones y panel

| Método | Ruta | Descripción |
| :--- | :--- | :--- |
| GET | `/notificaciones/stream` | SSE autenticado. Eventos `ready` y `notification`; acepta `Last-Event-ID`. |
| GET | `/notificaciones` | Listado paginado. |
| PATCH | `/notificaciones/:id/leida` | Marcar como leída. |
| POST | `/notificaciones/leer-todas` | Marcar todas como leídas. |
| GET | `/dashboard/indicadores` | Métricas por rango de fechas y rol. |

## 5. Eventos SSE

`CentroSse` mantiene un `Map<userId, Set<response>>`, envía `event: ready` al conectar, un heartbeat `: ping` cada 25 s y publica:

```
id: <contador>
event: notification
data: {"type":"ASIGNACION","title":"...","body":"...","requestId":"..."}
```

Los eventos se conservan en un historial de 200 para replay por `Last-Event-ID`. Las cabeceras incluyen `Cache-Control: no-cache, no-transform` y `X-Accel-Buffering: no` (nginx no buffered en Docker).

## 6. Manejo de errores

`ErrorDominio` lleva código, estado HTTP y mensaje. El `middlewareManejadorErrores` centraliza la respuesta e incluye el `requestId` generado por `middlewareIdSolicitud`.

| Código | HTTP | Significado habitual |
| :--- | :--- | :--- |
| `TOKEN_INVALIDO` | 401 | Cabecera ausente, esquema incorrecto, token inválido o expirado. |
| `SIN_PERMISO` | 403 | Rol no autorizado para la acción. |
| `SIN_ASIGNACION` | 403 | El técnico no es el asignado. |
| `RECURSO_NO_ENCONTRADO` | 404 | Solicitud inexistente o no visible para el cliente. |
| `CONFLICTO_VERSION` | 409 | Otro usuario modificó el registro. |
| `TRANSICION_INVALIDA` / `SOLICITUD_CERRADA` | 409 | Transición no permitida. |
| `TECNICO_NO_DISPONIBLE` / `ESPECIALIDAD_INCOMPATIBLE` / `CARGA_EXCEDIDA` | 409 | Validación de asignación. |
| `RESOLUCION_REQUERIDA` / `MOTIVO_REQUERIDO` / `VALIDACION_FALLIDA` | 422 | Campos obligatorios o longitudes mínimas. |
