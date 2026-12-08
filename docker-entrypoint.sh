#!/bin/sh
set -e

# Render Free no ejecuta preDeployCommand. Como `prisma migrate deploy` es
# idempotente, se aplica al arrancar. Se puede desactivar con RUN_MIGRATIONS=false
# si las migraciones se ejecutan desde fuera del contenedor.
if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  echo "[servigest-api] Aplicando migraciones con Prisma..."
  ./node_modules/.bin/prisma migrate deploy
fi

exec "$@"
