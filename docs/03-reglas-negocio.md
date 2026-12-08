# 03 — Reglas de negocio

Las reglas puras viven en `src/domain/` (`state-machine/transitions.ts` y `sla/sla-engine.ts`), sin
dependencias de Express ni Prisma. Los servicios las invocan dentro de transacciones para garantizar
consistencia.

> Los diagramas de flujo del ciclo de vida, del cálculo de SLA y de la asignación están en
> [10 — Diagramas](10-diagramas.md#5-diagramas-de-flujo--actividad).

---

## 1. Roles y alcance

| Rol | Alcance |
| :--- | :--- |
| `ADMIN` | Acceso total, administración de usuarios, catálogos, clientes y técnicos. |
| `COORDINADOR` | Operación completa de solicitudes: aprobar, asignar, reasignar, reabrir, ver panel. |
| `TECNICO` | Solo solicitudes asignadas a él: iniciar, solicitar información, reanudar, resolver. |
| `CLIENTE` | Solo solicitudes de su organización: crear, ver, cancelar y cerrar. |

El alcance no solo se valida por endpoint: el servicio restringe además por `clientId` (CLIENTE) y por
`assignedTechnicianId` (TECNICO). Un acceso fuera de alcance responde `404` para no revelar la
existencia del recurso.

---

## 2. Máquina de estados

```mermaid
stateDiagram-v2
    [*] --> REGISTRADA: crear
    REGISTRADA --> APROBADA: aprobar
    REGISTRADA --> CANCELADA: cancelar
    APROBADA --> ASIGNADA: asignar
    APROBADA --> CANCELADA: cancelar
    ASIGNADA --> EN_PROCESO: iniciar
    ASIGNADA --> PENDIENTE_INFO: solicitar_info
    ASIGNADA --> CANCELADA: cancelar
    EN_PROCESO --> PENDIENTE_INFO: solicitar_info
    EN_PROCESO --> RESUELTA: resolver
    EN_PROCESO --> CANCELADA: cancelar
    PENDIENTE_INFO --> EN_PROCESO: reanudar
    PENDIENTE_INFO --> CANCELADA: cancelar
    RESUELTA --> CERRADA: cerrar
    RESUELTA --> EN_PROCESO: reabrir_trabajo
    CERRADA --> APROBADA: reapertura
```

### 2.1 Tabla de transiciones

| Acción | Desde | Hasta | Roles | Campos obligatorios |
| :--- | :--- | :--- | :--- | :--- |
| `aprobar` | REGISTRADA | APROBADA | ADMIN, COORDINADOR | — |
| `cancelar` | REGISTRADA, APROBADA, ASIGNADA, EN_PROCESO, PENDIENTE_INFO | CANCELADA | ADMIN, COORDINADOR, CLIENTE | `reason` ≥ 10 |
| `asignar` | APROBADA | ASIGNADA | ADMIN, COORDINADOR | Endpoint propio (no por `/estado`) |
| `iniciar` | ASIGNADA | EN_PROCESO | TECNICO | Asignación vigente |
| `solicitar_info` | ASIGNADA, EN_PROCESO | PENDIENTE_INFO | TECNICO, COORDINADOR | `comment` ≥ 10 |
| `reanudar` | PENDIENTE_INFO | EN_PROCESO | TECNICO, COORDINADOR | Asignación vigente |
| `resolver` | EN_PROCESO | RESUELTA | TECNICO | `resolution` ≥ 30 |
| `cerrar` | RESUELTA | CERRADA | ADMIN, COORDINADOR, CLIENTE | Resolución previa ≥ 30 |
| `reabrir_trabajo` | RESUELTA | EN_PROCESO | COORDINADOR | `reason` ≥ 10 |
| `reapertura` | CERRADA | APROBADA | ADMIN, COORDINADOR | `reason` ≥ 20 |

### 2.2 Validación en orden

`validarTransicion(solicitud, input, actor)` comprueba, en este orden:

1. **Versión:** `request.version !== input.version` → `409 CONFLICTO_VERSION`.
2. **Acción reconocida** en `TRANSICIONES` → `409 TRANSICION_INVALIDA`.
3. **Estado origen** permitido; si está `CERRADA` y la acción no es `reapertura` →
   `409 SOLICITUD_CERRADA`.
4. **Rol** con permiso → `403 SIN_PERMISO`.
5. **Cliente:** solo actúa sobre solicitudes de su `clientId`; si no → `404`.
6. **Técnico:** si la regla exige asignación, el `technicianId` del actor debe coincidir con el
   asignado → `403 SIN_ASIGNACION`.
7. **Campos obligatorios** y longitudes mínimas (`comment` ≥ 10, `reason` ≥ 10 o ≥ 20 en reapertura,
   `resolution` ≥ 30).
8. **Cierre:** no se puede cerrar sin resolución documentada de ≥ 30 caracteres.

### 2.3 Efectos por transición

| Acción | Efectos |
| :--- | :--- |
| `aprobar` | `approvedAt = now()`; historial; notificación. |
| `asignar` | Cierra asignación anterior, crea nueva `VIGENTE`, `assignedAt`, `assignedTechnicianId`, versión++. |
| `iniciar` | `startedAt = now()`; notificación. |
| `solicitar_info` | `pausedAt = now()`; el SLA se pausa. |
| `reanudar` | Suma minutos laborables pausados a `slaPausedMinutes`, limpia `pausedAt`, recalcula `dueAt`. |
| `resolver` | `resolvedAt = now()`; guarda `resolution`; notificación. |
| `cerrar` | `closedAt = now()`; cierra asignación vigente. |
| `cancelar` | Guarda `cancellationReason`; cierra asignación vigente. |
| `reabrir_trabajo` | Vuelve a `EN_PROCESO`; conserva resolución previa para edición. |
| `reapertura` | Limpia marcas de cierre (`closedAt`, `resolvedAt`, etc.), cierra asignación vigente y vuelve a `APROBADA`. |

---

## 3. Creación de solicitudes

- La categoría debe existir y estar `ACTIVA`.
- La sede debe existir y estar `ACTIVA`; si el actor es `CLIENTE`, debe pertenecer a su organización.
- El equipo, si se indica, debe pertenecer a la sede.
- `description` entre 20 y 2000 caracteres.
- Se genera un código secuencial por periodo (`SOL-AAAAMM-NNNNN`) desde `request_code_sequences`,
  usando la zona `America/Guayaquil`.
- Se calcula `dueAt` con el `MotorSla` según prioridad y parámetros.
- Nace en `REGISTRADA`, versión 1, con historial `CREACION` y notificaciones al creador y a
  ADMIN/COORDINADOR.

### 3.1 Código de solicitud

```
SOL-202612-00007
     └── periodo AAAAMM (zona Ecuador)
                └── consecutivo de 5 dígitos
```

La secuencia es por periodo: cada mes reinicia en `00001`.

---

## 4. Asignación de técnicos

`asignarTecnico` valida, dentro de una transacción y con bloqueo de fila:

1. Versión coincidente.
2. Estado `APROBADA` o `ASIGNADA`.
3. Técnico existente, usuario `ACTIVO` y `availability = DISPONIBLE`.
4. El técnico posee la especialidad asociada a la categoría de la solicitud.
5. No existe ya una asignación `VIGENTE` del mismo técnico para esa solicitud.
6. Si hay asignación anterior (reasignación), se exige `reason` ≥ 10.
7. `activeLoad < maxConcurrentLoad`.

Luego:

- Cierra la asignación anterior (`FINALIZADA`, `endedAt`).
- Crea la nueva con estado `VIGENTE`.
- Actualiza la solicitud a `ASIGNADA`, `assignedTechnicianId`, `assignedAt` y versión++.
- Escribe historial `ASIGNACION` o `REASIGNACION`.
- Notifica al técnico, al creador y al técnico anterior si aplica.

> `PATCH /solicitudes/:id/estado` con `action: "asignar"` se rechaza con `409`: la asignación tiene
> su propio endpoint para poder validar especialidad y carga.

### 4.1 Carga activa

La carga activa de un técnico es el número de asignaciones `VIGENTE` cuya solicitud no está en estado
terminal. Si `activeLoad >= maxConcurrentLoad`, la asignación responde `409 CARGA_EXCEDIDA`.

---

## 5. SLA (Service Level Agreement)

### 5.1 Calendario laboral

`MotorSla` usa `CONFIGURACION_SLA_PREDETERMINADA`:

| Parámetro | Valor |
| :--- | :--- |
| Jornada | 08:00–17:00 |
| Almuerzo | 13:00–14:00 (no laborable) |
| Días laborables | lunes a viernes |
| Zona | UTC-5 (`America/Guayaquil`) |
| Feriados | tabla `holidays` |

Horas objetivo por prioridad (leídas de `system_parameters`):

| Prioridad | Horas laborables |
| :--- | :--- |
| `CRITICA` | 4 |
| `ALTA` | 8 |
| `MEDIA` | 24 |
| `BAJA` | 72 |

### 5.2 Cálculo

`calcularFechaVencimiento(createdAt, prioridad, minutosPausados, horas)` desplaza el plazo en horas
laborables, saltando almuerzo, noches, fines de semana y feriados.

**Ejemplo (CRITICA, 4 h):** creada un lunes a las 16:00.

- Lunes 16:00–17:00 → 1 h consumida; quedan 3 h.
- Martes 08:00 + 3 h → **martes 11:00** (vencimiento).

**Ejemplo (MEDIA, 24 h):** creada un lunes a las 09:00.

- Lunes: 4 h (09–13) + 3 h (14–17) = 7 h.
- Martes: 8 h → 15 h acumuladas.
- Miércoles: 8 h → 23 h acumuladas.
- Jueves 08:00 + 1 h → **jueves 09:00**.

### 5.3 Pausa y reanudación

- Al pasar a `PENDIENTE_INFO` se guarda `pausedAt`.
- Al `reanudar`, se calculan los minutos laborables entre `pausedAt` y ahora, se suman a
  `slaPausedMinutes` y se recalcula `dueAt` considerando la pausa.
- Una solicitud `RESUELTA`, `CERRADA` o `CANCELADA` no se considera vencida.

### 5.4 Indicadores

- **Vencidas:** solicitudes abiertas con `dueAt < now()`.
- **Cumplimiento SLA:** solicitudes resueltas con `resolvedAt <= dueAt` sobre el **total de solicitudes
  del rango** (no solo las resueltas).
- **Tiempo medio de resolución:** horas de reloj entre `createdAt` y `resolvedAt`, descontando los
  minutos registrados en `slaPausedMinutes`.

Los indicadores se calculan en el backend sobre datos persistidos; el cliente no los recalcula.

---

## 6. Edición y concurrencia

- Toda edición de solicitud exige `version`.
- Si `version` no coincide con la persistida → `409 CONFLICTO_VERSION` y el cliente debe recargar.
- Cada escritura exitosa incrementa `version` en 1.
- Las transiciones usan `SELECT ... FOR UPDATE` para serializar cambios concurrentes.
- La edición no permite cambiar cliente ni sede; solo descripción, prioridad, categoría y equipo
  (con las mismas validaciones de creación).

---

## 7. Auditoría

Se registra historial en:

- Creación (`CREACION`).
- Edición (`EDICION`).
- Transición de estado (`TRANSICION`), con estado origen/destino y comentario.
- Asignación (`ASIGNACION`) y reasignación (`REASIGNACION`).
- Reapertura (`REAPERTURA`).

Cada registro guarda actor, acción, estados, comentario, metadata JSON y fecha. El historial es de
solo inserción: no se actualiza ni se elimina.

---

## 8. Notificaciones

Tipos (`notifications.type`):

| Tipo | Cuándo |
| :--- | :--- |
| `SOLICITUD_REGISTRADA` | Al crear la solicitud. |
| `ASIGNACION` | Al asignar o reasignar. |
| `CAMBIO_ESTADO` | En transiciones generales. |
| `INFO_REQUERIDA` | Al pasar a `PENDIENTE_INFO`. |
| `CIERRE` | Al cerrar. |
| `REAPERTURA` | Al reabrir. |

Destinatarios habituales: creador, técnico asignado, coordinadores/administradores según el evento.
Se persisten en `notifications` y se publican por SSE a los usuarios conectados.

---

## 9. Adjuntos

- Almacenamiento local con `STORAGE_DRIVER=local` en `STORAGE_LOCAL_PATH` (por defecto `./storage`).
- Clave única por archivo (`storage_key`).
- Se sanea el nombre normalizando `\` antes de extraer el nombre (corrige rutas de Windows).
- Tamaño máximo **10 MB**; MIME permitidos: PDF, PNG, JPEG, WebP.
- Se valida la pertenencia y el alcance de la solicitud antes de listar, descargar o eliminar.
- Eliminar un adjunto borra el archivo y su metadato; eliminar una solicitud borra sus adjuntos en
  cascada.

---

## 10. Seguridad

- Contraseñas hasheadas con bcrypt (costo 10).
- Política de contraseña: 10–72 caracteres, mayúscula, minúscula, número y símbolo.
- JWT firmado con `JWT_SECRET`, `iss` y `aud`; access token de 15 min.
- Refresh token de 7 días, almacenado como SHA-256, rotado en cada refresco y revocable.
- Bloqueo temporal tras 5 intentos fallidos (15 min) y rate limit por IP + correo.
- `helmet` (CSP desactivada solo para Swagger UI), CORS restringido a `CORS_ORIGIN` con
  `credentials: true`, `cookie-parser` y cuerpo JSON limitado a 10 MB.
- Validación Zod de todos los DTO; errores centralizados con `requestId` y sin detalles internos.
- `.env` no versionado; secretos en el entorno de despliegue.

---

## 11. Reglas resumidas (checklist)

- [ ] No se cierra una solicitud sin resolución ≥ 30 caracteres.
- [ ] No se modifica una solicitud cerrada sin reapertura autorizada.
- [ ] Solo el técnico asignado puede iniciar, solicitar información, reanudar y resolver.
- [ ] Solo el cliente dueño puede ver, cancelar o cerrar su solicitud.
- [ ] La asignación exige especialidad compatible, disponibilidad y carga disponible.
- [ ] Toda escritura exige `version` vigente.
- [ ] Toda acción relevante queda en historial y genera notificación.
- [ ] El SLA se calcula en horario laboral de Ecuador y respeta feriados.
