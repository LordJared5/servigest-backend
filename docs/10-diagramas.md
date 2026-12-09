# 10 — Diagramas

Todos los diagramas de este documento son archivos **`.drawio`** editables, guardados en
[`docs/diagramas/`](diagramas/). Describen el **estado real del código**: si cambias rutas, tablas,
capas o flujos, actualiza el `.drawio` correspondiente.

## Cómo abrirlos

| Herramienta | Cómo |
| :--- | :--- |
| draw.io Desktop | `File → Open…` y selecciona el `.drawio`. |
| diagrams.net (web) | Abre <https://app.diagrams.net> y arrastra el archivo. |
| VS Code | Instala la extensión **Draw.io Integration** y haz doble clic en el `.drawio`. |
| GitHub/GitLab | No renderizan `.drawio` de forma nativa; usa el enlace al archivo y ábrelo en draw.io. |

> Si necesitas una vista previa en el repositorio, exporta el diagrama a **SVG** y guárdalo junto al
> `.drawio` con el mismo nombre. El SVG es generado, no se edita a mano.

## Índice

| # | Diagrama | Tipo | Archivo |
| :--- | :--- | :--- | :--- |
| 1 | Contexto (C4 nivel 1) | Contexto | [`01-contexto.drawio`](diagramas/01-contexto.drawio) |
| 2 | Contenedores (C4 nivel 2) | Contenedores | [`02-contenedores.drawio`](diagramas/02-contenedores.drawio) |
| 3 | Componentes internos (C4 nivel 3) | Componentes | [`03-componentes.drawio`](diagramas/03-componentes.drawio) |
| 4 | Estructura de un módulo | Componentes | [`04-estructura-modulo.drawio`](diagramas/04-estructura-modulo.drawio) |
| 5 | Despliegue | Despliegue | [`05-despliegue.drawio`](diagramas/05-despliegue.drawio) |
| 6 | Inicio de sesión | Secuencia | [`06-secuencia-login.drawio`](diagramas/06-secuencia-login.drawio) |
| 7 | Renovación y cierre de sesión | Secuencia | [`07-secuencia-refresh.drawio`](diagramas/07-secuencia-refresh.drawio) |
| 8 | Registro de una solicitud | Secuencia | [`08-secuencia-crear-solicitud.drawio`](diagramas/08-secuencia-crear-solicitud.drawio) |
| 9 | Asignación o reasignación de técnico | Secuencia | [`09-secuencia-asignar-tecnico.drawio`](diagramas/09-secuencia-asignar-tecnico.drawio) |
| 10 | Resolver y cerrar una solicitud | Secuencia | [`10-secuencia-resolver-cerrar.drawio`](diagramas/10-secuencia-resolver-cerrar.drawio) |
| 11 | Notificaciones en tiempo real (SSE) | Secuencia | [`11-secuencia-sse.drawio`](diagramas/11-secuencia-sse.drawio) |
| 12 | Ciclo de vida de una solicitud | Flujo / actividad | [`12-flujo-ciclo-vida.drawio`](diagramas/12-flujo-ciclo-vida.drawio) |
| 13 | Cálculo del SLA en horas laborables | Flujo / actividad | [`13-flujo-sla.drawio`](diagramas/13-flujo-sla.drawio) |
| 14 | Decisión de asignación de técnico | Flujo / actividad | [`14-flujo-asignacion.drawio`](diagramas/14-flujo-asignacion.drawio) |
| 15 | Casos de uso por actor | Casos de uso | [`15a-cliente`](diagramas/15a-casos-uso-cliente.drawio) · [`15b-tecnico`](diagramas/15b-casos-uso-tecnico.drawio) · [`15c-coordinador`](diagramas/15c-casos-uso-coordinador.drawio) · [`15d-administrador`](diagramas/15d-casos-uso-administrador.drawio) |
| 16 | Entidad-relación | ER | [`16-modelo-er.drawio`](diagramas/16-modelo-er.drawio) |
| 17 | Clases del módulo de solicitudes | Clases | [`17-clases-solicitudes.drawio`](diagramas/17-clases-solicitudes.drawio) |
| 18 | Componentes por capa | Componentes | [`18-componentes-por-capa.drawio`](diagramas/18-componentes-por-capa.drawio) |

