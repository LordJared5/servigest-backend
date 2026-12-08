# ADR 0006 — JWT de acceso corto + refresh rotativo en cookie

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

La API es consumida por un frontend en otro dominio (Vercel) y necesita sesiones seguras sin obligar
al usuario a iniciar sesión constantemente. Guardar tokens de larga duración en `localStorage`
expone el sistema a XSS.

## Decisión

- **Access token JWT** de corta vida (15 min) enviado en `Authorization: Bearer`.
- **Refresh token** de 7 días, almacenado como hash SHA-256 en `refresh_tokens`, enviado en cookie
  `HttpOnly`, `Secure` en producción y `SameSite` configurable (`none` para dominios distintos).
- **Rotación** del refresh token en cada `/auth/refresh`: el anterior se revoca y se emite uno nuevo.
- Revocación explícita en `/auth/logout` y al cambiar contraseña.
- Bloqueo temporal tras intentos fallidos y rate limit de login.

## Alternativas consideradas

- **Solo access token de larga duración:** simple, pero difícil de revocar y más riesgoso.
- **Sesiones en servidor con cookie de sesión:** válido, pero requiere almacenamiento y afinidad.
- **Tokens en `localStorage`:** vulnerable a XSS.

## Consecuencias

- El access token no se puede revocar individualmente antes de expirar; la ventana es corta.
- El refresh token queda protegido de JavaScript por `HttpOnly`.
- Con `SameSite=none` se requiere HTTPS y configuración CORS con credenciales.
- El frontend debe manejar el refresco silencioso y reintentar una vez tras un 401.
