# Inari

App do macOS (Swift 6, SwiftPM, macOS 15+) que mostra os avisos e pedidos de permissão do Claude Code numa ilha preta presa ao topo da tela, que cresce da pílula até o quadro.
Um hook (`inari-hook`) conversa com o app por um socket local; o operador aprova ou nega num cartão (permissão, pergunta, sessão parada, turno que falhou).

Contratos e formato do socket: `docs/contratos.md`. Plano: `docs/planos/2026-12-03-inari-v1.md`.

O cartão de sessão sugerida só aperta Criar sessão, Fazer aqui e Descartar no app do Claude com a permissão de Acessibilidade (pedida uma vez, ou em Ajustes › Geral); sem ela, só abre a sessão.

## Instalar

1. Uma vez por Mac: `scripts/criar-identidade.sh` (veja **Assinatura**). Sem ela, o app sai ad hoc e a Acessibilidade se perde a cada build.
2. `scripts/montar-app.sh` gera `build/Inari.app`, assinado com a identidade local se ela existir.
3. Copie para `/Applications` e abra.
4. Clique na ilha no topo da tela → engrenagem → **Todas as configurações** → **Geral** → **Instalar hooks**. A tela lista os eventos antes de gravar em `~/.claude/settings.json` e mostra o caminho do backup depois.
5. Abra sessões novas do Claude Code: hooks são lidos na abertura da sessão.

No Mac de desenvolvimento, `scripts/voltar-para-develop.sh` faz os passos 2 e 3 com a `origin/develop`: monta numa pasta só dela (`~/Developer/worktrees/inari/develop-app`), copia para `~/Applications/Inari.app`, fecha o Inari aberto e abre o novo. Rode depois de testar um build seu e depois de todo merge na `develop`. Instale os hooks (passo 4) a partir desse app, para não apontarem para um worktree que some.

O botão fica desabilitado fora de um `.app` (por exemplo, com `swift run`), porque o caminho gravado no hook é o do `inari-hook` dentro do `.app` em execução. Se mover o app, instale de novo.

## Assinatura

O macOS guarda a permissão de Acessibilidade presa à assinatura do app. Ad hoc, cada build tem assinatura nova e a permissão some. Com uma identidade local fixa, os builds seguintes ficam com o mesmo requisito de assinatura e a permissão fica.

- **Criar (uma vez):** `scripts/criar-identidade.sh` no Terminal. Gera o certificado autoassinado "Inari Dev Local" (só para assinar código, 10 anos), põe no chaveiro de login e confia nele só para assinar código; o macOS pede a sua senha. Faça o primeiro build você mesmo, no Terminal: se o macOS perguntar se o `codesign` pode usar a chave, escolha **Permitir sempre** (num build de agente o diálogo ficaria esperando).
- **Depois:** `scripts/montar-app.sh` e abra o app. Apague os registros que o Inari ad hoc deixou na Acessibilidade: ligar a chave de um registro velho mantém a assinatura antiga, e o macOS segue recusando o app novo.

  ```bash
  tccutil reset Accessibility dev.ichikawa.inari
  ```

  Em Ajustes do Sistema › Privacidade e Segurança › Acessibilidade, **+**, escolha o `Inari.app` e ligue a chave. É a última vez.
- **Conferir:** `scripts/conferir-acessibilidade.sh [caminho do .app]` imprime `AXIsProcessTrusted=true|false` sem fechar o Inari aberto. Sem caminho, confere `build/Inari.app`; a cópia em `/Applications` só dá o mesmo resultado se foi assinada pela mesma identidade.
- **Outro nome:** `INARI_IDENTIDADE="Meu nome"` nos dois scripts. `INARI_IDENTIDADE=- scripts/montar-app.sh` força o ad hoc.
- **Cuidado:** com a identidade criada, qualquer programa rodando com o seu usuário consegue, pelo `codesign`, assinar código que o macOS trata como o Inari e que já tem a Acessibilidade. Num Mac pessoal é aceitável; em máquina compartilhada, não crie.
- **Desfazer:** a confiança fica guardada à parte do certificado; tire as duas:

  ```bash
  security find-certificate -c "Inari Dev Local" -p > /tmp/inari-dev-local.pem
  security remove-trusted-cert /tmp/inari-dev-local.pem
  security delete-identity -c "Inari Dev Local"
  ```

  O `montar-app.sh` volta ao ad hoc.

