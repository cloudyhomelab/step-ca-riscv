#!/usr/bin/env bash
# Usage: smoke.sh <dir-with-debs>
# Runs as root inside a disposable debian:trixie container. Installs the
# step-ca and step-cli .debs, then runs the PKCS#11 intermediate-key flow
# against SoftHSM2 and issues a certificate.

set -euxo pipefail

debs=$1
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends ca-certificates curl softhsm2 opensc openssl pkcs11-provider gdb
apt-get install -y -qq "$debs"/step-ca_*.deb "$debs"/step-cli_*.deb

step version
step-ca version

module=/usr/lib/softhsm/libsofthsm2.so
pin=1234
work=$(mktemp -d)
cd "$work"

softhsm2-util --init-token --free --label smoke --pin "$pin" --so-pin 5678
pkcs11-tool --module "$module" --token-label smoke --login --pin "$pin" \
  --keypairgen --key-type EC:prime256v1 --label intermediate --id 01

step certificate create "Smoke Root" root.crt root.key --profile root-ca --no-password --insecure

# no-deinit: SoftHSM2 (like OpenSC) uses OpenSSL itself, and finalizing it from
# inside OpenSSL's provider teardown can crash the process.
cat > openssl.cnf <<EOF
openssl_conf = openssl_init
[openssl_init]
providers = provider_sect
[provider_sect]
default = default_sect
pkcs11 = pkcs11_sect
[default_sect]
activate = 1
[pkcs11_sect]
pkcs11-module-path = $module
pkcs11-module-quirks = no-deinit
activate = 1
EOF
csr=(req -new -key "pkcs11:token=smoke;object=intermediate;type=private?pin-value=$pin"
  -subj "/CN=Smoke Intermediate" -out intermediate.csr)
if ! OPENSSL_CONF=$work/openssl.cnf openssl "${csr[@]}"; then
  ls -l intermediate.csr || true
  OPENSSL_CONF=$work/openssl.cnf PKCS11_PROVIDER_DEBUG=file:/dev/stderr,level:2 \
    gdb -q -batch -ex run -ex bt --args openssl "${csr[@]}" || true
  exit 1
fi
openssl req -verify -noout -in intermediate.csr
step certificate sign --profile intermediate-ca intermediate.csr root.crt root.key > intermediate.crt

cat > ca.json <<EOF
{
  "root": "$work/root.crt",
  "crt": "$work/intermediate.crt",
  "key": "pkcs11:token=smoke;object=intermediate",
  "kms": {
    "type": "pkcs11",
    "uri": "pkcs11:module-path=$module;token=smoke?pin-value=$pin"
  },
  "address": "127.0.0.1:9443",
  "dnsNames": ["localhost"],
  "authority": { "provisioners": [] }
}
EOF
ca=(--ca-url https://localhost:9443 --root root.crt)
echo smoke-password > provisioner.pass
# Edits ca.json directly only because the CA is not running yet.
step ca provisioner add smoke --type JWK --create --password-file provisioner.pass \
  --ca-config ca.json "${ca[@]}"

step-ca ca.json > step-ca.log 2>&1 &
ca_pid=$!
trap 'kill "$ca_pid" 2>/dev/null || true; cat "$work/step-ca.log"' EXIT

for _ in $(seq 60); do
  step ca health "${ca[@]}" && break
  sleep 1
done
step ca health "${ca[@]}"

step ca certificate smoke.example leaf.crt leaf.key "${ca[@]}" \
  --provisioner smoke --provisioner-password-file provisioner.pass
step certificate verify leaf.crt --roots root.crt
step certificate inspect leaf.crt --short
