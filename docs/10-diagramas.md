# 10 — Diagramas

Colección de diagramas del backend en **Mermaid**, renderizables en GitHub, GitLab, VS Code
(extensión *Markdown Preview Mermaid Support*) y la mayoría de visores Markdown modernos.

Los diagramas describen el **estado real del código**. Si cambias rutas, tablas, capas o flujos,
actualiza el diagrama correspondiente en el mismo cambio.

| Sección | Diagrama | Para qué sirve |
| :--- | :--- | :--- |
| [1](#1-diagrama-de-contexto-c4-nivel-1) | Contexto (C4 nivel 1) | Ubicar el sistema, actores y servicios externos. |
| [2](#2-diagrama-de-contenedores-y-componentes-c4-nivel-23) | Contenedores y componentes (C4 nivel 2–3) | Entender la arquitectura interna. |
| [3](#3-diagrama-de-despliegue) | Despliegue | Ver dónde corre cada pieza en producción. |
| [4](#4-diagramas-de-secuencia) | Secuencia | Orden de mensajes en flujos concretos. |
| [5](#5-diagramas-de-flujo--actividad) | Flujo / actividad | Pasos, decisiones y bifurcaciones del negocio. |
| [6](#6-diagrama-de-casos-de-uso) | Casos de uso | Qué puede hacer cada actor. |
| [7](#7-diagrama-entidad-relación) | Entidad-relación (ER) | Tablas, campos y relaciones. |
| [8](#8-diagrama-de-clases) | Clases / componentes | Responsabilidades y dependencias del código. |

---

## 1. Diagrama de contexto (C4 nivel 1)

Muestra **quién usa** el sistema y **con qué servicios externos** se comunica. El backend no habla
directamente con la base desde el navegador: todo pasa por la API.

```mermaid
flowchart LR
    subgraph USUARIOS["Usuarios"]
        CLI["Cliente"]
        TEC["Técnico"]
        COO["Coordinador"]
        ADM["Administrador"]
    end

    WEB["Frontend Web<br/>React + Vite<br/>Vercel"]
    API["ServiGest API<br/>Node.js + Express<br/>Render"]
    DB[("PostgreSQL 16<br/>Supabase")]
    MAIL["Servidor SMTP"]
    FS[("Almacenamiento local<br/>/app/storage")]

    CLI --> WEB
    TEC --> WEB
    COO --> WEB
    ADM --> WEB

    WEB -->|"HTTPS · JSON / SSE"| API
    API -->|"Prisma · TLS"| DB
    API -->|"SMTP 587"| MAIL
    API -->|"Lee y escribe adjuntos"| FS
```

**Lectura rápida**

- Los cuatro roles entran por el **frontend web**; ninguno accede a la base directamente.
- La API es el **único punto de entrada** al dominio y a los datos.
- La base es PostgreSQL administrado (Supabase).
- El correo saliente (recuperación de contraseña) depende de un SMTP externo; si no está configurado,
  el sistema opera sin enviar correos.
- Los adjuntos viven en el sistema de archivos del contenedor (ver [ADR-0009](adr/0009-almacenamiento-local-adjuntos.md)).

---

## 2. Diagrama de contenedores y componentes (C4 nivel 2–3)

### 2.1 Contenedores

```mermaid
flowchart LR
    subgraph CLIENTE["Cliente"]
        BROWSER["Navegador<br/>SPA React"]
    end

    subgraph VERCEL["Vercel"]
        WEB["servigest-web<br/>build estático"]
    end

    subgraph RENDER["Render · Docker"]
        API["servigest-api<br/>Express + TypeScript"]
    end

    subgraph SUPABASE["Supabase"]
        PG[("PostgreSQL 16<br/>Session pooler")]
    end

    BROWSER -->|"HTTPS"| WEB
    BROWSER -->|"HTTPS · API + SSE"| API
    WEB -->|"VITE_API_URL"| API
    API -->|"Prisma · TLS · IPv4"| PG
```

### 2.2 Componentes internos

La dependencia apunta hacia adentro: presentación → módulos → dominio. La infraestructura implementa
los detalles (Prisma, correo, logging, SSE).

```mermaid
flowchart TB
    subgraph PRESENTACION["presentation"]
        MW["Middlewares<br/>auth · request-id · rate-limit · error-handler"]
        RUTAS["Rutas Express<br/>/api/*"]
        HEALTH["/api/health<br/>/api/openapi.json"]
    end

    subgraph MODULOS["modules · controller → service → repository"]
        AUTH["auth"]
        USERS["users"]
        CLIENTS["clients"]
        TECHS["technicians"]
        CATS["catalogs"]
        REQS["requests"]
        ATTS["attachments"]
        NOTIF["notifications"]
        DASH["dashboard"]
    end

    subgraph DOMINIO["domain · reglas puras"]
        SM["Máquina de estados<br/>transitions.ts"]
        SLA["Motor SLA<br/>sla-engine.ts"]
        ERR["ErrorDominio"]
    end

    subgraph INFRA["infrastructure"]
        PRISMA["Prisma Client"]
        LOG["pino / http-logger"]
        MAILER["Nodemailer"]
        SSE["CentroSse"]
        STORAGE["Almacenamiento local"]
    end

    SHARED["packages/shared<br/>Zod + tipos + enums + errores"]

    RUTAS --> MW
    RUTAS --> AUTH & USERS & CLIENTS & TECHS & CATS & REQS & ATTS & NOTIF & DASH
    HEALTH --> PRISMA

    AUTH --> PRISMA
    USERS --> PRISMA
    CLIENTS --> PRISMA
    TECHS --> PRISMA
    CATS --> PRISMA
    REQS --> PRISMA
    ATTS --> PRISMA
    NOTIF --> PRISMA
    DASH --> PRISMA

    REQS --> SM
    REQS --> SLA
    REQS -.-> ERR
    REQS --> SSE
    NOTIF --> SSE
    AUTH --> MAILER
    ATTS --> STORAGE
    LOG -.-> RUTAS

    MODULOS -.-> SHARED
    DOMINIO -.-> SHARED
```

### 2.3 Estructura de un módulo

Todos los módulos siguen el mismo patrón. `routes` define rutas y roles, `controller` valida con Zod,
`service` aplica reglas y transacciones, y `repository` habla con Prisma.

```mermaid
flowchart LR
    RUTA["*.routes.ts<br/>rutas + roles + autenticación"]
    CTRL["*.controller.ts<br/>Zod + traducción HTTP"]
    SVC["*.service.ts<br/>reglas + transacciones"]
    REPO["*.repository.ts<br/>Prisma"]
    DB[("PostgreSQL")]

    DOM["domain/<br/>SLA · transiciones"]
    SSE["CentroSse"]
    MAIL["Mailer"]
    STORE["Storage local"]

    RUTA --> CTRL --> SVC --> REPO --> DB
    SVC --> DOM
    SVC --> SSE
    SVC --> MAIL
    SVC --> STORE
```

> Excepción deliberada: `attachments` usa `attachments.storage.ts` para abstraer el driver de
> almacenamiento, y `dashboard` solo tiene lectura.

---

## 3. Diagrama de despliegue

Producción de referencia: **Vercel** (frontend) + **Render** (API en Docker) + **Supabase**
(PostgreSQL). El plan Free de Render no tiene `preDeployCommand`, por eso las migraciones corren al
arrancar el contenedor.

```mermaid
flowchart TB
    subgraph USUARIO["Dispositivo del usuario"]
        BROWSER["Navegador<br/>SPA React"]
    end

    subgraph VERCEL["Vercel · CDN"]
        WEB["servigest-web<br/>HTML + JS + CSS"]
    end

    subgraph RENDER["Render · Web Service Docker · plan Free"]
        API["Contenedor servigest-api<br/>Node 20 · escucha en 0.0.0.0:$PORT"]
        ENTRY["docker-entrypoint.sh<br/>prisma migrate deploy"]
        VOL[("/app/storage<br/>disco efímero")]
    end

    subgraph SUPABASE["Supabase"]
        POOLER["Session pooler<br/>IPv4 · puerto 5432"]
        PG[("PostgreSQL 16")]
        POOLER --> PG
    end

    SMTP["Proveedor SMTP"]

    BROWSER -->|"HTTPS"| WEB
    BROWSER -->|"HTTPS · JSON + SSE"| API
    WEB -->|"fetch VITE_API_URL"| API
    ENTRY -->|"migra antes de arrancar"| API
    API -->|"TLS · DATABASE_URL"| POOLER
    API -->|"TLS 587"| SMTP
    API -->|"adjuntos"| VOL
```

**Notas de operación**

- El contenedor escucha en `0.0.0.0` y usa el `PORT` que inyecta Render.
- `NODE_OPTIONS=--dns-result-order=ipv4first` fuerza IPv4 hacia el pooler de Supabase.
- `/app/storage` es **efímero** en Render: se pierde en cada redeploy si no se monta un disco
  persistente. Para producción real, planifica S3 u objeto ([ADR-0009](adr/0009-almacenamiento-local-adjuntos.md)).
- El healthcheck de Render apunta a `/api/health`.
- Detalle completo en [06 — Despliegue y CI/CD](06-despliegue-ci-cd.md).

---

## 4. Diagramas de secuencia

### 4.1 Inicio de sesión

```mermaid
sequenceDiagram
    autonumber
    actor U as Usuario
    participant W as Frontend Web
    participant C as ControladorAuth
    participant S as ServicioAutenticacion
    participant R as RepositorioAutenticacion
    participant DB as PostgreSQL
    participant X as Crypto bcrypt/JWT

    U->>W: correo + contraseña
    W->>C: POST /api/auth/login
    C->>C: Zod parse
    C->>S: iniciarSesion(email, password)
    S->>R: buscarUsuarioPorCorreo(email)
    R->>DB: SELECT users
    DB-->>R: usuario o null
    R-->>S: usuario

    alt Usuario inexistente
        S-->>C: 401 CREDENCIALES_INVALIDAS
        C-->>W: 401
    else Usuario inactivo
        S-->>C: 403 USUARIO_INACTIVO
        C-->>W: 403
    else Cuenta bloqueada
        S-->>C: 429 DEMASIADOS_INTENTOS
        C-->>W: 429
    else Usuario activo
        S->>X: verifyPassword
        alt Contraseña incorrecta
            S->>R: incrementarIntentosFallidos
            Note over S,R: 5 intentos → bloqueo 15 min
            S-->>C: 401 CREDENCIALES_INVALIDAS
            C-->>W: 401
        else Contraseña correcta
            S->>R: registrarInicioSesionExitoso
            S->>X: signJwt access 15 min
            S->>X: generateRefreshToken
            S->>R: crearTokenRefresco SHA-256
            R->>DB: INSERT refresh_tokens
            S-->>C: accessToken + refreshToken + perfil
            C-->>W: 200 data + Set-Cookie refresh_token HttpOnly
        end
    end
```

### 4.2 Renovación y cierre de sesión

```mermaid
sequenceDiagram
    autonumber
    participant W as Frontend Web
    participant C as ControladorAuth
    participant S as ServicioAutenticacion
    participant R as RepositorioAutenticacion
    participant DB as PostgreSQL

    W->>C: POST /api/auth/refresh con cookie refresh_token
    C->>S: refrescar(rawRefreshToken)
    S->>R: buscarTokenRefresco(SHA-256)
    R->>DB: SELECT refresh_tokens
    DB-->>R: registro

    alt Token no existe
        S-->>C: 401 REFRESH_INVALIDO
    else Token revocado (reuso)
        S->>R: revocarTodosTokensRefresco(userId)
        S-->>C: 401 REFRESH_INVALIDO
        Note over S: Se invalidan todas las sesiones del usuario
    else Token expirado
        S-->>C: 401 REFRESH_INVALIDO
    else Token vigente
        S->>R: revocarTokenRefresco(actual)
        S->>R: crearTokenRefresco(nuevo)
        R->>DB: UPDATE + INSERT
        S-->>C: nuevo accessToken + refreshToken
        C-->>W: 200 + nueva cookie
    end

    W->>C: POST /api/auth/logout
    C->>S: cerrarSesion(rawRefreshToken)
    S->>R: revocarTokenRefresco
    C-->>W: 204 + cookie expirada
```

### 4.3 Registro de una solicitud

```mermaid
sequenceDiagram
    autonumber
    actor C as Cliente
    participant W as Frontend Web
    participant A as Middleware auth
    participant CT as ControladorSolicitudes
    participant S as ServicioSolicitudes
    participant R as RepositorioSolicitudes
    participant DB as PostgreSQL
    participant SLA as MotorSla
    participant N as Notificaciones
    participant SSE as CentroSse

    C->>W: completa el formulario
    W->>A: POST /api/solicitudes con Bearer
    A->>A: valida JWT firma, iss y aud
    A->>CT: req.user
    CT->>CT: Zod parse esquemaCrearSolicitud
    CT->>S: crearSolicitud(input, actor)
    S->>R: transaction
    R->>DB: BEGIN
    S->>R: buscarCategoria / buscarSede / buscarEquipo
    R->>DB: SELECT
    S->>S: valida categoría activa, sede activa, alcance del cliente y equipo de la sede
    S->>R: siguienteCodigoSolicitud(periodo)
    R->>DB: UPDATE request_code_sequences
    S->>SLA: calcularFechaVencimiento(now, prioridad)
    SLA-->>S: dueAt
    S->>R: crearSolicitud
    R->>DB: INSERT service_requests
    S->>R: crearHistorial CREACION
    R->>DB: INSERT request_history
    S->>N: notificar creador y coordinación
    N->>DB: INSERT notifications
    R->>DB: COMMIT
    S->>SSE: publicar eventos
    SSE-->>W: event notification
    S-->>CT: detalle
    CT-->>W: 201 data
```

### 4.4 Asignación o reasignación de técnico

```mermaid
sequenceDiagram
    autonumber
    actor CO as Coordinador
    participant W as Frontend Web
    participant CT as ControladorSolicitudes
    participant S as ServicioSolicitudes
    participant R as RepositorioSolicitudes
    participant DB as PostgreSQL
    participant N as Notificaciones
    participant SSE as CentroSse

    CO->>W: elige técnico
    W->>CT: POST /api/solicitudes/:id/asignaciones
    CT->>CT: Zod parse
    CT->>S: asignarTecnico(id, input, actor)
    S->>R: transaction
    R->>DB: SELECT ... FOR UPDATE service_requests

    alt Versión desactualizada
        S-->>CT: 409 CONFLICTO_VERSION
    else Estado no asignable
        S-->>CT: 409 TRANSICION_INVALIDA
    else
        S->>R: buscarTecnico + especialidades + carga
        R->>DB: SELECT technicians y COUNT asignaciones
        alt No disponible
            S-->>CT: 409 TECNICO_NO_DISPONIBLE
        else Sin especialidad
            S-->>CT: 409 ESPECIALIDAD_INCOMPATIBLE
        else Carga llena
            S-->>CT: 409 CARGA_EXCEDIDA
        else Válido
            S->>R: cerrarAsignacionAnterior si existe
            R->>DB: UPDATE request_assignments FINALIZADA
            S->>R: crearAsignacion VIGENTE
            R->>DB: INSERT request_assignments
            S->>R: actualizarSolicitud ASIGNADA + version+1
            R->>DB: UPDATE service_requests
            S->>R: crearHistorial ASIGNACION o REASIGNACION
            R->>DB: INSERT request_history
            S->>N: notificar técnico, creador y técnico anterior
            N->>DB: INSERT notifications
            R->>DB: COMMIT
            S->>SSE: publicar
            S-->>CT: asignación
            CT-->>W: 201 data
        end
    end
```

### 4.5 Resolver y cerrar una solicitud

```mermaid
sequenceDiagram
    autonumber
    actor T as Técnico
    actor C as Cliente
    participant W as Frontend Web
    participant CT as ControladorSolicitudes
    participant S as ServicioSolicitudes
    participant SM as Máquina de estados
    participant R as RepositorioSolicitudes
    participant DB as PostgreSQL
    participant N as Notificaciones

    T->>W: resolución de al menos 30 caracteres + version
    W->>CT: PATCH /api/solicitudes/:id/estado action=resolver
    CT->>S: cambiarEstado(id, input, actor)
    S->>R: transaction + SELECT ... FOR UPDATE
    S->>SM: validarTransicion(request, input, actor)
    Note over SM: Orden: versión → acción → estado → rol → alcance → asignación → campos
    SM-->>S: EN_PROCESO → RESUELTA
    S->>R: actualizarSolicitud resolvedAt, resolution, version+1
    S->>R: crearHistorial TRANSICION
    R->>DB: UPDATE + INSERT
    S->>N: notificar cliente y coordinación
    R->>DB: COMMIT
    CT-->>W: 200 data

    C->>W: revisa y confirma el cierre
    W->>CT: PATCH /api/solicitudes/:id/estado action=cerrar
    CT->>S: cambiarEstado(id, input, actor)
    S->>SM: validarTransicion
    Note over SM: RESUELTA con resolución previa mayor o igual a 30
    S->>R: cerrarAsignacionVigente + closedAt + version+1
    S->>R: crearHistorial TRANSICION
    R->>DB: UPDATE + INSERT + COMMIT
    CT-->>W: 200 data
```

### 4.6 Notificaciones en tiempo real (SSE)

```mermaid
sequenceDiagram
    autonumber
    actor U as Usuario
    participant W as Frontend Web
    participant A as Middleware auth
    participant CT as ControladorNotificaciones
    participant SSE as CentroSse
    participant DB as PostgreSQL

    U->>W: abre la aplicación
    W->>A: GET /api/notificaciones/stream con Bearer y Last-Event-ID
    A->>CT: req.user
    CT->>SSE: registrar cliente userId, res, lastEventId
    SSE-->>W: event ready

    loop Cada 25 segundos
        SSE-->>W: ping
    end

    Note over SSE: Otro módulo publica una notificación
    SSE-->>W: id, event notification, data JSON

    W->>CT: PATCH /api/notificaciones/:id/leida
    CT->>DB: UPDATE notifications
    W->>CT: GET /api/notificaciones
    CT->>DB: SELECT notificaciones del usuario
```

> El historial de eventos vive **en memoria y por proceso** (200 eventos). Con varias instancias no
> hay replay entre ellas ([ADR-0008](adr/0008-sse-notificaciones.md)).

---

## 5. Diagramas de flujo / actividad

### 5.1 Ciclo de vida de una solicitud

```mermaid
flowchart TD
    INI(["Cliente registra solicitud"]) --> VAL{"¿Datos válidos?"}
    VAL -->|"No"| ERR["422 VALIDACION_FALLIDA<br/>CATEGORIA_INVALIDA · SEDE_NO_ENCONTRADA · EQUIPO_INVALIDO"]
    ERR --> INI
    VAL -->|"Sí"| REG["REGISTRADA<br/>código SOL-AAAAMM-NNNNN · dueAt por SLA"]

    REG --> APRU{"Coordinación<br/>¿aprueba?"}
    APRU -->|"No"| CAN1["CANCELADA<br/>motivo ≥ 10"]
    APRU -->|"Sí"| APR["APROBADA"]

    APR --> ASIG{"¿Técnico disponible,<br/>con especialidad y cupo?"}
    ASIG -->|"No"| BUSCAR["Elegir otro técnico<br/>o ajustar carga"]
    BUSCAR --> ASIG
    ASIG -->|"Sí"| ASIGNADA["ASIGNADA<br/>asignación VIGENTE"]

    ASIGNADA --> PROC["EN_PROCESO<br/>startedAt"]
    PROC --> INFO{"¿Falta información?"}
    INFO -->|"Sí"| PI["PENDIENTE_INFO<br/>SLA en pausa"]
    PI --> RESUME["Cliente responde · técnico reanuda"]
    RESUME --> RECALC["Recalcular dueAt<br/>sumar pausa"]
    RECALC --> PROC
    INFO -->|"No"| RES{"¿Resolución ≥ 30?"}
    RES -->|"No"| PROC
    RES -->|"Sí"| RESUELTA["RESUELTA<br/>resolvedAt + resolution"]

    RESUELTA --> CIERRE{"Cliente o coordinación<br/>¿cierra?"}
    CIERRE -->|"No, persiste"| RT["reabrir_trabajo<br/>motivo ≥ 10"]
    RT --> PROC
    CIERRE -->|"Sí"| CERRADA["CERRADA<br/>closedAt"]

    CERRADA --> REAB{"¿Reapertura?"}
    REAB -->|"Sí, motivo ≥ 20"| APR
    REAB -->|"No"| FIN(["Fin"])
```

> La tabla formal de transiciones y sus efectos está en
> [03 — Reglas de negocio](03-reglas-negocio.md#2-máquina-de-estados).

### 5.2 Cálculo del SLA

El plazo se mide en **horas laborables** (08:00–17:00, almuerzo 13:00–14:00, lunes a viernes, UTC-5),
no en horas de reloj.

```mermaid
flowchart TD
    A(["Solicitud creada"]) --> B["Leer horas objetivo<br/>CRITICA 4 · ALTA 8 · MEDIA 24 · BAJA 72"]
    B --> C["Partir de createdAt en America/Guayaquil UTC-5"]
    C --> D{"¿Día laborable?<br/>lunes a viernes y no feriado"}
    D -->|"No"| E["Avanzar al siguiente día laborable a las 08:00"]
    E --> D
    D -->|"Sí"| F{"¿Dentro de jornada?<br/>08:00–13:00 o 14:00–17:00"}
    F -->|"Antes de 08:00"| G["Mover a 08:00"]
    G --> F
    F -->|"Almuerzo 13:00–14:00"| H["Mover a 14:00"]
    H --> F
    F -->|"Después de 17:00"| I["Avanzar al siguiente día 08:00"]
    I --> D
    F -->|"Sí"| J["Consumir minutos laborables del bloque"]
    J --> K{"¿Quedan horas?"}
    K -->|"Sí"| L["Avanzar al siguiente bloque laborable"]
    L --> D
    K -->|"No"| M(["dueAt calculado"])

    M --> N{"¿Pasa a PENDIENTE_INFO?"}
    N -->|"Sí"| O["Guardar pausedAt<br/>el reloj se detiene"]
    O --> P["Al reanudar: sumar minutos laborables<br/>pausados y recalcular dueAt"]
    N -->|"No"| Q(["SLA vigente"])
```

### 5.3 Decisión de asignación de técnico

```mermaid
flowchart TD
    A(["Solicitud en APROBADA o ASIGNADA"]) --> B{"¿Versión vigente?"}
    B -->|"No"| E1["409 CONFLICTO_VERSION"]
    B -->|"Sí"| C{"¿Técnico existe y usuario ACTIVO?"}
    C -->|"No"| E2["404 RECURSO_NO_ENCONTRADO"]
    C -->|"Sí"| D{"¿availability = DISPONIBLE?"}
    D -->|"No"| E3["409 TECNICO_NO_DISPONIBLE"]
    D -->|"Sí"| F{"¿Tiene la especialidad<br/>de la categoría?"}
    F -->|"No"| E4["409 ESPECIALIDAD_INCOMPATIBLE"]
    F -->|"Sí"| G{"¿Carga activa < máximo?"}
    G -->|"No"| E5["409 CARGA_EXCEDIDA"]
    G -->|"Sí"| H{"¿Ya tiene asignación VIGENTE<br/>para esta solicitud?"}
    H -->|"Sí"| E6["409 ASIGNACION_VIGENTE"]
    H -->|"No"| I{"¿Es reasignación?"}
    I -->|"Sí"| J{"¿reason ≥ 10?"}
    J -->|"No"| E7["422 MOTIVO_REQUERIDO"]
    J -->|"Sí"| K["Cerrar asignación anterior"]
    I -->|"No"| K
    K --> L["Crear asignación VIGENTE<br/>solicitud ASIGNADA · version+1"]
    L --> M(["201 + notificaciones + historial"])
```

---

## 6. Diagrama de casos de uso

Resumen de capacidades por actor. «Autenticarse» y «recibir notificaciones» aplican a todos.

```mermaid
flowchart LR
    subgraph ACTORES["Actores"]
        CLI["Cliente"]
        TEC["Técnico"]
        COO["Coordinador"]
        ADM["Administrador"]
    end

    subgraph CASOS["Casos de uso"]
        UC1(["Iniciar sesión"])
        UC2(["Recuperar contraseña"])
        UC3(["Registrar solicitud"])
        UC4(["Consultar solicitudes"])
        UC5(["Cancelar solicitud"])
        UC6(["Cerrar solicitud"])
        UC7(["Adjuntar evidencia"])
        UC8(["Aprobar solicitud"])
        UC9(["Asignar o reasignar técnico"])
        UC10(["Reabrir solicitud"])
        UC11(["Iniciar atención"])
        UC12(["Solicitar información"])
        UC13(["Resolver solicitud"])
        UC14(["Ver panel e indicadores"])
        UC15(["Gestionar usuarios"])
        UC16(["Gestionar clientes, sedes y equipos"])
        UC17(["Gestionar catálogos y parámetros"])
        UC18(["Recibir notificaciones"])
    end

    CLI --> UC1
    CLI --> UC2
    CLI --> UC3
    CLI --> UC4
    CLI --> UC5
    CLI --> UC6
    CLI --> UC7
    CLI --> UC18

    TEC --> UC1
    TEC --> UC4
    TEC --> UC7
    TEC --> UC11
    TEC --> UC12
    TEC --> UC13
    TEC --> UC18

    COO --> UC1
    COO --> UC4
    COO --> UC8
    COO --> UC9
    COO --> UC10
    COO --> UC14
    COO --> UC18

    ADM --> UC1
    ADM --> UC4
    ADM --> UC8
    ADM --> UC9
    ADM --> UC10
    ADM --> UC14
    ADM --> UC15
    ADM --> UC16
    ADM --> UC17
    ADM --> UC18
```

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

Detalle de permisos por endpoint en [01 — API](01-api.md).

---

## 7. Diagrama entidad-relación

Esquema relacional completo según `prisma/schema.prisma`. Solo se muestran los campos relevantes;
el diccionario campo a campo está en [02 — Modelo de datos](02-modelo-datos.md).

```mermaid
erDiagram
    roles ||--o{ users : "rol"
    clients ||--o{ users : "pertenece"
    clients ||--o{ client_sites : "tiene"
    clients ||--o{ service_requests : "solicita"
    client_sites ||--o{ assets : "contiene"
    client_sites ||--o{ service_requests : "origina"
    assets ||--o{ service_requests : "afecta"
    specialties ||--o{ service_categories : "clasifica"
    service_categories ||--o{ service_requests : "tipo"
    request_statuses ||--o{ service_requests : "estado"
    users ||--o| technicians : "perfil"
    technicians ||--o{ technician_specialties : "posee"
    specialties ||--o{ technician_specialties : "cubre"
    users ||--o{ service_requests : "crea"
    technicians ||--o{ service_requests : "atiende"
    service_requests ||--o{ request_assignments : "asigna"
    technicians ||--o{ request_assignments : "recibe"
    users ||--o{ request_assignments : "registra"
    service_requests ||--o{ request_history : "audita"
    users ||--o{ request_history : "actor"
    service_requests ||--o{ request_attachments : "adjunta"
    users ||--o{ request_attachments : "sube"
    service_requests ||--o{ notifications : "genera"
    users ||--o{ notifications : "recibe"
    users ||--o{ refresh_tokens : "sesion"
    users ||--o{ password_reset_tokens : "recupera"
    users ||--o{ system_parameters : "audita"

    roles {
        smallint id PK
        varchar code UK
        varchar name
    }
    clients {
        UUID id PK
        varchar ruc UK
        varchar business_name
        varchar trade_name
        CITEXT email
        varchar status
    }
    users {
        UUID id PK
        CITEXT email UK
        text password_hash
        varchar full_name
        smallint role_id FK
        UUID client_id FK
        varchar status
        smallint failed_attempts
        TIMESTAMPTZ locked_until
    }
    client_sites {
        UUID id PK
        UUID client_id FK
        varchar name
        text address
        varchar city
        varchar status
    }
    assets {
        UUID id PK
        UUID site_id FK
        varchar code
        varchar name
        varchar asset_type
        varchar serial_number
        varchar status
    }
    technicians {
        UUID id PK
        UUID user_id FK
        varchar employee_code UK
        varchar availability
        smallint max_concurrent_load
    }
    specialties {
        smallint id PK
        varchar code UK
        varchar name
        varchar status
    }
    technician_specialties {
        UUID technician_id FK
        smallint specialty_id FK
        varchar level
    }
    service_categories {
        smallint id PK
        varchar code UK
        varchar name
        smallint specialty_id FK
        varchar default_priority
        varchar status
    }
    request_statuses {
        smallint id PK
        varchar code UK
        varchar name
        boolean is_terminal
        smallint sort_order
    }
    request_code_sequences {
        varchar period PK
        integer last_value
    }
    service_requests {
        UUID id PK
        varchar code UK
        UUID client_id FK
        UUID site_id FK
        UUID asset_id FK
        smallint category_id FK
        varchar priority
        smallint status_id FK
        text description
        text resolution
        UUID created_by FK
        UUID assigned_technician_id FK
        TIMESTAMPTZ due_at
        integer sla_paused_minutes
        TIMESTAMPTZ paused_at
        TIMESTAMPTZ approved_at
        TIMESTAMPTZ assigned_at
        TIMESTAMPTZ started_at
        TIMESTAMPTZ resolved_at
        TIMESTAMPTZ closed_at
        integer version
    }
    request_assignments {
        UUID id PK
        UUID request_id FK
        UUID technician_id FK
        UUID assigned_by FK
        text reason
        varchar status
        TIMESTAMPTZ assigned_at
        TIMESTAMPTZ ended_at
    }
    request_history {
        bigserial id PK
        UUID request_id FK
        UUID actor_id FK
        varchar action
        varchar from_status
        varchar to_status
        text comment
        jsonb metadata
        TIMESTAMPTZ created_at
    }
    request_attachments {
        UUID id PK
        UUID request_id FK
        UUID uploaded_by FK
        varchar file_name
        varchar mime_type
        integer size_bytes
        text storage_key UK
    }
    notifications {
        UUID id PK
        UUID user_id FK
        UUID request_id FK
        varchar type
        varchar title
        text body
        TIMESTAMPTZ read_at
    }
    refresh_tokens {
        UUID id PK
        UUID user_id FK
        text token_hash UK
        TIMESTAMPTZ expires_at
        TIMESTAMPTZ revoked_at
    }
    password_reset_tokens {
        UUID id PK
        UUID user_id FK
        text token_hash UK
        TIMESTAMPTZ expires_at
        TIMESTAMPTZ used_at
    }
    system_parameters {
        varchar key PK
        jsonb value
        text description
        UUID updated_by FK
        TIMESTAMPTZ updated_at
    }
    holidays {
        date date PK
        varchar name
    }
```

**Convenciones**

- PK/FK/UK se indican solo en los campos clave; los índices completos están en
  [02 — Modelo de datos](02-modelo-datos.md#212-service_requests).
- `technician_specialties` usa clave primaria compuesta `(technician_id, specialty_id)`.
- Las bajas son lógicas (`status`): no se borran filas referenciadas.
- `request_history` es de solo inserción; `service_requests.version` implementa bloqueo optimista.

---

## 8. Diagrama de clases

Vista de las responsabilidades del módulo de solicitudes, que es el núcleo del dominio. El resto de
módulos repite el patrón `controller → service → repository`.

```mermaid
classDiagram
    class ControladorSolicitudes {
        +crear()
        +listar()
        +detalle()
        +editar()
        +cambiarEstado()
        +asignar()
        +reabrir()
        +historial()
    }

    class ServicioSolicitudes {
        -repository
        +crearSolicitud()
        +listarSolicitudes()
        +obtenerDetalle()
        +editarSolicitud()
        +cambiarEstado()
        +asignarTecnico()
        +reabrirSolicitud()
    }

    class IRepositorioSolicitudes {
        <<interface>>
        +transaction()
        +bloquearSolicitudPorId()
        +crearSolicitud()
        +actualizarSolicitud()
        +crearHistorial()
        +buscarAsignacionActiva()
        +crearAsignacion()
        +cerrarAsignacion()
    }

    class RepositorioSolicitudesPrisma {
        -prisma
    }

    class PrismaClient {
    }

    class MotorSla {
        +calcularFechaVencimiento()
        +calcularMinutosLaborablesEntre()
    }

    class Transiciones {
        +TRANSICIONES
        +validarTransicion()
    }

    class ErrorDominio {
        +codigo
        +httpStatus
        +mensaje
    }

    ControladorSolicitudes --> ServicioSolicitudes : usa
    ServicioSolicitudes --> IRepositorioSolicitudes : depende
    IRepositorioSolicitudes <|.. RepositorioSolicitudesPrisma : implementa
    RepositorioSolicitudesPrisma --> PrismaClient : usa
    ServicioSolicitudes --> MotorSla : calcula SLA
    ServicioSolicitudes --> Transiciones : valida estados
    ServicioSolicitudes ..> ErrorDominio : lanza
```

### 8.1 Componentes por capa

```mermaid
flowchart TB
    subgraph P["presentation"]
        AUTHMW["auth.ts<br/>valida JWT"]
        REQID["request-id.ts<br/>X-Request-Id"]
        RATE["rate-limit.ts<br/>login"]
        ERROR["error-handler.ts<br/>sobre error"]
        HEALTHR["health.routes.ts"]
    end

    subgraph M["modules"]
        AUTHC["auth.controller/service/repository"]
        REQC["requests.controller/service/repository"]
        TECHC["technicians.controller/service/repository"]
        NOTIFC["notifications.controller/service/repository"]
        ATTC["attachments.controller/service/repository/storage"]
    end

    subgraph D["domain"]
        TRANS["transitions.ts"]
        SLAE["sla-engine.ts"]
        ERRD["domain-error.ts"]
    end

    subgraph I["infrastructure"]
        PRIS["prisma/client.ts"]
        LOGG["logging/logger.ts<br/>logging/http-logger.ts"]
        MAILER["mail/mailer.ts"]
        SSEH["sse/sse-hub.ts"]
    end

    subgraph S["packages/shared"]
        ZOD["auth · users · requests · actions<br/>attachments · dashboard · errors ..."]
    end

    AUTHMW --> AUTHC
    RATE --> AUTHC
    ERROR -.-> REQC
    HEALTHR --> PRIS
    REQC --> TRANS
    REQC --> SLAE
    REQC --> PRIS
    TECHC --> PRIS
    NOTIFC --> SSEH
    NOTIFC --> PRIS
    ATTC --> PRIS
    AUTHC --> MAILER
    AUTHC --> PRIS
    M -.-> ZOD
    D -.-> ZOD
```

---

## 9. Mantenimiento de los diagramas

- **Fuente de verdad:** el código. Si un diagrama y el código difieren, manda el código y hay que
  corregir el diagrama.
- **Cambios que obligan a actualizar diagramas:**
  - Nueva ruta o módulo → secciones 2, 6 y 8.
  - Nueva tabla o campo clave → sección 7 y [02](02-modelo-datos.md).
  - Nueva transición o regla → secciones 4, 5 y [03](03-reglas-negocio.md).
  - Cambio de infraestructura o despliegue → secciones 1, 3 y [06](06-despliegue-ci-cd.md).
- **Validación local:** previsualiza el Markdown con Mermaid (VS Code o GitHub). Un diagrama que no
  renderiza es un error de documentación.
- **Estilo:** identificadores ASCII en los nodos, etiquetas en español, flechas con verbo cuando
  aporte claridad y sin datos reales ni secretos.
