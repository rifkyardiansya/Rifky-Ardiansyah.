# syntax=docker/dockerfile:1
# =====================================================================
#  Restoran Nusantara — Multi-stage Dockerfile
# =====================================================================

# ---------------------------------------------------------------------
# Stage 1 — Dependencies
# better-sqlite3 memerlukan toolchain build saat instalasi.
# ---------------------------------------------------------------------
FROM node:22-bookworm-slim AS deps
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 make g++ ca-certificates \
 && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json ./
# npm ci guarantees the exact dependency tree from the lockfile.
RUN npm ci --include=dev

# ---------------------------------------------------------------------
# Stage 2 — Builder (Next.js production build)
# ---------------------------------------------------------------------
FROM node:22-bookworm-slim AS builder
WORKDIR /app

ENV NEXT_TELEMETRY_DISABLED=1
ENV BUILD_STANDALONE=true

COPY --from=deps /app/node_modules ./node_modules
COPY . .

RUN npm run build

# ---------------------------------------------------------------------
# Stage 3 — Runner (ukuran minimal, non-root, hanya production deps)
# ---------------------------------------------------------------------
FROM node:22-bookworm-slim AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
ENV DATABASE_FILE=/app/data/restoran.db

# curl dipakai oleh HEALTHCHECK di bawah.
RUN apt-get update && apt-get install -y --no-install-recommends curl \
 && rm -rf /var/lib/apt/lists/*

# Jumlah worker Next.js yang sesuai jumlah CPU kontainer.
RUN set -eux; \
    case "$(nproc)" in \
      2) workers=2 ;; \
      4) workers=4 ;; \
      *) workers=8 ;; \
    esac; \
    printf 'ENV NEXT_WEBPACK_WORKERS=%s\n' "$workers" > .env.production

# Non-root user demi keamanan (blueprint Security Layer 3)
RUN groupadd --system --gid 1001 nodejs \
 && useradd  --system --uid 1001 --gid nodejs nextjs

COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

# Direktori data (SQLite) harus bisa ditulis oleh user non-root.
RUN mkdir -p /app/data && chown -R nextjs:nodejs /app/data
VOLUME ["/app/data"]

USER nextjs

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD curl -fsS http://127.0.0.1:3000/api/health || exit 1

CMD ["node", "server.js"]