#!/bin/bash
# One-time: create a stable self-signed code-signing identity "Velox Dev".
# A stable identity means macOS TCC permission grants (mic, Input Monitoring,
# Accessibility) survive rebuilds — literal ad-hoc signing (-s -) would reset
# them on every build.
set -euo pipefail

CERT_NAME="Velox Dev"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

if security find-identity -v -p codesigning | grep -q "$CERT_NAME"; then
    echo "Identity '$CERT_NAME' already exists — nothing to do."
    exit 0
fi

cd "$WORKDIR"

openssl req -x509 -newkey rsa:2048 -keyout velox-dev.key -out velox-dev.crt \
    -days 3650 -nodes -subj "/CN=$CERT_NAME" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=critical,codeSigning" \
    -addext "basicConstraints=critical,CA:false"

openssl pkcs12 -export -out velox-dev.p12 -inkey velox-dev.key -in velox-dev.crt \
    -name "$CERT_NAME" -passout pass:velox

security import velox-dev.p12 -k "$KEYCHAIN" -P velox \
    -T /usr/bin/codesign -T /usr/bin/security

# Trust the cert for code signing at user level (may show a GUI auth prompt once).
security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" velox-dev.crt

echo "Created and trusted identity '$CERT_NAME'."
security find-identity -v -p codesigning | grep "$CERT_NAME" || true
