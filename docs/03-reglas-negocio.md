# 03 — Reglas de negocio

Las reglas puras viven en `src/domain/` (`state-machine/transitions.ts` y `sla/sla-engine.ts`), sin dependencias de Express ni Prisma. Los servicios las invocan dentro de transacciones.

## 1. Validación de transiciones

`validarTransicion(solicitud, input, actor)` comprueba en orden:

1. **Versión:** si `request.version !== input.version` → `409 CONFLICTO_VERSION`.
2. **Acción reconocida** en `TRANSICIONES`.
3. **Estado origen** permitido; si la solicitud está `CERRADA` y la acción no es `reapertura` → `409 SOLICITUD_CERRADA`.
4. **Rol** con permiso para esa acción → `403 SIN_PERMISO`.
5. **Cliente:** solo puede actuar sobre solicitudes de su `clientId`; si no → `404`.
6. **Técnico:** si la regla exige asignación, el `technicianId` del actor debe coincidir con el asignado → `403 SIN_ASIGNACION`.
7. **Campos obligatorios** y longitudes mínimas (`comment` ≥ 10, `reason` ≥ 10 o ≥ 20 en reapertura, `resolution` ≥ 30).
8. **Cierre:** no se puede cerrar sin resolución documentada de ≥ 30 caracteres.

| Acción | Desde | Hasta | Roles | Campos |
| :--- | :--- | :--- | :--- | :--- |
| aprobar | REGISTRADA | APROBADA | ADMIN, COORDINADOR | — |
| cancelar | REGISTRADA, APROBADA, ASIGNADA, EN_PROCESO, PENDIENTE_INFO | CANCELADA | ADMIN, COORDINADOR, CLIENTE | reason ≥ 10 |
| asignar | APROBADA | ASIGNADA | ADMIN, COORDINADOR | Endpoint propio |
| iniciar | ASIGNADA | EN_PROCESO | TECNICO | Asignación vigente |
| solicitar_info | ASIGNADA, EN_PROCESO | PENDIENTE_INFO | TECNICO, COORDINADOR | comment ≥ 10 |
| reanudar | PENDIENTE_INFO | EN_PROCESO | TECNICO, COORDINADOR | Recalcula SLA |
| resolver | EN_PROCESO | RESUELTA | TECNICO | resolution ≥ 30 |
| cerrar | RESUELTA | CERRADA | ADMIN, COORDINADOR, CLIENTE | Resolución previa |
| reabrir_trabajo | RESUELTA | EN_PROCESO | COORDINADOR | reason ≥ 10 |
| reapertura | CERRADA | APROBADA | ADMIN, COORDINADOR | reason ≥ 20 |

Efectos de cada transición: marcas de tiempo (`approvedAt`, `assignedAt`, `startedAt`, `resolvedAt`, `closedAt`), limpieza de fechas en reapertura, pausa del SLA en `PENDIENTE_INFO`, recálculo de `dueAt` al reanudar y cierre de la asignación vigente al cerrar/cancelar/reabrir.

## 2. Creación de solicitudes

- La categoría debe existir y estar `ACTIVA`.
- La sede debe existir y estar `ACTIVA`; si el actor es CLIENTE, la sede debe pertenecer a su organización.
- El equipo, si se indica, debe pertenecer a la sede.
- Se genera un código secuencial por periodo (`SOL-AAAA-NNNN`) desde `request_code_sequences`.
- Se calcula `dueAt` con el `MotorSla` según prioridad y parámetros.
- Nace en `REGISTRADA`, versión 1, con historial `CREACION` y notificaciones al creador y a ADMIN/COORDINADOR.

## 3. Asignación de técnicos

`asignarTecnico` valida, dentro de transacción y con bloqueo de fila:

1. Versión coincidente.
2. Estado `APROBADA` o `ASIGNADA`.
3. Técnico existente, usuario `ACTIVO` y `availability = DISPONIBLE`.
4. El técnico posee la especialidad asociada a la categoría de la solicitud.
5. No existe ya una asignación `VIGENTE` del mismo técnico para esa solicitud.
6. Si hay asignación anterior (reasignación), se exige `reason` ≥ 10 caracteres.
7. `activeLoad < maxConcurrentLoad`.

Luego cierra la asignación anterior, crea la nueva con estado `VIGENTE`, actualiza la solicitud a `ASIGNADA`, incrementa la versión, escribe historial `ASIGNACION`/`REASIGNACION` y notifica al técnico, al creador y al técnico anterior si aplica.

## 4. SLA

`MotorSla` usa calendario laboral configurable (`CONFIGURACION_SLA_PREDETERMINADA`): 08:00–17:00, almuerzo 13:00–14:00, lunes a viernes, zona UTC-5 y feriados de `holidays`. Las horas por prioridad se leen de `system_parameters` (`sla.critica.hours`, `sla.alta.hours`, `sla.media.hours`, `sla.baja.hours`).

- `calcularFechaVencimiento(createdAt, prioridad, minutosPausados, horas)` desplaza el plazo en horas laborables.
- Al pasar a `PENDIENTE_INFO` se guarda `pausedAt`.
- Al `reanudar`, se suman los minutos laborables pausados a `slaPausedMinutes` y se recalcula `dueAt`.

Los indicadores de vencidas y cumplimiento se calculan en el repositorio sobre datos persistidos, no en el cliente.

## 5. Adjuntos y almacenamiento

- Los archivos se guardan con `STORAGE_DRIVER=local` en `STORAGE_LOCAL_PATH` (por defecto `./storage`) con una clave única.
- Se sanea el nombre del archivo normalizando `\\` antes de extraer el nombre (corrige casos en Windows).
- Tamaño máximo 10 MB; se valida categoría de archivo y pertenencia de la solicitud.

## 6. Seguridad

- Contraseñas hasheadas con bcrypt.
- JWT con `JWT_SECRET`, `JWT_ISSUER` y `JWT_AUDIENCE`; access token de 15 min, refresh de 7 días con rotación y revocación.
- `helmet` con CSP desactivada solo para Swagger UI, CORS restringido a `CORS_ORIGIN` con `credentials: true`, `cookie-parser` y límite de intentos de login (`LOGIN_RATE_LIMIT_MAX_ATTEMPTS`, ventana de 15 min).
- Validación Zod de DTOs compartidos; errores centralizados con `requestId`.
- `.env` no versionado; los secretos se configuran en el entorno de despliegue.
