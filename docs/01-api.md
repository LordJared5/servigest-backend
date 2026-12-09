# 01 — API

Referencia de la API REST de ServiGest Ecuador. Base en desarrollo: `http://localhost:3000/api`.
Documento OpenAPI en `/api/openapi.json`; Swagger UI en `/api/docs` (solo fuera de producción).
Health check: `/api/health`.

> Los diagramas de secuencia de login, registro de solicitud, asignación y cierre están en
> [10 — Diagramas](10-diagramas.md#4-diagramas-de-secuencia).

> Este documento describe el comportamiento real de los controladores y rutas del repositorio.
> El documento OpenAPI es un resumen de apoyo; si hay discrepancia, manda el código.

---

## 1. Convenciones generales

### 1.1 Formato de respuesta

Las respuestas exitosas usan un sobre `data` y, en listados, un bloque `meta`:

```json
{
  "data": { },
  "meta": {
    "page": 1,
    "pageSize": 20,
    "total": 42,
    "totalPages": 3
  }
}
```

Los errores usan un sobre `error`:

```json
{
  "error": {
    "code": "CONFLICTO_VERSION",
    "message": "La solicitud fue modificada por otro usuario. Recargue los datos.",
    "details": [{ "field": "version", "issue": "..." }],
    "requestId": "3f1c9b7e-..."
  }
}
```

- `details` es opcional; aparece en errores de validación Zod con `field` e `issue`.
- `requestId` proviene de la cabecera `X-Request-Id` (si el cliente la envía se respeta; si no, se
  genera un UUID). Siempre se devuelve en la cabecera `X-Request-Id`.

### 1.2 Fechas

- Las fechas se intercambian en **ISO 8601** (`2026-12-08T15:30:00.000Z`).
- Los filtros de fecha por día usan `YYYY-MM-DD` y se interpretan en la zona operativa
  `America/Guayaquil` (UTC-5).
- El dashboard usa `from`/`to` en `YYYY-MM-DD`.

### 1.3 Paginación

Los listados aceptan `page` (desde 1, por defecto 1) y `pageSize` (1–100, por defecto 20).
La respuesta incluye `meta.page`, `meta.pageSize`, `meta.total` y `meta.totalPages`.

### 1.4 Identificadores

- Clientes, usuarios, sedes, equipos, técnicos y solicitudes usan **UUID**.
- Catálogos (especialidades, categorías) y estados usan enteros pequeños.

### 1.5 Cabeceras

| Cabecera | Uso |
| :--- | :--- |
| `Authorization: Bearer <accessToken>` | Obligatoria salvo login, refresh, recuperación, health y OpenAPI. |
| `Content-Type: application/json` | Cuerpos JSON. |
| `Content-Type: multipart/form-data` | Subida de adjuntos (`file`). |
| `X-Request-Id` | Opcional; se propaga a logs y a la respuesta. |
| `Last-Event-ID` | Opcional en SSE para reproducir eventos perdidos. |

---

## 2. Autenticación y sesión

Flujo: `POST /auth/login` devuelve `accessToken` (JWT, 15 min) y establece la cookie
`refresh_token` (`HttpOnly`, 7 días, rotativa). El access token se envía como Bearer. Al expirar,
`POST /auth/refresh` rota el refresh token y emite uno nuevo.

El JWT incluye `sub`, `role`, `clientId`, `technicianId`, `jti`, `iss` (`servigest-api`) y
`aud` (`servigest-web`). El middleware valida firma, emisor y audiencia.

### 2.1 Endpoints

| Método | Ruta | Auth | Descripción |
| :--- | :--- | :--- | :--- |
| POST | `/auth/login` | No | Inicia sesión con `{ email, password }`. Aplica rate limit. |
| POST | `/auth/refresh` | Cookie | Rota el refresh token y emite un nuevo access token. |
| POST | `/auth/logout` | Cookie | Revoca el refresh token y limpiar la cookie. Devuelve `204`. |
| POST | `/auth/forgot-password` | No | Genera token de restablecimiento; responde `202` sin revelar si el correo existe. |
| POST | `/auth/reset-password` | No | Cambia la contraseña con `{ token, newPassword }`. |
| GET | `/auth/me` | Sí | Perfil del usuario autenticado. |
| PATCH | `/auth/me` | Sí | Actualiza `fullName` / `phone`. |
| PATCH | `/auth/me/password` | Sí | Cambia contraseña con `{ currentPassword, newPassword }`. Devuelve `204`. |

### 2.2 Ejemplos

**Login**

```http
POST /api/auth/login
Content-Type: application/json

{ "email": "coordinador@servigest.ec", "password": "ServiGest2026*" }
```

```json
{
  "data": {
    "accessToken": "eyJhbGciOiJIUzI1NiIs...",
    "expiresIn": 900,
    "user": {
      "id": "00000000-0000-0000-0000-000000000002",
      "email": "coordinador@servigest.ec",
      "fullName": "Ing. Ana Torres (Coordinación)",
      "role": "COORDINADOR",
      "clientId": null,
      "mustChangePassword": false
    }
  }
}
```

**Refresco**

```http
POST /api/auth/refresh
Cookie: refresh_token=<token>
```

```json
{ "data": { "accessToken": "eyJhbGciOiJIUzI1NiIs...", "expiresIn": 900 } }
```

**Recuperación**

```http
POST /api/auth/forgot-password
Content-Type: application/json

{ "email": "cliente@servigest.ec" }
```

```json
{ "data": { "message": "Si el correo existe, se enviaron instrucciones." } }
```

La respuesta es siempre `202` para no filtrar la existencia del correo. En desarrollo, con
`LOG_RESET_LINK=true`, el enlace se imprime en el log del servidor.

### 2.3 Reglas de contraseña

Mínimo **10** y máximo **72** caracteres, con al menos una mayúscula, una minúscula, un número y un
símbolo. Aplica a creación de usuario, cambio y restablecimiento.

### 2.4 Bloqueo y rate limit

- Tras **5 intentos fallidos** la cuenta se bloquea **15 minutos** (`DEMASIADOS_INTENTOS`).
- El login tiene además un límite por IP + correo (5 intentos por ventana de 15 min) que responde
  `429` con `DEMASIADOS_INTENTOS`.
- Un login exitoso reinicia el contador de intentos.

---

## 3. Usuarios y roles

Todas las rutas de este bloque requieren `Authorization`.

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/usuarios` | ADMIN | Lista paginada. Filtros: `page`, `pageSize`, `role`, `status`, `search`. |
| POST | `/usuarios` | ADMIN | Crea usuario. |
| GET | `/usuarios/:id` | ADMIN | Detalle. |
| PATCH | `/usuarios/:id` | ADMIN | Actualiza. |
| DELETE | `/usuarios/:id` | ADMIN | Desactiva (baja lógica). |
| GET | `/roles` | Autenticados | Catálogo de roles. |

**Crear usuario**

```json
{
  "email": "nuevo.coordinador@servigest.ec",
  "fullName": "Nuevo Coordinador",
  "phone": "0991234567",
  "role": "COORDINADOR",
  "temporaryPassword": "Temporal2026*"
}
```

Reglas:

- `role = CLIENTE` exige `clientId`; cualquier otro rol **no** puede llevar `clientId`.
- `temporaryPassword` cumple la política de contraseñas.
- El correo es único (comparación `citext`, insensible a mayúsculas).

**Actualizar usuario**

```json
{ "fullName": "Nombre Corregido", "status": "INACTIVO" }
```

Enviar al menos un campo. `DELETE /usuarios/:id` equivale a `status: "INACTIVO"`.

---

## 4. Clientes, sedes y equipos

Todas las rutas requieren autenticación. La baja es lógica (`INACTIVO` / `INACTIVA`), salvo equipos
que usan `FUERA_SERVICIO`.

### 4.1 Clientes

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/clientes` | ADMIN, COORDINADOR | Lista con `page`, `pageSize`, `search`, `status`. |
| POST | `/clientes` | ADMIN | Crea cliente. |
| GET | `/clientes/:id` | ADMIN, COORDINADOR, CLIENTE | Detalle con sedes. |
| PATCH | `/clientes/:id` | ADMIN | Actualiza. |
| DELETE | `/clientes/:id` | ADMIN | Desactiva. |
| GET | `/clientes/:id/sedes` | ADMIN, COORDINADOR, CLIENTE | Sedes del cliente. |
| POST | `/clientes/:id/sedes` | ADMIN | Crea sede. |

**Crear cliente**

```json
{
  "ruc": "0992345678001",
  "businessName": "Banco de Guayaquil S.A.",
  "tradeName": "Banco Guayaquil",
  "email": "contacto@bancoguayaquil.com",
  "phone": "042599999",
  "address": "Pichincha y P. Icaza"
}
```

- `ruc`: exactamente **13 dígitos** numéricos, único.
- `businessName`: 3–160 caracteres.

### 4.2 Sedes

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| PATCH | `/sedes/:id` | ADMIN | Actualiza sede. |
| DELETE | `/sedes/:id` | ADMIN | Desactiva sede. |
| GET | `/sedes/:id/equipos` | ADMIN, COORDINADOR, CLIENTE | Equipos de la sede. |
| POST | `/sedes/:id/equipos` | ADMIN | Crea equipo en la sede. |

**Crear sede** (bajo `/clientes/:id/sedes`):

```json
{
  "name": "Agencia Samborondón",
  "address": "Km 1.5 Vía Samborondón, C.C. Las Terrazas",
  "city": "Samborondón",
  "contactName": "Maria Perez",
  "contactPhone": "0992223344"
}
```

La combinación `clientId + name` es única.

### 4.3 Equipos

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| PATCH | `/equipos/:id` | ADMIN | Actualiza equipo. |

**Crear equipo** (bajo `/sedes/:id/equipos`):

```json
{
  "code": "SRV-01",
  "name": "Servidor Central de Operaciones",
  "assetType": "Servidor",
  "serialNumber": "SN-DELL-883921"
}
```

El código es único por sede (`siteId + code`). Estados: `OPERATIVO`, `FUERA_SERVICIO`.

---

## 5. Técnicos y especialidades

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/tecnicos` | ADMIN, COORDINADOR, TECNICO | Lista. Filtros: `page`, `pageSize`, `specialtyId`, `availability`, `status`, `search`. |
| POST | `/tecnicos` | ADMIN | Crea técnico (a partir de un usuario existente). |
| GET | `/tecnicos/:id` | ADMIN, COORDINADOR, TECNICO | Detalle. |
| PATCH | `/tecnicos/:id` | ADMIN | Actualiza disponibilidad, carga máxima o código. |
| DELETE | `/tecnicos/:id` | ADMIN | Desactiva. |
| GET | `/tecnicos/:id/carga` | ADMIN, COORDINADOR, TECNICO | Carga vigente y capacidad. |
| PUT | `/tecnicos/:id/especialidades` | ADMIN | Reemplaza el conjunto de especialidades. |

**Crear técnico**

```json
{
  "userId": "00000000-0000-0000-0000-000000000003",
  "employeeCode": "TEC-001",
  "maxConcurrentLoad": 5,
  "availability": "DISPONIBLE",
  "specialties": [
    { "specialtyId": 1, "level": "AVANZADO" },
    { "specialtyId": 3, "level": "AVANZADO" }
  ]
}
```

- `userId` debe existir y ser único como técnico.
- Se exige al menos una especialidad.
- `availability`: `DISPONIBLE` | `NO_DISPONIBLE`.
- `maxConcurrentLoad`: 1–50 (por defecto 5).
- Niveles: `BASICO`, `INTERMEDIO`, `AVANZADO`.

**Reemplazar especialidades**

```json
{
  "specialties": [{ "specialtyId": 1, "level": "INTERMEDIO" }]
}
```

**Carga**

```json
{
  "data": {
    "vigentes": 2,
    "maximo": 5,
    "disponible": true,
    "cuposDisponibles": 3
  }
}
```

---

## 6. Catálogos y parámetros

Todas las rutas requieren autenticación. La lectura está disponible para cualquier usuario
autenticado; la escritura es solo `ADMIN`.

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/especialidades` | Autenticados | Lista especialidades. |
| POST | `/especialidades` | ADMIN | Crea especialidad. |
| PATCH | `/especialidades/:id` | ADMIN | Actualiza. |
| DELETE | `/especialidades/:id` | ADMIN | Desactiva. |
| GET | `/categorias-servicio` | Autenticados | Lista categorías. |
| POST | `/categorias-servicio` | ADMIN | Crea categoría. |
| PATCH | `/categorias-servicio/:id` | ADMIN | Actualiza. |
| DELETE | `/categorias-servicio/:id` | ADMIN | Desactiva. |
| GET | `/estados` | Autenticados | Catálogo de estados de solicitud. |
| GET | `/parametros` | Autenticados | Parámetros del sistema (SLA, calendario, límites). |
| PUT | `/parametros/:key` | ADMIN | Actualiza un parámetro auditado. |
| GET | `/feriados` | Autenticados | Lista feriados. |
| POST | `/feriados` | ADMIN | Registra feriado. |
| DELETE | `/feriados/:date` | ADMIN | Elimina feriado (`YYYY-MM-DD`). |

**Crear categoría**

```json
{
  "code": "CAIDA_SERVIDOR",
  "name": "Indisponibilidad de Servidor Físico / Virtual",
  "specialtyId": 3,
  "defaultPriority": "CRITICA"
}
```

**Actualizar parámetro**

```http
PUT /api/parametros/sla.critica.hours
Content-Type: application/json

{ "value": 4, "description": "Horas de atención para prioridad crítica" }
```

`value` acepta string, número, booleano, arreglo u objeto. Claves sembradas:
`sla.critica.hours`, `sla.alta.hours`, `sla.media.hours`, `sla.baja.hours`,
`work.calendar.start`, `work.calendar.end`, `work.calendar.lunch_start`,
`work.calendar.lunch_end`, `technician.default.max_load`.

**Crear feriado**

```json
{ "date": "2026-12-25", "name": "Navidad" }
```

---

## 7. Solicitudes

Núcleo del sistema. Los estados y transiciones se detallan en
[03 — Reglas de negocio](03-reglas-negocio.md).

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| POST | `/solicitudes` | CLIENTE, COORDINADOR, ADMIN | Registra solicitud. |
| GET | `/solicitudes` | Autenticados | Lista según el alcance del rol. |
| GET | `/solicitudes/:id` | Autenticados | Detalle con historial y adjuntos. |
| PATCH | `/solicitudes/:id` | Autenticados | Edición controlada por `version`. |
| PATCH | `/solicitudes/:id/estado` | Autenticados | Ejecuta una transición. |
| POST | `/solicitudes/:id/asignaciones` | ADMIN, COORDINADOR | Asigna o reasigna técnico. |
| POST | `/solicitudes/:id/reabrir` | ADMIN, COORDINADOR | Reapertura auditada. |
| GET | `/solicitudes/:id/historial` | Autenticados | Historial inmutable. |

### 7.1 Crear solicitud

```json
{
  "siteId": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
  "assetId": "e1111111-1111-1111-1111-111111111111",
  "categoryId": 3,
  "priority": "CRITICA",
  "description": "Falla crítica en el servidor principal de base de datos. Se requiere revisión inmediata."
}
```

Reglas:

- `description` entre **20 y 2000** caracteres.
- La categoría debe existir y estar `ACTIVA`.
- La sede debe existir y estar `ACTIVA`; si el actor es `CLIENTE`, debe pertenecer a su organización.
- `assetId` es opcional; si se envía, debe pertenecer a la sede.
- Se genera `code` secuencial por periodo: `SOL-AAAAMM-NNNNN`.
- Nace en `REGISTRADA`, `version = 1`, con historial `CREACION` y `dueAt` calculado por SLA.

Respuesta `201` con el detalle de la solicitud.

### 7.2 Listar solicitudes

Query params:

| Parámetro | Tipo | Descripción |
| :--- | :--- | :--- |
| `page`, `pageSize` | int | Paginación. |
| `status` | estado o lista | `REGISTRADA`, `APROBADA`, ... Se puede repetir. |
| `priority` | prioridad | `CRITICA`, `ALTA`, `MEDIA`, `BAJA`. |
| `clientId` | uuid | Filtra por cliente. |
| `technicianId` | uuid | Filtra por técnico. |
| `categoryId` | int | Filtra por categoría. |
| `overdue` | bool | Solo vencidas (`overdue=true`). |
| `search` | string | Busca en `code` y `description` (insensible a mayúsculas). |
| `from`, `to` | `YYYY-MM-DD` | Rango de creación (zona Ecuador). |
| `sort` | enum | `createdAt`, `-createdAt`, `dueAt`, `-dueAt`, `priority`, `-priority`, `status`, `-status`. |

Alcance por rol:

- `CLIENTE`: solo solicitudes de su `clientId`.
- `TECNICO`: solo solicitudes asignadas a él.
- `ADMIN` / `COORDINADOR`: todas.

Cada elemento incluye datos resumidos de cliente, sede, categoría, técnico asignado y `isOverdue`.

### 7.3 Detalle

Devuelve la solicitud con `client`, `site`, `asset`, `category`, `assignedTechnician`,
`currentAssignment`, `history[]`, `attachments[]` e `isOverdue`.

### 7.4 Editar

```json
{
  "description": "Descripción corregida con al menos veinte caracteres.",
  "priority": "ALTA",
  "categoryId": 1,
  "assetId": null,
  "version": 1
}
```

Todos los campos son opcionales salvo `version`. Si la versión no coincide, responde
`409 CONFLICTO_VERSION`. Solo se edita en estados abiertos. El `CLIENTE` solo puede editar en
`REGISTRADA`. La categoría o el equipo solo se pueden cambiar antes de la asignación (`REGISTRADA` o
`APROBADA`).

### 7.5 Transición de estado

```json
{
  "action": "resolver",
  "resolution": "Se reemplazó la fuente de poder y se validó el arranque del servidor.",
  "version": 4
}
```

- `action` ∈ `aprobar`, `cancelar`, `asignar`, `iniciar`, `solicitar_info`, `reanudar`,
  `resolver`, `cerrar`, `reabrir_trabajo`, `reapertura`.
- `version` obligatoria.
- `comment` ≥ 10, `reason` ≥ 10 (≥ 20 en reapertura), `resolution` ≥ 30 cuando la acción lo exige.
- La acción `asignar` **no** se ejecuta por este endpoint: responde `409` y exige
  `POST /solicitudes/:id/asignaciones`.

### 7.6 Asignar / reasignar

```json
{
  "technicianId": "11111111-aaaa-aaaa-aaaa-111111111111",
  "reason": "Reasignación por especialidad requerida.",
  "version": 2
}
```

Validaciones: técnico existente y activo, disponibilidad `DISPONIBLE`, especialidad compatible con la
categoría, sin asignación vigente duplicada, carga por debajo del máximo y `reason` ≥ 10 si es
reasignación. Responde `201` con la asignación.

### 7.7 Reabrir

```json
{
  "reason": "El cliente reporta que la falla persiste tras el cierre.",
  "version": 6
}
```

Solo desde `CERRADA`; `reason` ≥ 20. Devuelve la solicitud actualizada.

### 7.8 Historial

```json
{
  "data": [
    {
      "id": 1,
      "requestId": "22222222-aaaa-aaaa-aaaa-222222222222",
      "actorId": "00000000-0000-0000-0000-000000000004",
      "action": "CREACION",
      "fromStatus": null,
      "toStatus": "REGISTRADA",
      "comment": "Solicitud registrada por el cliente.",
      "metadata": null,
      "createdAt": "2026-12-08T14:00:00.000Z",
      "actor": {
        "id": "00000000-0000-0000-0000-000000000004",
        "fullName": "Carlos Benites (Banco Guayaquil)",
        "role": "CLIENTE"
      }
    }
  ]
}
```

El historial es inmutable: no se edita ni se elimina.

### 7.9 Adjuntos

| Método | Ruta | Descripción |
| :--- | :--- | :--- |
| GET | `/solicitudes/:id/adjuntos` | Lista metadatos. |
| POST | `/solicitudes/:id/adjuntos` | Sube un archivo (`multipart/form-data`, campo `file`). |
| GET | `/solicitudes/:id/adjuntos/:attachmentId` | Descarga el archivo. |
| DELETE | `/solicitudes/:id/adjuntos/:attachmentId` | Elimina el adjunto. |

- Tamaño máximo **10 MB**, un archivo por petición.
- MIME permitidos: `application/pdf`, `image/png`, `image/jpeg`, `image/webp`.
- El acceso se valida contra el alcance de la solicitud (cliente dueño, técnico asignado o
  admin/coordinador).

---

## 8. Notificaciones y SSE

| Método | Ruta | Descripción |
| :--- | :--- | :--- |
| GET | `/notificaciones/stream` | Stream SSE autenticado. |
| GET | `/notificaciones` | Bandeja paginada (`page`, `pageSize`, `unread`). |
| PATCH | `/notificaciones/:id/leida` | Marca una como leída. |
| POST | `/notificaciones/leer-todas` | Marca todas como leídas. |

### 8.1 Stream SSE

```http
GET /api/notificaciones/stream
Authorization: Bearer <accessToken>
Accept: text/event-stream
Last-Event-ID: 42
```

Al conectar se envía `event: ready`. Después, cada notificación llega como:

```
id: 43
event: notification
data: {"id":"...","type":"ASIGNACION","title":"Solicitud asignada","body":"...","requestId":"...","createdAt":"2026-12-08T15:00:00.000Z"}
```

- Heartbeat `: ping` cada **25 s**.
- Historial en memoria de los últimos **200** eventos para reproducir por `Last-Event-ID`.
- Cabeceras `Cache-Control: no-cache, no-transform` y `X-Accel-Buffering: no`.

> Si la conexión se corta, el cliente reconecta con `Last-Event-ID` del último evento recibido.
> El historial es por proceso; con varias instancias no hay replay entre instancias.

---

## 9. Dashboard

| Método | Ruta | Roles | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/dashboard/indicadores` | ADMIN, COORDINADOR | Resumen del rango. |
| GET | `/dashboard/carga-tecnicos` | ADMIN, COORDINADOR | Carga y capacidad por técnico. |
| GET | `/dashboard/evolucion` | ADMIN, COORDINADOR | Serie creadas vs. resueltas. |
| GET | `/dashboard/mi-resumen` | TECNICO, CLIENTE | Resumen propio. |

Query común: `from` y `to` (`YYYY-MM-DD`, obligatorios, rango máximo 366 días), `granularity`
(`day` | `week`, por defecto `day`), `clientId` y `categoryId` opcionales.

**Indicadores**

```json
{
  "data": {
    "range": { "from": "2026-12-01", "to": "2026-12-08" },
    "byStatus": [{ "status": "EN_PROCESO", "count": 12 }],
    "byPriority": [{ "priority": "CRITICA", "count": 4 }],
    "technicianLoad": [
      { "technicianId": "...", "fullName": "Luis Vera", "active": 2, "capacity": 5 }
    ],
    "avgResolutionHours": 6.4,
    "slaCompliance": { "within": 18, "total": 20, "percentage": 90 },
    "overdue": 2,
    "evolution": [
      { "date": "2026-12-01", "created": 5, "resolved": 3 }
    ]
  }
}
```

`avgResolutionHours` mide horas de reloj entre creación y resolución, descontando los minutos en
pausa. `slaCompliance` cuenta las solicitudes resueltas dentro de plazo sobre el total de solicitudes
del rango.

---

## 10. Salud y documentación

| Método | Ruta | Auth | Descripción |
| :--- | :--- | :--- | :--- |
| GET | `/health` | No | Estado del servicio y de la base. |
| GET | `/openapi.json` | No | Documento OpenAPI 3.1. |
| GET | `/docs` | No | Swagger UI (solo fuera de producción). |

**Health**

```json
{
  "status": "UP",
  "db": "UP",
  "uptime": 1234.56,
  "version": "1.0.0",
  "service": "servigest-api",
  "timestamp": "2026-12-08T15:00:00.000Z"
}
```

Si la base no responde, `status` y `db` pasan a `DOWN` y el código HTTP es `503`.

---

## 11. Códigos de error

| Código | HTTP | Significado |
| :--- | :--- | :--- |
| `CREDENCIALES_INVALIDAS` | 401 | Correo o contraseña incorrectos. |
| `USUARIO_INACTIVO` | 401 | Usuario deshabilitado. |
| `DEMASIADOS_INTENTOS` | 401/429 | Cuenta bloqueada o límite de intentos excedido. |
| `TOKEN_INVALIDO` | 401 | Cabecera ausente, esquema incorrecto, token inválido o expirado. |
| `REFRESH_INVALIDO` | 401 | Refresh token ausente, no reconocido o expirado. |
| `SIN_PERMISO` | 403 | Rol no autorizado para la acción. |
| `SIN_ASIGNACION` | 403 | El técnico no es el asignado. |
| `RECURSO_NO_ENCONTRADO` | 404 | Recurso inexistente o no visible para el cliente/técnico. |
| `EMAIL_DUPLICADO` | 409 | Correo ya registrado. |
| `CLIENTE_DUPLICADO` | 409 | RUC o cliente duplicado. |
| `ENTIDAD_EN_USO` | 409 | Registro referenciado o clave única duplicada. |
| `CONFLICTO_VERSION` | 409 | Otro usuario modificó el registro. |
| `TRANSICION_INVALIDA` | 409 | Acción no permitida desde el estado actual. |
| `SOLICITUD_CERRADA` | 409 | Solicitud cerrada sin reapertura autorizada. |
| `ASIGNACION_VIGENTE` | 409 | Ya existe una asignación vigente incompatible. |
| `TECNICO_NO_DISPONIBLE` | 409 | Técnico no disponible. |
| `ESPECIALIDAD_INCOMPATIBLE` | 409 | El técnico no cubre la especialidad de la categoría. |
| `CARGA_EXCEDIDA` | 409 | El técnico alcanzó su carga máxima. |
| `TECNICO_SIN_ESPECIALIDAD` | 422 | Técnico sin especialidades configuradas. |
| `RESOLUCION_REQUERIDA` | 422 | Falta resolución documentada (≥ 30). |
| `MOTIVO_REQUERIDO` | 422 | Falta motivo obligatorio. |
| `VALIDACION_FALLIDA` | 422 | Cuerpo/consulta inválidos (Zod o JSON malformado). |
| `ADJUNTO_INVALIDO` | 422 | Archivo demasiado grande o no procesable. |
| `RANGO_INVALIDO` | 400 | Rango de fechas inválido o mayor a 366 días. |
| `PASSWORD_DEBIL` | 422 | Contraseña fuera de política. |
| `SEDE_NO_ENCONTRADA` | 404 | Sede inexistente o inactiva. |
| `SEDE_NO_PERTENECE_AL_CLIENTE` | 422 | La sede no pertenece al cliente del actor. |
| `CATEGORIA_INVALIDA` | 422 | Categoría inexistente o inactiva. |
| `EQUIPO_INVALIDO` | 422 | Equipo inexistente o de otra sede. |
| `ERROR_INTERNO` | 500 | Error inesperado; revisar logs por `requestId`. |

### 11.1 Ejemplo de error de validación

```json
{
  "error": {
    "code": "VALIDACION_FALLIDA",
    "message": "La solicitud contiene campos inválidos.",
    "details": [
      { "field": "description", "issue": "La descripción debe tener al menos 20 caracteres" }
    ],
    "requestId": "b0e7b4c2-6f5d-4a54-9f39-7a4c1c0e2d11"
  }
}
```

---

## 12. Ejemplo de flujo completo

```powershell
$api = 'http://localhost:3000/api'

# 1. Login del cliente
$login = Invoke-RestMethod -Method Post -Uri "$api/auth/login" -ContentType 'application/json' `
  -Body (@{ email = 'cliente@servigest.ec'; password = 'ServiGest2026*' } | ConvertTo-Json)
$token = $login.data.accessToken
$headers = @{ Authorization = "Bearer $token" }

# 2. Crear solicitud
$nueva = Invoke-RestMethod -Method Post -Uri "$api/solicitudes" -Headers $headers `
  -ContentType 'application/json' -Body (@{
    siteId      = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
    assetId     = 'e1111111-1111-1111-1111-111111111111'
    categoryId  = 3
    priority    = 'CRITICA'
    description = 'Falla crítica del servidor principal. Se requiere atención inmediata.'
  } | ConvertTo-Json)

# 3. Consultar detalle
Invoke-RestMethod -Uri "$api/solicitudes/$($nueva.data.id)" -Headers $headers
```
