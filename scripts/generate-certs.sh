#!/usr/bin/env sh
# Génère un certificat TLS auto-signé de DÉVELOPPEMENT pour le reverse proxy.
set -eu
mkdir -p certs
openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout certs/server.key -out certs/server.crt \
  -subj "/C=CM/ST=Adamaoua/L=Ngaoundere/O=NgaoUni EDT/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
chmod 644 certs/server.key   # lisible par l'utilisateur non-root du conteneur (dev uniquement)
echo "Certificat généré dans ./certs (server.crt / server.key)"
