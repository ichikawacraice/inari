#!/usr/bin/env bash
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
cd "$raiz"

swift build -c release
swift build -c release --product InariMidia
produtos="$(swift build -c release --show-bin-path)"

app="$raiz/build/Inari.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"

cp "$produtos/Inari" "$app/Contents/MacOS/Inari"
cp "$produtos/inari-hook" "$app/Contents/Helpers/inari-hook"
cp "$produtos/inari-cofre" "$app/Contents/Helpers/inari-cofre"
cp "$produtos/libInariMidia.dylib" "$app/Contents/Helpers/libInariMidia.dylib"
cp -R "$produtos/Inari_Inari.bundle" "$app/Contents/Resources/"
cp "$raiz/scripts/Info.plist" "$app/Contents/Info.plist"
cp "$raiz/scripts/icone/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"

# Identidade estável (scripts/criar-identidade.sh) mantém a Acessibilidade entre builds; sem ela, ad hoc.
identidade="${INARI_IDENTIDADE:-Inari Dev Local}"
hash_da_identidade="$( { security find-identity -v -p codesigning || true; } \
    | awk -v nome="\"$identidade\"" 'index($0, nome) { print $2; exit }')"
if [[ -n "$hash_da_identidade" ]]; then
    assinatura="$hash_da_identidade"
    echo "Assinando com \"$identidade\"."
else
    assinatura="-"
    echo "Aviso: identidade \"$identidade\" não encontrada; assinando ad hoc." >&2
    echo "A permissão de Acessibilidade se perde a cada build. Rode scripts/criar-identidade.sh uma vez." >&2
fi

assinar() {
    codesign --force -s "$1" "$app/Contents/Helpers/inari-hook" \
        && codesign --force -s "$1" "$app/Contents/Helpers/libInariMidia.dylib" \
        && codesign --force -s "$1" -i dev.ichikawa.inari.cofre "$app/Contents/Helpers/inari-cofre" \
        && codesign --force -s "$1" "$app"
}
if ! assinar "$assinatura"; then
    [[ "$assinatura" == "-" ]] && exit 1
    echo "Aviso: a assinatura com \"$identidade\" falhou (chaveiro trancado ou licença negada?); assinando ad hoc." >&2
    assinar "-"
fi
codesign --verify --strict "$app"
echo "$app"
