# 07 — Runbook

Guía de diagnóstico y respuesta a incidentes del backend. Pensada para soporte y DevOps.

---

## 1. Primeros 5 minutos

1. **¿Responde el health?**

   ```powershell
   Invoke-RestMethod https://<api>/api/health -TimeoutSec 15
   ```

   - `status: UP` + `db: UP` → el servicio y la base están operativos.
   - `status: DOWN` o error de conexión → continúa con la sección 2.
   - `status: UP` + `db: DOWN` → problema de base de datos (sección 4).

2. **¿Responde el login?**

   ```powershell
   $body = @{ email = '<correo>'; password = '<clave>' } | ConvertTo-Json
   Invoke-RestMethod -Method Post -Uri https://<api>/api/auth/login `
     -Body $body -ContentType 'application/json' -TimeoutSec 15
   ```

3. **¿Qué `requestId` devolvió el error?** Búscalo en los logs de Render.

4. **¿El fallo es global o de un usuario?** Prueba con otra cuenta/rol.

---

## 2. El servicio no responde

### 2.1 Síntomas

- Timeout de red o `502/503`.
- Render marca el deploy como fallido o el healthcheck falla.

### 2.2 Diagnóstico

1. **Estado del deploy** en Render → *Events* / *Logs*.
2. **Variables de entorno** presentes y sin espacios/typos.
3. **Puerto**: el servicio escucha en `0.0.0.0:$PORT` (Render inyecta `PORT`).
4. **Crash loop**: busca en logs el error previo al reinicio.
5. **Base inaccesible**: si la API no puede conectar, puede no arrancar o fallar el health.

### 2.3 Causas frecuentes

| Causa | Señal en logs | Acción |
| :--- | :--- | :--- |
| `DATABASE_URL` inválida | `P1001`, `Can't reach database` | Corregir variable y redeploy. |
| Supabase pausado/límite | `P1001`/timeout | Reactivar proyecto / revisar plan. |
| Conexión IPv6 | `ENETUNREACH`, `P1001` | Usar Session pooler IPv4. |
| Migración fallida | `prisma migrate deploy` con error | Ver sección 3. |
| Falta `JWT_SECRET` | error al firmar/validar | Definir variable y redeploy. |
| Healthcheck en ruta incorrecta | deploy unhealthy | Confirmar `healthCheckPath: /api/health`. |

### 2.4 Reinicio

- **Render**: *Manual Deploy* → *Deploy latest commit* (o *Restart*).
- **Local**: detén `pnpm dev` y vuelve a iniciarlo.
- No reinicies en bucle sin leer el log; el reinicio no corrige una migración rota.

---

## 3. Migraciones y esquema

### 3.1 `P3005` — el esquema no está vacío

Ocurre cuando la base se creó con SQL manual y no tiene historial de Prisma.

```powershell
corepack pnpm exec prisma migrate resolve --applied 20261129000000_init
corepack pnpm exec prisma migrate deploy
```

El entrypoint de Docker ya intenta esta recuperación automáticamente.

### 3.2 `P3009` — migración fallida

1. Revisa el error en los logs.
2. Corrige la causa (datos incompatibles, constraint, permisos).
3. Marca la migración como resuelta:

   ```powershell
   corepack pnpm exec prisma migrate resolve --rolled-back <nombre_migracion>
   ```

4. Vuelve a desplegar.

> No uses `migrate reset` en producción: borra datos.

### 3.3 Verificar estado

```powershell
corepack pnpm exec prisma migrate status
```

---

## 4. Problemas de base de datos

### 4.1 Health con `db: DOWN`

1. Verifica el proyecto en Supabase (activo, sin pausa por inactividad).
2. Prueba la cadena desde un cliente:

   ```powershell
   psql "$env:DATABASE_URL" -c "select 1;"
   ```

3. Confirma que usas **Session pooler** (no conexión directa IPv6).
4. Revisa límites de conexiones y credenciales.

### 4.2 Lentitud

- Consulta el dashboard de Supabase (CPU, IO, conexiones).
- Revisa índices de `service_requests` (`status_id`, `priority`, `due_at`, `(client_id, created_at)`).
- El endpoint `/dashboard/indicadores` es el más costoso; su objetivo es p95 < 2 s con 10 000
  solicitudes.
- Revisa si hay migraciones o backups corriendo en paralelo.

### 4.3 Restauración

```powershell
# Restaurar un dump custom en una base limpia
pg_restore --clean --if-exists --dbname "$env:DATABASE_URL" servigest-YYYYMMDD.dump
```

Después de restaurar, valida `/api/health` y un login.

---

## 5. Errores funcionales frecuentes

