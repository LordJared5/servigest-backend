# ADR 0010 — Docker + Render + Supabase como despliegue

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Se necesitaba publicar la API con bajo costo operativo, sin administrar servidores, con HTTPS,
healthchecks y despliegue reproducible. La base de datos debía ser administrada y accesible desde
Render, que **no soporta IPv6**.

## Decisión

- **Docker multi-stage** para construir una imagen reproducible (`Dockerfile`).
- **Render** (plan Free) como plataforma de ejecución, con `render.yaml` como Blueprint y
  healthcheck en `/api/health`.
- **Supabase** como PostgreSQL administrado, usando la cadena **Session pooler** (IPv4, puerto 5432).
- **Migraciones al arrancar** con `docker-entrypoint.sh` (`prisma migrate deploy`), porque el plan Free
  no tiene `preDeployCommand`.
- **Vercel** para el frontend.
- `NODE_OPTIONS=--dns-result-order=ipv4first` para forzar IPv4 en la resolución del pooler.

## Alternativas consideradas

- **VPS propio:** más control, pero requiere parcheo, monitoreo y HTTPS manual.
- **Railway/Fly.io:** válidos, pero Render ofrecía el flujo más simple con Blueprint y Docker.
- **Conexión directa a Supabase:** no funciona en Render por IPv6.
- **Migraciones manuales:** más control, pero propensas a olvidos; `migrate deploy` es idempotente.

## Consecuencias

- Un `git push` puede reconstruir y desplegar automáticamente.
- La migración en el arranque simplifica el plan Free, pero acopla el arranque al esquema.
- El disco local es efímero (ver ADR-0009).
- El plan Free puede “dormir” por inactividad; la primera petición tarda en despertar.
- Las credenciales se configuran en el dashboard (`sync: false`), nunca en el repo.
