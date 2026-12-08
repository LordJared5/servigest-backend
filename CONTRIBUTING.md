# Contribuir a ServiGest Ecuador — API

Gracias por contribuir. Esta guía resume el flujo; los detalles están en
[docs/09 — Estándares y flujo de trabajo](docs/09-estandares.md).

## Requisitos

- Node.js 20+
- pnpm 12.26.0 vía Corepack
- PostgreSQL 16+ (o Docker)

## Puesta en marcha

```powershell
corepack pnpm install --frozen-lockfile
copy .env.example .env    # ajustar DATABASE_URL, JWT_SECRET, CORS_ORIGIN y WEB_URL
corepack pnpm prisma:generate
corepack pnpm exec prisma migrate deploy
corepack pnpm dev
```

Guía completa: [docs/05 — Instalación](docs/05-instalacion.md).

## Flujo de ramas

```powershell
git switch main
git pull --ff-only
git switch -c dev/<tu-nombre>
```

- `main` es la rama desplegable.
- Trabaja en `dev/<tu-nombre>` (o `feature/<tema>`, `fix/<tema>`).
- Abre un pull request hacia `main`.

## Commits

Usa Conventional Commits:

```
feat(solicitudes): permitir reasignación con motivo
fix(auth): corregir expiración del refresh token
docs(api): documentar códigos de error
```

## Antes de abrir el PR

```powershell
corepack pnpm typecheck
corepack pnpm test
corepack pnpm build
```

Si cambias el contrato HTTP, actualiza `packages/shared` **en este repo y en `servigest-web`**, y
documenta el cambio en `docs/01-api.md`.

## Estilo

- TypeScript estricto, sin `any` innecesario.
- Nombres de dominio en español; términos técnicos estándar en inglés.
- Errores con `ErrorDominio`; no expongas stack traces.
- Sin secretos ni `.env` en el commit.

## Documentación

- API: `docs/01-api.md`
- Datos: `docs/02-modelo-datos.md`
- Reglas: `docs/03-reglas-negocio.md`
- Operación: `docs/04-operacion.md`
- Decisiones: `docs/adr/`

## Seguridad

No reportes vulnerabilidades en issues públicos. Contacta de forma privada al equipo responsable.
