#!/usr/bin/env bash
# Creates "Apoena Store Self-Signed", a code-signing identity in the login keychain, for a Mac without a
# Developer ID, so every build keeps the same signature (an ad-hoc one changes every build).
#
# Asks for the login keychain password once, to put codesign on the key's partition list;
# otherwise the first build blocks on a keychain prompt nobody may see. Idempotent.
set -euo pipefail

CERT_CN="Apoena Store Self-Signed"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
OPENSSL=/usr/bin/openssl
P12_PASSWORD=apoena-store-transient

authorise_codesign() {
	if [ ! -t 0 ]; then
		echo "! Not running in a terminal, so codesign cannot be authorised now."
		echo "  Re-run scripts/setup-signing.sh from a terminal, or the first build will hang"
		echo "  on an invisible keychain prompt."
		return 0
	fi

	printf 'Login keychain password (not echoed, not stored): '
	IFS= read -rs keychain_password
	printf '\n'

	if security set-key-partition-list \
		-S apple-tool:,apple:,codesign: \
		-s -k "$keychain_password" "$KEYCHAIN" >/dev/null 2>&1; then
		echo "✓ codesign is authorised to use the key — no prompt on first build."
	else
		echo "! Could not set the partition list; the password may have been wrong."
		echo "  The first build will show a keychain prompt instead — click Always Allow."
	fi
	unset keychain_password
}

if security find-certificate -c "$CERT_CN" "$KEYCHAIN" >/dev/null 2>&1; then
	echo "✓ Code-signing identity '$CERT_CN' already exists."
	echo "  Re-authorising codesign anyway, in case the partition list was never set."
	authorise_codesign
	exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/openssl.cnf" <<EOF
[ req ]
distinguished_name = dn
x509_extensions    = ext
prompt             = no

[ dn ]
CN = $CERT_CN

[ ext ]
basicConstraints = critical,CA:false
keyUsage         = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

echo "Generating a self-signed code-signing certificate…"
"$OPENSSL" req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
	-config "$tmp/openssl.cnf" \
	-keyout "$tmp/key.pem" -out "$tmp/cert.pem" 2>/dev/null

"$OPENSSL" pkcs12 -export \
	-inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
	-name "$CERT_CN" -out "$tmp/identity.p12" -passout "pass:$P12_PASSWORD"

echo "Importing it into your login keychain…"
security import "$tmp/identity.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign -A

authorise_codesign

echo "✓ Identity '$CERT_CN' is ready. Run scripts/build.sh next."
