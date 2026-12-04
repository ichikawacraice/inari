# A chave das cotas fica no Keychain por um ajudante fixo, fora do app

**Data:** 2026-12-04
**Status:** accepted

## Contexto

A chave que abre os logins das contas (derivada da senha "Claude Safe Storage") só vivia na memória do Inari. Cada reabertura a perdia: em 04/12 foram 47 reaberturas (quase todas rebuilds), e as cotas ficaram paradas até alguém clicar em "Ler cotas" e permitir o aviso do `security`.

O operador aprovou guardar a chave (não a senha) num item próprio do Inari no Keychain, liberado só para o Inari assinado com a identidade local (INA-Q47). Medido em 04/12 (INA-F31, sonda em linha de comando):
- O item gravado por um binário assinado com "Inari Dev Local" leva a lista de apps pelo requisito estável (`identifier … and certificate leaf = H"…"`), mas a lista de partição leva o `cdhash` do binário: certificado autoassinado não tem Team ID.
- Outro build com a mesma identidade não lê o item sem aviso (`-25293` com a interação desligada). Cada rebuild pediria a senha do chaveiro.
- `kSecUseAuthenticationUIFail` não segura esse aviso no chaveiro de login; só `SecKeychainSetUserInteractionAllowed(false)` segura.

## Decisão

Ajudante fixo, aprovado na INA-Q52:
- O alvo `inari-cofre` vai no pacote (`Contents/Helpers`, identifier `dev.ichikawa.inari.cofre`) e o Inari o copia para `~/Library/Application Support/Inari/cofre/inari-cofre-v<N>`. Só recopia quando `AjudanteDoCofre.versao` sobe ou a cópia instalada não confere com o requisito do cofre e o mesmo certificado do Inari. Os rebuilds do Inari não mexem nele, então o Keychain continua reconhecendo quem grava e lê.
- Só o ajudante toca o item (serviço `dev.ichikawa.inari.chave-das-cotas`, conta `chave-<cdhash do ajudante>`). A chave vai pela entrada e volta pela saída, em hex, nunca por argumento.
- O ajudante desliga a interação do Keychain (item que não se lê em silêncio = sem chave) e só atende um processo pai que satisfaz `identifier "dev.ichikawa.inari" and certificate leaf = H"<folha que assina o ajudante>"`.
- O `LeitorDeCotas` recebe o cofre por protocolo (`CofreDaChave`). Guarda a chave só depois que ela decifrou um login, retoma ao abrir e apaga quando ela não abre nenhum login.
- Sem a identidade (ad hoc, `swift run`), o Inari não usa o cofre e volta ao gesto, sem aviso.

## Alternativas consideradas

### Item do próprio Inari (o aprovado na INA-Q47)
- **Prós:** sem binário extra.
- **Contras:** aviso de senha do chaveiro a cada rebuild (medido), e o objetivo era justamente ler sozinho depois dos rebuilds.

### Arquivo 0600 com a chave
- **Prós:** simples, sem Keychain.
- **Contras:** qualquer programa do usuário lê sem conferir quem é.

### Certificado Apple Development (com Team ID, partição estável)
- **Prós:** o item do próprio Inari funcionaria entre builds.
- **Contras:** exige Xcode e Apple ID, já rejeitado no ADR da assinatura local.

### "Permitir sempre" no aviso do `security`
- **Contras:** libera a senha do Claude a qualquer processo que use o comando. Rejeitado na INA-Q47.

## Consequências

- O contrato "segredo só em memória" muda: a chave derivada (não a senha) fica no Keychain do usuário até não servir mais.
- A garantia é a mesma da identidade local: um programa do usuário que assine código com "Inari Dev Local" (o `codesign` tem a chave liberada, ver ADR da assinatura) consegue se passar pelo Inari e pedir a chave ao ajudante. Em Mac compartilhado, não crie a identidade.
- Mudou o código do `inari-cofre`? Suba `AjudanteDoCofre.versao`. O ajudante novo não lê o item do velho: a primeira leitura volta a pedir o clique em "Ler cotas", uma vez. Esquecer de subir não quebra nada (o ajudante instalado continua o velho).
- O ajudante usa `SecKeychainSetUserInteractionAllowed` (obsoleto desde 10.10, ainda funciona): o build mostra um aviso de obsolescência.
- Itens de versões velhas são apagados quando o Keychain deixa; os que ele não deixa apagar sem aviso ficam órfãos e inofensivos.
