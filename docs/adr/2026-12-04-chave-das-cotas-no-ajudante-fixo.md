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
- **Migração entre versões (INA-F39):** o `instalar` não apaga mais os ajudantes de outras versões. O `CofreComMigracao` lê do ajudante atual; sem chave nele, lê de um ajudante de outra versão ainda instalado (maior ou menor, só se conferir com o requisito do cofre), grava no atual, pede ao velho que apague o próprio item, relê o atual (o v1 também tenta apagar "as outras" contas) e regrava se sumiu; só então apaga os binários velhos. Se o atual já tem a chave, não regrava (o ajudante apaga o próprio item antes de gravar): só apaga os velhos e confere. Se gravar no atual falha, o embrulho não pede aos velhos que apaguem; mas o próprio `guardar` do ajudante roda `apagarOutras()` mesmo quando o `SecItemAdd` falha, então nesse caso raro a chave fica só na memória e a próxima abertura pede permissão (conserto no ajudante fica para outra tarefa, porque mudar o ajudante exige subir a versão).
- **Permissão inevitável (INA-F39):** sem chave depois de tentar retomar (primeira vez, senha do Claude trocada, aviso negado), a aba Contas mostra "As cotas não estão sendo lidas…" com o botão "Permitir leitura" (outra mensagem da aba, como o fim de uma troca, tem a vez), e a ilha abre nela uma vez, se não houver aviso pendente. O aviso do macOS só aparece com o clique. Sem cofre (ad hoc) e sem o comando `security`, não avisa.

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
- A conferência do pai segura leitura casual (outro programa rodando o ajudante direto é recusado), não um programa malicioso rodando com o usuário. Formas baratas de enganá-la, sem precisar do `codesign`:
  - assinar código com "Inari Dev Local" (o `codesign` tem a chave liberada, ver ADR da assinatura);
  - criar o ajudante como neto e trocar a imagem do filho pelo Inari verdadeiro, mantendo o pid que o ajudante confere (`getppid()`);
  - abrir o Inari verdadeiro com `DYLD_INSERT_LIBRARIES` (o app não usa o runtime reforçado);
  - trocar o ajudante instalado depois que o Inari o conferiu, ao abrir, e receber a chave no próximo `guardar`.
  Uma defesa de verdade pediria XPC com conferência pelo audit token e o runtime reforçado no Inari (follow-up). Esse programa já poderia ler os logins cifrados e esperar o próximo "Ler cotas"; em Mac compartilhado, não crie a identidade.
- Mudou o código do `inari-cofre`? Suba `AjudanteDoCofre.versao`. O ajudante novo não lê o item do velho, mas o Inari migra a chave pelo velho ainda instalado, sem aviso (INA-F39). Esquecer de subir não quebra nada (o ajudante instalado continua o velho).
- Cada build gera um `inari-cofre` com cdhash diferente (medido: 5edad39d… instalado contra 789f0826… no pacote seguinte). Recopiar o ajudante na mesma versão (cópia apagada ou que não confere) perde a chave: volta a pedir permissão, agora com o aviso proativo.
- Builds de branch anterior à F39 ainda apagam o ajudante de outra versão ao abrir, e os anteriores à F31 nem têm cofre (medido em 04/12, 14:53–14:58: um build da worktree da F29 parou as cotas até o gesto). É só de quem testa branch velha; o usuário final não roda build velho.
- O ajudante usa `SecKeychainSetUserInteractionAllowed` (obsoleto desde 10.10, ainda funciona): o build mostra um aviso de obsolescência.
- Itens de versões velhas são apagados pelo próprio ajudante velho durante a migração; os que sobrarem ficam órfãos e inofensivos.