---

## 1. Diagrama de contexto (C4 nivel 1)

[`diagramas/01-contexto.drawio`](diagramas/01-contexto.drawio)

Muestra quién usa el sistema y con qué sistemas externos habla: los cuatro roles
(`CLIENTE`, `TECNICO`, `COORDINADOR`, `ADMIN`), el frontend React, la API, PostgreSQL en Supabase,
el servidor SMTP y el almacenamiento local de adjuntos. El navegador nunca accede a la base de
datos: todo pasa por la API.

## 2. Diagrama de contenedores y componentes (C4 nivel 2-3)

### 2.1 Contenedores

[`diagramas/02-contenedores.drawio`](diagramas/02-contenedores.drawio)

Separa el build estático de `servigest-web` en Vercel, el contenedor de la API en Render y
PostgreSQL 16 en Supabase. Incluye los protocolos: HTTPS/JSON/SSE entre navegador y API, y
Prisma con TLS entre API y base de datos.

### 2.2 Componentes internos

[`diagramas/03-componentes.drawio`](diagramas/03-componentes.drawio)

Vista de las capas `presentation`, `modules`, `domain`, `infrastructure` y `packages/shared`, con
las dependencias reales entre middlewares, controladores, servicios, repositorios, motor de SLA,
máquina de estados, SSE, correo y Prisma.

### 2.3 Estructura de un módulo

[`diagramas/04-estructura-modulo.drawio`](diagramas/04-estructura-modulo.drawio)

Patrón común `routes → controller → service → repository → PostgreSQL`. El servicio es el único
que consume `domain/` y los servicios de infraestructura (SSE, correo, storage). Excepción
deliberada: `attachments` usa `attachments.storage.ts` para abstraer el driver, y `dashboard`
solo tiene lectura.

## 3. Diagrama de despliegue

[`diagramas/05-despliegue.drawio`](diagramas/05-despliegue.drawio)

Topología de producción: navegador → Vercel (estático) → Render (contenedor Docker con
`docker-entrypoint.sh` y `prisma migrate deploy`) → *session pooler* IPv4 de Supabase → PostgreSQL.
Incluye SMTP, el volumen `/app/storage` y la advertencia de que un disco efímero pierde los
adjuntos en cada redeploy.

## 4. Diagramas de secuencia

### 4.1 Inicio de sesión

[`diagramas/06-secuencia-login.drawio`](diagramas/06-secuencia-login.drawio)

`POST /api/auth/login` → búsqueda del usuario → verificación bcrypt → registro del intento →
emisión del access token (15 min) y del refresh token (7 días, cookie `HttpOnly`). El bloque
`alt` recoge los casos de usuario inexistente, inactivo, bloqueado, contraseña incorrecta y éxito.

### 4.2 Renovación y cierre de sesión

[`diagramas/07-secuencia-refresh.drawio`](diagramas/07-secuencia-refresh.drawio)

Rotación del refresh token en `POST /api/auth/refresh`: se revoca el token actual, se crea uno
nuevo y se detecta el reuso de un token revocado (se cierran todas las sesiones). Incluye
`POST /api/auth/logout` y la eliminación de la cookie.

### 4.3 Registro de una solicitud

[`diagramas/08-secuencia-crear-solicitud.drawio`](diagramas/08-secuencia-crear-solicitud.drawio)

`POST /api/solicitudes` dentro de una transacción: validación Zod, comprobación de categoría,
sede y equipo, generación del código `SOL-AAAAMM-NNNNN`, cálculo de `dueAt` con el motor de SLA,
inserción de solicitud e historial, notificaciones y publicación SSE. Devuelve `201 { data }`.

### 4.4 Asignación o reasignación de técnico

[`diagramas/09-secuencia-asignar-tecnico.drawio`](diagramas/09-secuencia-asignar-tecnico.drawio)

