# ADR 0003 — Arquitectura en capas con dominio puro

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Las reglas de negocio (transiciones de estado, cálculo de SLA, asignación) son el núcleo del sistema
y deben poder probarse sin levantar Express ni una base de datos. A la vez, el código HTTP y la
persistencia deben poder cambiar sin reescribir las reglas.

## Decisión

Organizar el backend en capas:

```
presentation (middlewares, rutas)
    → modules (controller → service → repository)
        → domain (reglas puras)
    ← infrastructure (Prisma, correo, logging, SSE)
```

- `domain/` no importa Express ni Prisma.
- Los servicios orquestan transacciones e invocan reglas de dominio.
- Los repositorios implementan interfaces consumidas por los servicios.

## Alternativas consideradas

- **Controladores con lógica directamente:** más rápido al inicio, pero difícil de probar y mantener.
- **Arquitectura hexagonal completa con puertos/adaptadores formales:** más ceremoniosa de lo que el
  tamaño del proyecto justifica.
- **Monolito por capas técnicas (todos los controllers juntos):** menos cohesión por dominio.

## Consecuencias

- Las reglas se prueban con pruebas unitarias rápidas.
- Cada módulo es cohesivo y fácil de ubicar.
- Hay más archivos por funcionalidad (controller, service, repository, routes).
- La frontera se respeta por convención y revisión de código.
