# ADR 0002 — PostgreSQL + Prisma como persistencia

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

El dominio tiene relaciones claras (clientes → sedes → equipos → solicitudes), estados, historial y
necesidad de transacciones y bloqueo de filas. Se requería integridad referencial y consultas
complejas para el panel.

## Decisión

Usar **PostgreSQL 16** como base de datos y **Prisma 5** como ORM y herramienta de migraciones.
El esquema autoritativo vive en `prisma/schema.prisma`; las migraciones en `prisma/migrations/`.
Los SQL canónicos de `database/` documentan extensiones, roles, estados y seed.

## Alternativas consideradas

- **MySQL/MariaDB:** válido, pero PostgreSQL ofrece `JSONB`, `citext`, UUID y mejores garantías para
  el historial y los parámetros.
- **MongoDB:** flexible, pero el dominio es relacional y requiere integridad y transacciones.
- **SQL crudo con un query builder:** más control, pero más código y menos seguridad de tipos.
- **TypeORM/Sequelize:** menor ergonomía de tipos que Prisma en este proyecto.

## Consecuencias

- Migraciones versionadas y reproducibles (`prisma migrate deploy`).
- Tipos generados a partir del esquema.
- Se usan extensiones `uuid-ossp` y `citext`.
- Las consultas muy específicas (dashboard, bloqueo `FOR UPDATE`) se implementan con Prisma o SQL
  controlado.
- El SQL canónico debe mantenerse alineado con el esquema Prisma.
