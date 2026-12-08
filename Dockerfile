FROM node:20-bookworm-slim AS build

WORKDIR /app
# Corepack descarga pnpm con el fetch de Node, que no respeta el proxy del
# entorno y falla dentro de Docker. npm sí lo respeta y deja pnpm global.
ENV NODE_OPTIONS=--dns-result-order=ipv4first
RUN npm install -g pnpm@12.26.0 --no-audit --no-fund --fetch-retries=5 \
  && pnpm --version
# Prisma necesita libssl.so.3, no el binario `openssl`.
RUN apt-get -o Acquire::Retries=5 update \
  && apt-get -o Acquire::Retries=5 install -y --no-install-recommends libssl3 \
  && rm -rf /var/lib/apt/lists/*

# El link a packages/shared necesita que el directorio exista antes de instalar.
# pnpm-workspace.yaml aporta allowBuilds (Prisma/esbuild) en pnpm 12.
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY packages/shared/package.json packages/shared/package.json
# pnpm 12 bloquea scripts de build por defecto: autorizar Prisma y esbuild explícitamente.
RUN pnpm install --frozen-lockfile --allow-build=@prisma/client,@prisma/engines,prisma,esbuild

COPY packages/shared packages/shared
COPY src src
COPY prisma prisma
COPY tsconfig.json tsconfig.build.json ./
RUN pnpm build

FROM node:20-bookworm-slim AS runtime

WORKDIR /app
ENV NODE_ENV=production
ENV PORT=3000
# Render no soporta IPv6: preferir IPv4 al resolver el host del pooler de Supabase.
ENV NODE_OPTIONS=--dns-result-order=ipv4first
# Prisma necesita libssl.so.3, no el binario `openssl`.
RUN apt-get -o Acquire::Retries=5 update \
  && apt-get -o Acquire::Retries=5 install -y --no-install-recommends libssl3 \
  && rm -rf /var/lib/apt/lists/*
RUN useradd --create-home --shell /usr/sbin/nologin servigest

COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/package.json ./package.json
COPY --from=build /app/packages/shared/package.json ./packages/shared/package.json
COPY --from=build /app/packages/shared/dist ./packages/shared/dist
COPY --from=build /app/dist ./dist
COPY --from=build /app/prisma ./prisma
COPY database ./database
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

RUN mkdir -p /app/storage \
  && chmod +x /usr/local/bin/docker-entrypoint.sh \
  && chown -R servigest:servigest /app

USER servigest
EXPOSE 3000
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["node", "dist/main.js"]