## Desinstalar

1. Em **Todas as configurações** → **Geral**, **Remover hooks** (só tira o que é do Inari e faz backup antes).
2. Se estava ligado, desligue "Abrir ao ligar o Mac".
3. Saia do Inari e apague `/Applications/Inari.app` e, se quiser, `~/Library/Application Support/Inari/`.

Os backups `~/.claude/settings.json.bak-inari-*` ficam; apague quando quiser.

## Ilha

- Não há ícone na barra de menus: a pílula no topo (no notch, nos MacBooks que têm) faz esse papel. Clique nela para abrir; Recolher, Esc ou um clique fora fecham. Com a ilha aberta, um clique na raposinha sorteia um gesto feliz (carinho, comemoração, aceno ou troféu, sem repetir o anterior); seis dentro de 1 min fazem ela resmungar e ficar de cara brava por 2 min, sem aceitar clique. Enquanto um lembrete de água ou de alongar está aberto, ela repete bebendo água ou alongando; com os dois abertos, intercala; ao confirmar, comemora e sai daquele lembrete. Na birra, o lembrete ou a comemoração toca uma vez e ela volta à cara brava até completar os 2 min; depois, o lembrete aberto volta a repetir.
- Arte da raposinha: repouso, piscada e fala vêm do kit v1.3 (`Recursos/raposinha/v13-*`); as outras 27 poses vêm do kit v1.4 (a cara brava é a pose da ação do resmungo), como quadros PNG em `Recursos/raposinha/kit/<sequência>/`. Uma ação vai até a pose, fica ~1,5 s indo e voltando no trecho `acao` do kit e volta ao repouso (~2,2 s no total, quadros de 80 ms); o ouvindo entra pela transição do kit e segue em laço. Dissolve de 120 ms só nas sequências com menos de 6 quadros. A inclinação de cabeça do repouso é por código. Sem um ativo do kit, o app usa o antigo (a piscada antiga com o recorte dos quadros 1–14). Com Reduzir Movimento, cada reação mostra a pose do meio da ação.
- Quando cada pose aparece (o humor decide, em `HumorDaRaposinha`):
  - **Fica enquanto durar** (a de cima vence): cara brava na birra · lembrete aberto · segurando a ampulheta (pedido esperando no app do Claude) · ouvindo (aviso pendente) · digitando (algum Claude trabalhando) · triste (cota perto do fim) · dormindo (10 min sem nada; boceja antes e acorda com "cochilando e acordando" no próximo evento) · repouso.
  - **Uma vez:** aviso de permissão ou pergunta → fala ~2 s · Claude respondeu → fala ~3 s · sessão parada → tamborila impaciente · turno falhou → assustada · sessão sugerida → surpresa · sessão começou/terminou → acena oi/tchau · 3º Claude trabalhando ao mesmo tempo → cansada, suando · aprovar → comemora · negar → resmunga falando · dispensar → se esconde · troca de conta → troca de chapéu · abrir a ilha com avisos → lê a notinha.
  - **Em standby** ela faz as coisas dela, sorteadas a cada 6–18 s: piscar, inclinar a cabeça, olhar de lado ou para cima, bocejar, coçar a orelha, farejar, espiar, pensar, ler a notinha, digitar (~8 s) e ouvir música (~20 s, com a pose de fones do ouvindo).