`POST /api/solicitudes/:id/asignaciones`: bloqueo optimista por `version`, validación de técnico,
disponibilidad, especialidad y carga, cierre de la asignación anterior y creación de la nueva
`VIGENTE`. El bloque `alt` lista los errores `409`/`422` posibles.

### 4.5 Resolver y cerrar una solicitud

[`diagramas/10-secuencia-resolver-cerrar.drawio`](diagramas/10-secuencia-resolver-cerrar.drawio)

Dos transiciones encadenadas: `resolver` (`EN_PROCESO → RESUELTA`, resolución ≥ 30) y `cerrar`
(`RESUELTA → CERRADA`), cada una con su transacción, historial, notificaciones y validación de la
máquina de estados.

### 4.6 Notificaciones en tiempo real (SSE)

[`diagramas/11-secuencia-sse.drawio`](diagramas/11-secuencia-sse.drawio)

`GET /api/notificaciones/stream` con `Last-Event-ID`: registro del cliente en `CentroSse`,
evento `ready`, `ping` cada 25 s y entrega de eventos. Después se marcan como leídas y se consulta
el historial por REST.

## 5. Diagramas de flujo / actividad

### 5.1 Ciclo de vida de una solicitud

[`diagramas/12-flujo-ciclo-vida.drawio`](diagramas/12-flujo-ciclo-vida.drawio)

Recorrido completo `REGISTRADA → APROBADA → ASIGNADA → EN_PROCESO → RESUELTA → CERRADA`, con las
ramas de cancelación, pausa por información pendiente, reapertura de trabajo y reapertura desde
`CERRADA`.

### 5.2 Cálculo del SLA

[`diagramas/13-flujo-sla.drawio`](diagramas/13-flujo-sla.drawio)

Cálculo en horas laborables (08:00–13:00 y 14:00–17:00, lunes a viernes, UTC-5, feriados
excluidos): días no laborables, almuerzo, bloques consumidos y pausa/reanudación por
`PENDIENTE_INFO`.

### 5.3 Decisión de asignación de técnico

[`diagramas/14-flujo-asignacion.drawio`](diagramas/14-flujo-asignacion.drawio)

Árbol de decisión con el orden real de validaciones y sus códigos: `409 CONFLICTO_VERSION`,
`404 RECURSO_NO_ENCONTRADO`, `409 TECNICO_NO_DISPONIBLE`, `409 ESPECIALIDAD_INCOMPATIBLE`,
`409 CARGA_EXCEDIDA`, `409 ASIGNACION_VIGENTE` y `422 MOTIVO_REQUERIDO`.

---

## 6. Diagrama de casos de uso

El diagrama se separó por actor para mantener cada vista limpia y sin cruces:

- [`diagramas/15a-casos-uso-cliente.drawio`](diagramas/15a-casos-uso-cliente.drawio)
- [`diagramas/15b-casos-uso-tecnico.drawio`](diagramas/15b-casos-uso-tecnico.drawio)
- [`diagramas/15c-casos-uso-coordinador.drawio`](diagramas/15c-casos-uso-coordinador.drawio)
- [`diagramas/15d-casos-uso-administrador.drawio`](diagramas/15d-casos-uso-administrador.drawio)

Resumen de capacidades por actor. «Autenticarse» y «recibir notificaciones» aplican a todos los
roles.

