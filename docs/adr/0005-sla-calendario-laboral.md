# ADR 0005 — SLA con calendario laboral de Ecuador

- **Estado:** Aceptado
- **Fecha:** 2026-11-29

## Contexto

Los plazos de atención no son horas corridas: la operación trabaja de lunes a viernes, de 08:00 a
17:00, con una pausa de almuerzo de 13:00 a 14:00, en la zona `America/Guayaquil` (UTC-5), y excluye
feriados nacionales/locales. Calcular el vencimiento en horas corridas produciría fechas irreales.

## Decisión

Implementar un **motor de SLA puro** (`src/domain/sla/sla-engine.ts`) que:

- Avanza en minutos laborables, saltando noches, almuerzo, fines de semana y feriados.
- Lee las horas objetivo por prioridad de `system_parameters`.
- Acumula pausas (`PENDIENTE_INFO`) y recalcula `dueAt` al reanudar.
- Marca como vencidas solo las solicitudes abiertas.

Configuración por defecto: 08:00–17:00, almuerzo 13:00–14:00, UTC-5, lunes a viernes.

## Alternativas consideradas

- **Horas corridas (24/7):** simple, pero incorrecto para la operación.
- **Librería externa de calendario:** añade dependencia y rigidez; el cálculo es acotado.
- **Cálculo en el frontend:** inconsistente entre clientes y manipulable.

## Consecuencias

- El vencimiento refleja la realidad operativa.
- Los feriados se administran en la tabla `holidays`.
- Cambiar la jornada o el almuerzo requiere ajustar la configuración (y, si aplica, el parámetro).
- Las pruebas deben cubrir fines de semana, almuerzo, feriados y pausas.