- Arte nova do kit: `scripts/importar-sequencias-do-kit.sh <pasta inari do kit> <sequência>...` reduz os PNGs a 320 px e atualiza `kit/sequencias.json` (quadros, durações, laço, a transição de entrada e o trecho `acao`, convertido para começar em 0); não precisa mexer no código.
- Três abas: **Precisa de você** (lembretes e avisos), **Contas** e **Ajustes** (as mais usadas).
- Modos **Compacto** e **Normal**; tela: a com notch, uma tela pelo nome, a do mouse ou a principal. A tela escolhida desligada leva a ilha para a principal, e ela volta sozinha quando a tela religa.
- Fechada, a pílula mostra o título do cartão do topo (o mesmo em que o Enter age, ex.: "Permitir Bash · inari"), o número de avisos e a maior cota da conta em uso, de 5 h ou da semana (anel laranja; vermelho a partir de 90 %; cinza com a leitura parada há mais de 10 min; a dica diz qual janela). Com notch, o título fica à direita dele; a pílula alarga até 640 pt e corta o resto com "…". O ponto laranja pulsa quando chega aviso novo. "Mostrar cota na barra" desliga a cota.
- Pedido de permissão ou pergunta sem resposta não some: passados 115 s, o Inari solta o hook (o aviso do app do Claude assume) e o cartão fica como "Esperando você no app do Claude", com Abrir sessão e Dispensar, até o pedido ser decidido no app.
- Lembretes de **beber água** e de **levantar e alongar**: intervalo, horário e dias em **Todas as configurações** → **Lembretes**. "Bebi"/"Alonguei" zera; "Adiar 10 min" empurra.
- Para testar os lembretes sem esperar: `INARI_LEMBRETE_SEGUNDOS=20 build/Inari.app/Contents/MacOS/Inari` faz os dois vencerem a cada 20 s, a qualquer hora (ferramenta de teste; não use no dia a dia).

## Configurações

Janela própria (engrenagem da ilha → **Todas as configurações**), com barra lateral: **Geral** (abrir ao ligar o Mac, som, hooks, sair), **Ilha**, **Lembretes** e **Contas**.

Para acrescentar uma seção: crie `Sources/Inari/Configuracoes/Secao<Nome>.swift` com uma `extension SecaoDeConfiguracao { static let … }` e acrescente uma linha em `Configuracoes/Catalogo.swift`. A `ordem` decide a posição (Geral 10, Ilha 20, Lembretes 30, Contas 40).

## Limites conhecidos

- Se o Inari estiver fechado, travado ou o hook desistir (300 ms sem confirmação, 120 s de espera), o Claude Code mostra o aviso nativo dele. Nada fica preso.
- Os cartões ficam só na memória: ao reiniciar o app, somem.
- O app desktop do Claude encerra processos ociosos; por isso `SessionEnd` com `reason: "other"` não limpa a sessão parada.
- O link "Abrir no Claude" só leva à sessão certa no app desktop (`local_...`); fora dele, só abre o app.
- A identidade local não é da Apple: em outro Mac o Gatekeeper pede confirmação, como no ad hoc.
- Backups no mesmo segundo falham; a gravação do `settings.json` pelo Claude Code ao mesmo tempo que o Inari pode perder uma das duas.

## Apoie o Inari

Se este projeto te ajuda, você pode apoiar o trabalho:

- **GitHub Sponsors:** [github.com/sponsors/ichikawacraice](https://github.com/sponsors/ichikawacraice) (cartão, de qualquer país; avulso ou mensal).
- **Pix:** chave aleatória `958e7deb-7a3b-4ebe-a67d-814492f398b7`.

Qualquer valor ajuda. Obrigado! 🧡

## Desenvolver

- Ícone: `scripts/icone/AppIcon.icns`, gerado de `scripts/icone/raposinha-1024.png` por `swift scripts/icone/gerar-icone.swift scripts/icone/raposinha-1024.png scripts/icone/AppIcon.icns`. Trocou a arte, gere de novo e faça commit do `.icns`.

- `swift build`, `swift test` (suíte inteira).
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
