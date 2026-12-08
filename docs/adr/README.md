# Architecture Decision Records (ADR)

Registro de las decisiones de arquitectura relevantes del backend. Cada ADR documenta el contexto, la
decisión, las alternativas consideradas y las consecuencias.

| ADR | Decisión | Estado |
| :--- | :--- | :--- |
| [0001](0001-node-express-typescript.md) | Node.js + Express + TypeScript como stack HTTP | Aceptado |
| [0002](0002-postgresql-prisma.md) | PostgreSQL + Prisma como persistencia | Aceptado |
| [0003](0003-arquitectura-en-capas.md) | Arquitectura en capas con dominio puro | Aceptado |
| [0004](0004-maquina-estados-bloqueo-optimista.md) | Máquina de estados explícita y bloqueo optimista | Aceptado |
| [0005](0005-sla-calendario-laboral.md) | SLA con calendario laboral de Ecuador | Aceptado |
| [0006](0006-jwt-refresh-rotation.md) | JWT de acceso corto + refresh rotativo en cookie | Aceptado |
| [0007](0007-contratos-zod-compartidos.md) | Contratos Zod compartidos entre API y frontend | Aceptado |
| [0008](0008-sse-notificaciones.md) | SSE para notificaciones en tiempo real | Aceptado |
| [0009](0009-almacenamiento-local-adjuntos.md) | Almacenamiento local de adjuntos | Aceptado |
| [0010](0010-docker-render-supabase.md) | Docker + Render + Supabase como despliegue | Aceptado |
| [0011](0011-bajas-logicas.md) | Bajas lógicas en lugar de borrado físico | Aceptado |
| [0012](0012-logging-request-id.md) | Logging estructurado con `requestId` | Aceptado |

## Cuándo crear un ADR

Crea un ADR cuando la decisión:

- Afecta a la estructura del sistema o a más de un módulo.
- Introduce una dependencia o tecnología relevante.
- Tiene alternativas razonables y un impacto difícil de revertir.
- Cambia el contrato con el frontend o con la operación.

## Formato

```
# ADR NNNN — Título

- Estado: Propuesto | Aceptado | Reemplazado por ADR-XXXX | Deprecado
- Fecha: AAAA-MM-DD
- Contexto
- Decisión
- Alternativas consideradas
- Consecuencias
```
