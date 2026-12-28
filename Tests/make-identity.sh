#!/bin/bash
# Makes a throwaway certificate chain, p12 and profile for signing-checks. Usage: make-identity.sh <folder>
# Nothing here is a real Apple identity, and nothing is kept after the check.
set -euo pipefail
cd "$1"
cat > ca.cnf <<'CONF'
[req]
distinguished_name = dn
prompt = no
[dn]
CN = $ENV::CHECK_NAME
OU = CHECKTEAM1
[ca]
basicConstraints = critical, CA:TRUE
keyUsage = critical, keyCertSign, digitalSignature
subjectKeyIdentifier = hash
[leaf]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
extendedKeyUsage = codeSigning, emailProtection
CONF
make_key() { openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$1.key" 2>/dev/null; }
make_key root & make_key middle & make_key leaf & wait
CHECK_NAME="Check Root" openssl req -x509 -new -key root.key -config ca.cnf -extensions ca -days 2 -out root.pem
CHECK_NAME="Check Middle" openssl req -new -key middle.key -config ca.cnf -out middle.csr
CHECK_NAME="Check Leaf" openssl req -new -key leaf.key -config ca.cnf -out leaf.csr
CHECK_NAME=- openssl x509 -req -in middle.csr -CA root.pem -CAkey root.key -set_serial 2 -days 2 \
    -extfile ca.cnf -extensions ca -out middle.pem 2>/dev/null
CHECK_NAME=- openssl x509 -req -in leaf.csr -CA middle.pem -CAkey middle.key -set_serial 3 -days 2 \
    -extfile ca.cnf -extensions leaf -out leaf.pem 2>/dev/null
cat middle.pem root.pem > chain.pem
openssl pkcs12 -export -inkey leaf.key -in leaf.pem -certfile chain.pem -passout pass:check -out check.p12
cat > profile.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>TeamIdentifier</key>
	<array><string>CHECKTEAM1</string></array>
	<key>Entitlements</key>
	<dict>
		<key>keychain-access-groups</key>
		<array><string>CHECKTEAM1.*</string></array>
		<key>application-identifier</key>
		<string>CHECKTEAM1.*</string>
		<key>com.apple.developer.team-identifier</key>
		<string>CHECKTEAM1</string>
	</dict>
</dict>
</plist>
PLIST
openssl cms -sign -binary -nodetach -in profile.plist -signer leaf.pem -inkey leaf.key -outform DER -out check.mobileprovision