| Código HTTP / error | Causa | Acción |
| :--- | :--- | :--- |
| `401 TOKEN_INVALIDO` | Token ausente/expirado | Renovar con `/auth/refresh` o volver a iniciar sesión. |
| `401 CREDENCIALES_INVALIDAS` | Clave incorrecta | Verificar credenciales. |
| `401 DEMASIADOS_INTENTOS` | 5 fallos / rate limit | Esperar 15 min o desbloquear la cuenta en base. |
| `403 SIN_PERMISO` | Rol sin permiso | Usar una cuenta con el rol correcto. |
| `403 SIN_ASIGNACION` | Técnico no asignado | Asignar la solicitud al técnico. |
| `404 RECURSO_NO_ENCONTRADO` | No existe o fuera de alcance | Verificar ID y pertenencia. |
| `409 CONFLICTO_VERSION` | Otro usuario modificó | Recargar y reintentar con la versión nueva. |
| `409 TRANSICION_INVALIDA` | Acción no permitida desde el estado | Revisar la máquina de estados. |
| `409 SOLICITUD_CERRADA` | Modificar una solicitud cerrada | Usar reapertura autorizada. |
| `409 TECNICO_NO_DISPONIBLE` | Técnico no disponible | Cambiar disponibilidad o elegir otro. |
| `409 ESPECIALIDAD_INCOMPATIBLE` | Categoría fuera de su especialidad | Asignar un técnico con la especialidad. |
| `409 CARGA_EXCEDIDA` | Carga máxima alcanzada | Reasignar o subir `maxConcurrentLoad`. |
| `422 VALIDACION_FALLIDA` | DTO inválido | Revisar `error.details[].field`. |
| `422 RESOLUCION_REQUERIDA` | Resolución < 30 | Completar la resolución. |
| `422 ADJUNTO_INVALIDO` | Archivo > 10 MB o MIME no permitido | Usar PDF/PNG/JPEG/WebP y ≤ 10 MB. |
| `500 ERROR_INTERNO` | Fallo inesperado | Buscar `requestId` en logs y escalar. |

### 5.1 Desbloquear una cuenta

```sql
UPDATE users
SET failed_attempts = 0, locked_until = NULL
WHERE email = 'usuario@dominio.com';
```

### 5.2 Restablecer una contraseña de emergencia

1. Usa el flujo normal `/auth/forgot-password` (requiere SMTP).
2. Si no hay SMTP, genera un hash bcrypt y actualiza `password_hash`:

   ```powershell
   node -e "console.log(require('bcryptjs').hashSync('NuevaClave2026*', 10))"
   ```

   ```sql
   UPDATE users SET password_hash = '<hash>', must_change_password = true,
     failed_attempts = 0, locked_until = NULL
   WHERE email = 'usuario@dominio.com';
   ```

---

## 6. Rollback

### 6.1 Aplicación

1. Render → *Deploys* → selecciona el deploy estable → **Rollback**.
2. Verifica `/api/health` y login.
3. Comprueba que el esquema de base es compatible con la versión anterior.

### 6.2 Base de datos

- Si la migración es aditiva, normalmente no hace falta revertir.
- Si es destructiva y hay pérdida de datos, restaura el backup previo.
- Si es necesario, aplica una migración compensatoria en lugar de editar el historial.

### 6.3 Frontend

- Vercel → *Deployments* → deployment anterior → **Promote to Production**.

### 6.4 Comunicación

- Registra hora, causa, versión afectada, acción y resultado.
- Si hubo pérdida de datos, notifica a los responsables.

---

## 7. Seguridad

### 7.1 Sospecha de compromiso

1. Rota `JWT_SECRET` (invalida todos los access tokens) y redeploy.
2. Revoca refresh tokens:

   ```sql
   UPDATE refresh_tokens SET revoked_at = now() WHERE revoked_at IS NULL;
   ```

3. Fuerza cambio de contraseña de las cuentas afectadas (`must_change_password = true`).
4. Revisa logs por `requestId`, IPs y acciones anómalas.
5. Rota credenciales de base de datos y SMTP.

### 7.2 Fuga de secretos

- Nunca commitear `.env` (ya está ignorado).
- Si un secreto se filtró, rótalo; no basta con borrar el commit.
- Revisa historial de git y tokens de Render/Vercel/Supabase.

---

## 8. Escalamiento

| Nivel | Cuándo | Responsable |
| :--- | :--- | :--- |
| N1 | Reintentos, credenciales, dudas de uso | Soporte |
| N2 | Errores 4xx persistentes, datos inconsistentes | Backend |
| N3 | Caída, base inaccesible, migración fallida, seguridad | DevOps / líder técnico |

Información mínima para escalar:

- Hora y zona horaria del incidente.
- Endpoint y método.
- `requestId` de la respuesta.
- Usuario/rol afectado (sin contraseña).
- Captura o cuerpo de la petición (sin tokens).
- Estado de `/api/health`.

---

## 9. Mantenimiento programado

- **Backups**: diarios/semanales según el plan; prueba una restauración periódicamente.
- **Dependencias**: revisa `pnpm outdated` y actualiza con pruebas.
- **Logs**: define retención; no almacenes datos personales innecesarios.
- **Adjuntos**: revisa espacio en `STORAGE_LOCAL_PATH`; en Render el disco es efímero.
- **Cuentas demo**: deshabilitadas en producción.
- **Certificados/HTTPS**: gestionados por Render y Vercel.
