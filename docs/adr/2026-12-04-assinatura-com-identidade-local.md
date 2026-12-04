# O Inari é assinado com uma identidade local autoassinada

**Data:** 2026-12-04
**Status:** accepted

## Contexto

O cartão de sessão sugerida (INA-F19) aperta botões do app do Claude pela Acessibilidade. O macOS guarda essa permissão presa ao requisito de assinatura do app. Assinado ad hoc, o requisito é o próprio cdhash, que muda a cada `scripts/montar-app.sh`. A cada build a permissão some e o operador precisa religá-la.

Medido em 04/12: o `codesign` recusa um certificado autoassinado em que o usuário não confia ("no identity found"). Confiar no certificado é obrigatório e mexe nos ajustes de confiança do usuário.

## Decisão

- `scripts/criar-identidade.sh`, rodado pelo operador uma vez por Mac, cria o certificado "Inari Dev Local" (só para assinar código), põe no chaveiro de login e confia nele só para assinar código.
- `scripts/montar-app.sh` assina o helper e o app com essa identidade se ela for válida; senão, cai no ad hoc e avisa. Ele nunca cria nem confia em certificado.
- O requisito de assinatura esperado é `identifier "dev.ichikawa.inari" and certificate leaf = H"…"` (ou `certificate root`, igualmente estável num certificado autoassinado), o mesmo em todo build com a mesma identidade. A medição com dois builds seguidos vai no PR da INA-F21.

## Alternativas consideradas

### Certificado Apple Development / Developer ID
- **Prós:** nada de confiar em certificado à mão; o Gatekeeper aceita em outros Macs (Developer ID).
- **Contras:** o Developer ID exige conta paga. O Apple Development sai de um Apple ID gratuito, mas pelo Xcode (o projeto não usa Xcode) e vence a cada ano.

### Continuar ad hoc e religar a permissão a cada build
- **Prós:** nada a criar.
- **Contras:** o cartão da F19 cai no modo antigo a cada build até o operador religar a permissão.

### Criar a identidade dentro do `montar-app.sh`
- **Prós:** um passo a menos.
- **Contras:** esconderia uma mudança de confiança no chaveiro dentro do build, e o build pediria senha.

## Consequências

- Uma vez por Mac, o operador roda o script e religa a Acessibilidade uma última vez.
- Quem montar o app sem a identidade continua com o ad hoc e o aviso.
- A chave privada fica no chaveiro de login, não exportável (`-x`), liberada para o `codesign` (`-T`) para o build não pedir senha. A liberação vale para o programa `codesign`, não para quem o chama: qualquer programa rodando com o usuário consegue assinar código que o macOS trata como o Inari e que já tem a Acessibilidade. No ad hoc isso não acontecia (o requisito era o cdhash). Aceito por ser Mac pessoal; em máquina compartilhada, não crie a identidade.
- Todo build de qualquer worktree assinado com a identidade herda a Acessibilidade, inclusive código ainda não revisado.
- O certificado vale 10 anos; ao trocar, a permissão precisa ser religada uma vez.
