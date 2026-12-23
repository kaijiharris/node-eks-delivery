# Small, current Node LTS image. Dependencies first, so Docker caches them between builds.
FROM node:24-alpine
WORKDIR /app
COPY package.json package-lock.json ./
# Install the app's dependencies, then remove npm itself: the app never runs it, and a package
# manager left in the image is more code for an attacker to use and for scanners to flag.
RUN npm ci --omit=dev \
 && rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack
COPY server.js ./
# 8080: the app. 9091: /metrics for Prometheus, which the load balancer never forwards to.
ENV NODE_ENV=production PORT=8080 METRICS_PORT=9091
EXPOSE 8080 9091
# Run as the unprivileged "node" user that the image already includes.
USER node
CMD ["node", "server.js"]
