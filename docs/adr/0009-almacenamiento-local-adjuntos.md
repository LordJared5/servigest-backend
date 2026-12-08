# ADR 0009 — Almacenamiento local de adjuntos

- **Estado:** Aceptado
- **Fecha:** 2026-11-29
- **Nota:** decisión válida para el alcance actual; revisar antes de escalar horizontalmente.

## Contexto

Las solicitudes necesitan evidencias (fotos, PDF). El volumen esperado es bajo y el despliegue de
referencia es un único contenedor. Se requiere una solución simple, sin dependencias externas.

## Decisión

Guardar los adjuntos en el **sistema de archivos local**:

- `STORAGE_DRIVER=local`.
- `STORAGE_LOCAL_PATH=./storage` (en Docker `/app/storage`).
- Metadatos en `request_attachments` con una `storage_key` única.
- Límite de 10 MB y MIME permitidos (PDF, PNG, JPEG, WebP).
- Validación de alcance antes de listar, descargar o eliminar.

## Alternativas consideradas

- **S3 / almacenamiento de objetos:** más adecuado para escalar y para discos efímeros, pero añade
  credenciales, costo y complejidad operativa.
- **Guardar binarios en PostgreSQL:** sencillo de respaldar, pero infla la base y empeora el
  rendimiento.
- **Servicio externo (Cloudinary, etc.):** dependencia adicional innecesaria para el volumen actual.

## Consecuencias

- Implementación simple y sin costo extra.
- En Render el disco es **efímero**: los archivos se pierden al redeploy si no se monta un disco
  persistente.
- No es adecuado para múltiples instancias sin almacenamiento compartido.
- Antes de escalar, migrar a S3 u objeto y abstraer el driver (la interfaz `IAlmacenamientoAdjuntos`
  ya existe).
