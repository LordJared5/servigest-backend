#!/bin/sh
set -e

# Render Free no ejecuta preDeployCommand. Como `prisma migrate deploy` es
# idempotente, se aplica al arrancar. Se puede desactivar con RUN_MIGRATIONS=false
# si las migraciones se ejecutan desde fuera del contenedor.
if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
  echo "[servigest-api] Aplicando migraciones con Prisma..."
  if ! salida=$(./node_modules/.bin/prisma migrate deploy 2>&1); then
    echo "$salida"
    # P3005: el esquema ya tiene tablas, pero sin historial de migraciones.
    # Ocurre si la base se creó a mano en Supabase (SQL Editor). En ese caso
    # se marca la migración inicial como aplicada y se reintenta.
    if echo "$salida" | grep -q "P3005"; then
      echo "[servigest-api] Esquema existente sin historial. Marcando la migración inicial como aplicada..."
      ./node_modules/.bin/prisma migrate resolve --applied 20261129000000_init
      ./node_modules/.bin/prisma migrate deploy
    else
      exit 1
    fi
  fi
fi

exec "$@"
