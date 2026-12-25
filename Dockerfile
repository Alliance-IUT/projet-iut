# ───────────── Étape 1 : compilation Flutter Web ─────────────
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app

COPY pubspec.yaml ./
RUN flutter pub get

COPY . .
# Génère le squelette web si le dossier web/ n'a pas été créé localement.
RUN if [ ! -d web ]; then flutter create . --platforms=web --project-name ngaouni_edt --org cm.ngaouni; fi
RUN flutter pub get && flutter build web --release

# ───────────── Étape 2 : serveur statique durci (non-root) ─────────────
FROM nginxinc/nginx-unprivileged:1.27-alpine
COPY nginx/web.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/ >/dev/null || exit 1
