FROM node:20-bookworm-slim AS build

WORKDIR /app
RUN corepack enable
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl \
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
RUN apt-get update \
  && apt-get install -y --no-install-recommends openssl \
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
