#!/usr/bin/env bash
# Cria, uma vez por Mac, a identidade local que assina o Inari (certificado autoassinado de code signing).
# Com ela, o requisito de assinatura não muda entre builds e o macOS mantém a permissão de Acessibilidade.
#
# Mexe no chaveiro de login e nos ajustes de confiança do usuário: rode você mesmo, no Terminal.
# O macOS pede a sua senha para confiar no certificado. Desfazer: veja "Assinatura" no README.
set -euo pipefail

nome="${INARI_IDENTIDADE:-Inari Dev Local}"
chaveiro="$HOME/Library/Keychains/login.keychain-db"
openssl_do_sistema="/usr/bin/openssl" # LibreSSL: gera um .p12 que o `security import` aceita sem ajuste
validade_em_dias=3650

if security find-identity -v -p codesigning | grep -qF "\"$nome\""; then
    echo "A identidade \"$nome\" já existe e vale para assinar. Nada a fazer."
    exit 0
fi

temporaria="$(mktemp -d)"
trap 'rm -rf "$temporaria"' EXIT

# `find-certificate -c` acha nomes que *contêm* o texto: conta só os de nome exato.
iguais="$(security find-certificate -a -c "$nome" "$chaveiro" 2>/dev/null | grep -cF "\"alis\"<blob>=\"$nome\"" || true)"
if (( iguais > 1 )); then
    echo "Há $iguais certificados \"$nome\" no chaveiro de login. Apague os que sobram em Acesso às Chaves e rode de novo." >&2
    exit 1
fi

if (( iguais == 1 )); then
    if ! security find-identity -p codesigning "$chaveiro" | grep -qF "\"$nome\""; then
        echo "O certificado \"$nome\" está no chaveiro sem a chave. Apague-o e rode de novo:" >&2
        echo "  security delete-certificate -c \"$nome\" \"$chaveiro\"" >&2
        exit 1
    fi
    echo "O certificado \"$nome\" já está no chaveiro; falta só confiar nele."
    security find-certificate -c "$nome" -p "$chaveiro" >"$temporaria/certificado.pem"
else
    cat >"$temporaria/certificado.cnf" <<EOF
[req]
distinguished_name = nome
x509_extensions = extensoes
prompt = no
[nome]
CN = $nome
[extensoes]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF
    senha_do_pacote="$("$openssl_do_sistema" rand -hex 16)"
    "$openssl_do_sistema" req -x509 -newkey rsa:2048 -nodes -days "$validade_em_dias" \
        -config "$temporaria/certificado.cnf" \
        -keyout "$temporaria/chave.pem" -out "$temporaria/certificado.pem"
    "$openssl_do_sistema" pkcs12 -export -name "$nome" \
        -inkey "$temporaria/chave.pem" -in "$temporaria/certificado.pem" \
        -out "$temporaria/identidade.p12" -passout "pass:$senha_do_pacote"
    # -x: a chave não sai do chaveiro. -T: o codesign usa a chave sem pedir licença a cada build.
    security import "$temporaria/identidade.p12" -k "$chaveiro" -P "$senha_do_pacote" -x -T /usr/bin/codesign
fi

echo "Confiando no certificado só para assinar código (o macOS pede a sua senha)…"
security add-trusted-cert -r trustRoot -p codeSign -k "$chaveiro" "$temporaria/certificado.pem"

if ! security find-identity -v -p codesigning | grep -qF "\"$nome\""; then
    echo "A identidade \"$nome\" não ficou válida. Confira em Acesso às Chaves." >&2
    exit 1
fi

echo "Pronto: \"$nome\" vale para assinar."
echo "Próximos passos: scripts/montar-app.sh, abrir o app e ligar a Acessibilidade uma última vez."