| Caso de uso | Endpoint principal |
| :--- | :--- |
| Iniciar sesión | `POST /api/auth/login` |
| Recuperar contraseña | `POST /api/auth/forgot-password` · `POST /api/auth/reset-password` |
| Registrar solicitud | `POST /api/solicitudes` |
| Consultar solicitudes | `GET /api/solicitudes` · `GET /api/solicitudes/:id` |
| Cancelar / cerrar | `PATCH /api/solicitudes/:id/estado` (`cancelar`, `cerrar`) |
| Adjuntar evidencia | `POST /api/solicitudes/:id/adjuntos` |
| Aprobar | `PATCH /api/solicitudes/:id/estado` (`aprobar`) |
| Asignar / reasignar | `POST /api/solicitudes/:id/asignaciones` |
| Reabrir | `POST /api/solicitudes/:id/reabrir` |
| Iniciar / solicitar info / resolver | `PATCH /api/solicitudes/:id/estado` |
| Ver panel | `GET /api/dashboard/*` |
| Gestionar usuarios | `/api/usuarios/*` |
| Gestionar clientes, sedes y equipos | `/api/clientes/*`, `/api/sedes/*`, `/api/equipos/*` |
| Gestionar catálogos y parámetros | `/api/especialidades`, `/api/categorias-servicio`, `/api/parametros`, `/api/feriados` |
| Recibir notificaciones | `GET /api/notificaciones/stream` · `GET /api/notificaciones` |

Detalle de permisos por endpoint en [01 - API](01-api.md).

## 7. Diagrama entidad-relación

[`diagramas/16-modelo-er.drawio`](diagramas/16-modelo-er.drawio)

Esquema relacional completo según `prisma/schema.prisma`. El diagrama muestra los campos
relevantes; el diccionario campo a campo está en [02 - Modelo de datos](02-modelo-datos.md).

**Convenciones**

- PK/FK/UK se indican solo en los campos clave; los índices completos están en
  [02 - Modelo de datos](02-modelo-datos.md#212-service_requests).
- `technician_specialties` usa clave primaria compuesta `(technician_id, specialty_id)`.
- Las bajas son lógicas (`status`): no se borran filas referenciadas.
- `request_history` es de solo inserción; `service_requests.version` implementa bloqueo optimista.

## 8. Diagrama de clases

### 8.1 Clases del módulo de solicitudes

[`diagramas/17-clases-solicitudes.drawio`](diagramas/17-clases-solicitudes.drawio)

Responsabilidades de `ControladorSolicitudes`, `ServicioSolicitudes`, la interfaz
`IRepositorioSolicitudes`, `RepositorioSolicitudesPrisma`, `MotorSla`, `Transiciones` y
`ErrorDominio`. El resto de módulos repite el patrón `controller → service → repository`.

### 8.2 Componentes por capa

[`diagramas/18-componentes-por-capa.drawio`](diagramas/18-componentes-por-capa.drawio)

Agrupación de archivos reales en `presentation`, `modules`, `domain`, `infrastructure` y
`packages/shared`, con las dependencias permitidas entre capas.

## 9. Mantenimiento de los diagramas

- **Fuente de verdad:** el código. Antes de editar un diagrama, confirma rutas, esquema Prisma,
  transiciones y cálculos de SLA en `src/` y `prisma/schema.prisma`.
- **Cambios que obligan a actualizar diagramas:**
  - nueva ruta, módulo, capa o servicio externo;
  - nueva tabla, columna o relación en Prisma;
  - cambio en `TRANSICIONES`, roles o campos obligatorios;
  - cambio en el cálculo de `dueAt`, jornada, feriados o pausas;
  - cambio en el despliegue (Render, Vercel, Supabase, storage, SMTP).
- **Edición:** abre el `.drawio`, modifica y guarda. Mantén el XML sin comprimir para que los
  diffs sean legibles.
- **Validación:** el archivo debe abrir sin errores en draw.io y el XML debe estar bien formado.
  Puedes comprobarlo con:

  ```bash
  python -c "import xml.dom.minidom,glob;[xml.dom.minidom.parse(f) for f in glob.glob('docs/diagramas/*.drawio')]"
  ```

- **Enlaces:** si renombras un `.drawio`, actualiza el índice de este documento y las referencias
  desde `README.md`, `docs/README.md`, `01-api.md`, `02-modelo-datos.md`, `03-reglas-negocio.md`,
  `04-operacion.md` y `06-despliegue-ci-cd.md`.
- **Vista previa opcional:** exporta a SVG con `File → Export as → SVG` y guarda
  `NN-nombre.svg` junto al `.drawio`. No edites el SVG a mano.
