# Modelo Nevuno: Next.js (saída standalone).
# Três estágios: dependências, build e uma imagem final só com o necessário.

# Node 26 é a versão LTS ativa; alpine deixa a imagem pequena.
FROM node:26-alpine AS base
WORKDIR /app
# Desliga a telemetria do Next no build e na execução.
ENV NEXT_TELEMETRY_DISABLED=1

# Estágio 1: instala as dependências. Só os manifestos entram aqui, então
# o Docker reaproveita esta camada enquanto o package-lock.json não mudar.
FROM base AS deps
COPY package.json package-lock.json ./
# Todas as dependências, inclusive as de desenvolvimento: o next build
# precisa do TypeScript.
RUN npm ci

# Usa pnpm? Troque as duas instruções acima por estas. O Node 25+ não traz
# mais o Corepack, por isso ele é instalado antes:
# COPY package.json pnpm-lock.yaml ./
# RUN npm install -g corepack && corepack enable && pnpm install --frozen-lockfile

# Estágio 2: gera o build de produção.
FROM base AS build
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# Variáveis NEXT_PUBLIC_* entram no JavaScript do navegador durante o build,
# não na execução. Declare cada uma como ARG e ENV, por exemplo:
# ARG NEXT_PUBLIC_API_URL
# ENV NEXT_PUBLIC_API_URL=$NEXT_PUBLIC_API_URL
# A pasta public é opcional no Next; criar garante que o COPY abaixo funcione.
RUN mkdir -p public && npm run build

# Estágio 3: imagem final, sem node_modules completo nem código-fonte.
FROM base AS runner
# HOSTNAME=0.0.0.0 faz o server.js do standalone ouvir fora do container.
ENV NODE_ENV=production HOSTNAME=0.0.0.0
# O standalone traz server.js e só as dependências que o app usa.
COPY --from=build --chown=node:node /app/.next/standalone ./
# Arquivos estáticos e a pasta public não entram no standalone; copie à mão.
COPY --from=build --chown=node:node /app/.next/static ./.next/static
COPY --from=build --chown=node:node /app/public ./public
# Roda como o usuário node, nunca como root.
USER node
# Porta padrão. O Nevuno lê o EXPOSE e passa o mesmo valor em PORT, que o
# server.js do standalone já respeita.
EXPOSE 3000
# node direto (sem npm start) para receber o SIGTERM e encerrar limpo.
CMD ["node", "server.js"]

# O que mudar no seu projeto:
# - next.config: defina output: "standalone", senão .next/standalone não existe.
# - Porta: troque o EXPOSE se o app usa outra porta.
# - Build: cada NEXT_PUBLIC_* vira ARG + ENV no estágio de build.
# - Variáveis de execução (segredos, DATABASE_URL) vão no Nevuno, nunca aqui.
