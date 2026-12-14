#!/bin/bash
# Creates a stable self-signed code-signing identity, "Bolo Self-Signed", in the login keychain.
# Release builds are signed with it, so macOS keeps Microphone and Accessibility permissions
# across updates (an ad-hoc signature changes every build and resets them).
# No Apple Developer account needed. Safe to run again: it does nothing if the identity exists.
#
# Also writes a backup .p12 to ~/bolo/.secrets/ (git-ignored). Its passphrase is stored in the
# login keychain as the generic password "Bolo Self-Signed p12" (account "bolo").
set -euo pipefail

NAME="Bolo Self-Signed"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
SECRETS="${BOLO_SECRETS:-$REPO/.secrets}"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "✓ \"$NAME\" is already in the login keychain."
    security find-certificate -c "$NAME" -Z "$KEYCHAIN" | grep SHA-1
    exit 0
fi

OPENSSL=$(command -v /opt/homebrew/bin/openssl || command -v openssl)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
umask 077

cat > "$WORK/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
O = Bolo
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
CNF

"$OPENSSL" req -new -x509 -newkey rsa:3072 -nodes -days 3650 -sha256 \
    -config "$WORK/cert.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null

PASS=$("$OPENSSL" rand -base64 24)
# macOS's importer needs the legacy PKCS#12 encryption.
"$OPENSSL" pkcs12 -export -legacy -name "$NAME" -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -out "$WORK/bolo.p12" -passout "pass:$PASS"

# -T lets codesign use the key without a prompt.
security import "$WORK/bolo.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign -T /usr/bin/security

mkdir -p "$SECRETS"
cp "$WORK/bolo.p12" "$SECRETS/Bolo-Self-Signed.p12"
cp "$WORK/cert.pem" "$SECRETS/Bolo-Self-Signed.cer.pem"
security add-generic-password -U -a bolo -s "Bolo Self-Signed p12" -l "Bolo Self-Signed p12 passphrase" -w "$PASS" "$KEYCHAIN"

echo "✓ Created \"$NAME\" (valid 10 years)."
echo "  Backup: $SECRETS/Bolo-Self-Signed.p12"
echo "  Passphrase: security find-generic-password -a bolo -s 'Bolo Self-Signed p12' -w"
security find-certificate -c "$NAME" -Z "$KEYCHAIN" | grep SHA-1
