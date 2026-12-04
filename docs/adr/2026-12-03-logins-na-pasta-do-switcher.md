# O Inari guarda os logins na mesma pasta da página de contas

**Data:** 2026-12-03
**Status:** proposed

Decisão assumida no plano 2, a confirmar pelo operador. Detalhes em [`docs/planos/2026-12-03-inari-contas.md`](../planos/2026-12-03-inari-contas.md), Decisões assumidas, item 1.

## Contexto

A aba Contas do Inari troca a conta do app desktop do Claude. A página de contas do plugin `contas` já faz isso e guarda o login de cada conta em `~/.claude-account-switcher/`. Hoje lá estão 7 contas, com `estado.json`, `contas/<uuid>/` e `backups/`.

O plano é aposentar a página só depois de medir que o Inari faz o mesmo. Até lá ela continua sendo a reserva: se o Inari falhar, a pessoa volta a conta pela página.

As duas ferramentas vão conviver, e as duas gravam o login do app. O Inari não depende do ichikawa-plugins e não lê `~/.claude/ichikawa`.

## Decisão

Durante o período em paralelo, o Inari lê e grava na própria `~/.claude-account-switcher/`, no formato que a página usa:
- `estado.json` com recuo de 2 espaços, mantendo os campos que o Inari não conhece;
- `contas/<uuid>/` com o login de cada conta;
- `backups/` com os 10 mais novos;
- a trava `troca.lock` com o pid de quem está trocando, que vale para as duas ferramentas.

## Alternativas consideradas

### Pasta própria do Inari, com importação dos logins da página
- **Prós:** o Inari tem dono único da pasta e pode mudar o formato à vontade. Um defeito do Inari não estraga os dados da página.
- **Contras:**
  - Depois da primeira troca pelo Inari, o login da conta que saiu fica só na cópia do Inari. A página continua com o login antigo, que logo vence.
  - Voltar pela página restauraria esse login velho. A reserva deixa de valer justo quando é preciso.
  - Duas travas separadas deixam as duas ferramentas trocarem ao mesmo tempo.
- **Por que não:** quebra a página como reserva, e manter a reserva é a condição do período em paralelo.

### Espelhar nas duas pastas
- **Prós:** cada ferramenta tem a sua pasta, e as duas ficam atualizadas.
- **Contras:**
  - Cada troca grava duas vezes. Uma falha entre as duas gravações deixa as pastas divergentes, sem dizer qual é a certa.
  - A página não espelha de volta, então uma troca feita por ela deixa o Inari desatualizado.
  - Continua havendo duas travas.
- **Por que não:** junta o custo das duas outras opções sem resolver a troca feita pela página.

## Consequências

- **Melhora:**
  - A página continua sendo reserva válida: volta qualquer troca feita pelo Inari, e o contrário também vale.
  - Uma trava só para as duas ferramentas.
  - Os backups ficam num lugar só.
- **Piora:**
  - O formato da pasta fica preso ao da página: o JSON com 2 espaços e os nomes de arquivo dela.
  - O Inari tem de preservar os campos que não conhece.
  - Um defeito do Inari pode estragar dados que a página também usa.
- **Riscos:**
  - **Formatos que divergem.** Mitigação: o Inari confere o `config.json` byte a byte na ida e na volta, e recusa sem gravar quando não bate.
  - **`estado.json` ilegível.** O Inari recusa em vez de sobrescrever.
  - **Login perdido numa troca que falha.** Mitigação: há um backup antes de cada troca, e a volta recusa se o backup não existe.
- **Para o plano 4:**
  - Quando a paridade estiver medida e a página for aposentada, o Inari passa a ser o único dono da pasta.
  - Então pode mudar de lugar (por exemplo, para a pasta de dados do Inari) ou de formato.
  - Essa mudança será um ADR novo, que diz que substitui este.
