import InariNucleo
import SwiftUI

/// Guia de primeira abertura (INA-F95): boas-vindas, hooks, permissões, o básico e pronto.
/// Os hooks são a mesma `HooksView` dos Ajustes; as permissões são relidas a cada segundo com o guia aberto.
struct GuiaView: View {
    let atalho: AtalhoDaIlha
    let permissoes: PermissoesDoSistema
    /// Arquivo dos hooks no lugar do de verdade (capturas); `nil` usa `~/.claude/settings.json`.
    var arquivoDosHooks: URL?
    /// Releitura ao vivo de hooks e permissões; desligada nas capturas.
    var aoVivo = true
    let aoFechar: () -> Void

    @State var passo: PassoDoGuia = .boasVindas
    @State private var temHooks = false
    @State private var mostrarCodex = false
    @State private var visitados: Set<PassoDoGuia> = []

    private static let intervaloDeReleitura: Duration = .seconds(1)

    var body: some View {
        VStack(spacing: 0) {
            IndicadorDePassos(atual: passo, feito: feito)
                .padding(.horizontal, 24).padding(.vertical, 16)
            Divider()
            conteudo
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            Divider()
            rodape.padding(16)
        }
        .frame(width: JanelaDoGuia.tamanho.width, height: JanelaDoGuia.tamanho.height)
        .tint(Paleta.laranja)
        .task(id: aoVivo) {
            guard aoVivo else { return }
            while !Task.isCancelled {
                reler()
                await permissoes.reler()
                try? await Task.sleep(for: Self.intervaloDeReleitura)
            }
        }
        .onChange(of: passo) { anterior, _ in visitados.insert(anterior) }
    }

    private func reler() {
        let dados = try? Data(contentsOf: arquivoDosHooks ?? Caminhos.ajustesDoClaude)
        temHooks = InstaladorDeHooks.temHooksDoInari(dados)
    }

    private func feito(_ p: PassoDoGuia) -> Bool {
        switch p {
        case .hooks: temHooks
        case .permissoes: permissoes.todasPermitidas
        case .boasVindas, .basico: visitados.contains(p)
        case .pronto: false
        }
    }

    // MARK: Conteúdo

    @ViewBuilder private var conteudo: some View {
        switch passo {
        case .boasVindas: boasVindas
        case .hooks: hooks
        case .permissoes: PassoDePermissoes(permissoes: permissoes)
        case .basico: basico
        case .pronto: pronto
        }
    }

    private var boasVindas: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            if let imagem = IconeDaRaposinha.imagem {
                Image(decorative: imagem, scale: 1).resizable().interpolation(.high).scaledToFit()
                    .frame(height: 120)
            }
            Text(tr("Bem-vindo ao Inari", "Welcome to Inari")).font(.largeTitle.bold())
            Text(tr(
                "O Inari mora no notch e mostra o que o Claude Code precisa de você: permissões, perguntas, sessões que terminaram e a sua cota.",
                "Inari lives in the notch and shows what Claude Code needs from you: permissions, questions, finished sessions and your quota."))
                .multilineTextAlignment(.center).foregroundStyle(.secondary).frame(maxWidth: 440)
            VStack(alignment: .leading, spacing: 8) {
                Label(tr("Ligar o Inari ao Claude Code (hooks)", "Connect Inari to Claude Code (hooks)"), systemImage: "link")
                Label(tr("Liberar duas permissões do macOS", "Allow two macOS permissions"), systemImage: "lock.open")
                Label(tr("Conhecer o básico da ilha", "Learn the island basics"), systemImage: "sparkles")
            }
            .padding(.top, 8)
            Spacer(minLength: 0)
        }
        .padding(24)
    }

    private var hooks: some View {
        Form {
            Section {
                Text(tr(
                    "O Claude Code avisa o Inari por hooks: pequenos comandos que ele roda a cada pedido de permissão, pergunta ou fim de turno. Sem eles, a ilha fica vazia.",
                    "Claude Code tells Inari through hooks: small commands it runs on every permission request, question or end of turn. Without them, the island stays empty."))
                    .foregroundStyle(.secondary)
            } header: {
                Text(tr("Ligar ao Claude Code", "Connect to Claude Code")).font(.title2.bold())
            }
            HooksView(produto: .claude, arquivo: arquivoDosHooks, eventosRecolhidos: true)
            Section {
                Toggle(tr("Também uso o Codex", "I also use Codex"), isOn: $mostrarCodex)
            }
            if mostrarCodex {
                HooksView(produto: .codex, eventosRecolhidos: true)
            }
        }
        .formStyle(.grouped)
    }

    private var basico: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("O básico", "The basics")).font(.title2.bold())
            Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                GridRow {
                    Bloco(
                        icone: "capsule",
                        titulo: tr("A pílula e a ilha", "The pill and the island"),
                        texto: atalho == .desligado
                            ? tr("A pílula no notch conta os avisos. Clique nela para abrir a ilha.", "The pill in the notch counts alerts. Click it to open the island.")
                            : tr("A pílula no notch conta os avisos. Clique nela, ou use \(atalho.rotulo), para abrir a ilha.", "The pill in the notch counts alerts. Click it, or press \(atalho.rotulo), to open the island."))
                    Bloco(
                        icone: "hand.raised",
                        titulo: tr("Cartões de permissão", "Permission cards"),
                        texto: tr("Quando o Claude pede para rodar algo, o cartão aparece: Enter permite, Esc nega.", "When Claude asks to run something, a card appears: Enter allows, Esc denies."))
                }
                GridRow {
                    Bloco(
                        icone: "rectangle.stack",
                        titulo: tr("Abas", "Tabs"),
                        texto: tr("Perguntas, Sessões, Uso, Contas e Agenda ficam nas abas do topo da ilha.", "Questions, Sessions, Usage, Accounts and Schedule live in the tabs at the top of the island."))
                    Bloco(
                        icone: "pawprint",
                        titulo: tr("A raposinha", "The little fox"),
                        texto: tr("Ela reage ao que acontece: comemora entregas e fica brava com o CI quebrado. Dá para soltá-la nos Ajustes.", "She reacts to what happens: celebrates deliveries and gets cross at a broken CI. You can let her loose in Settings."))
                }
            }
        }
        .padding(24)
    }

    private var pronto: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Pronto", "All set")).font(.title2.bold())
            Text(tr("O que ficou configurado:", "What is set up:")).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 10) {
                LinhaDeEstado(ok: temHooks, texto: tr("Hooks do Claude Code", "Claude Code hooks"))
                LinhaDeEstado(ok: permissoes.notificacoes == .permitida, texto: tr("Notificações", "Notifications"))
                LinhaDeEstado(ok: permissoes.acessibilidade, texto: tr("Acessibilidade", "Accessibility"))
            }
            if !temHooks {
                Text(tr("Sem os hooks, o Inari não recebe nada do Claude Code. Volte ao passo 2 quando quiser.", "Without hooks, Inari receives nothing from Claude Code. Go back to step 2 whenever you like."))
                    .font(.callout).foregroundStyle(.orange)
            }
            Spacer(minLength: 0)
            Text(tr("Para rever este guia: Configurações › Geral › Abrir o guia.", "To see this guide again: Settings › General › Open the guide."))
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(24)
    }

    // MARK: Rodapé

    private var rodape: some View {
        HStack {
            if passo != .pronto {
                Button(tr("Pular guia", "Skip guide"), action: aoFechar)
                    .keyboardShortcut(.cancelAction)
            }
            Spacer()
            if let anterior = passo.anterior {
                Button(tr("Voltar", "Back")) { passo = anterior }
            }
            if let proximo = passo.proximo {
                Button(tr("Continuar", "Continue")) { passo = proximo }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            } else {
                Button(tr("Começar a usar", "Start using Inari"), action: aoFechar)
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

// MARK: - Peças

private extension PassoDoGuia {
    var titulo: String {
        switch self {
        case .boasVindas: tr("Início", "Welcome")
        case .hooks: tr("Hooks", "Hooks")
        case .permissoes: tr("Permissões", "Permissions")
        case .basico: tr("Básico", "Basics")
        case .pronto: tr("Pronto", "Done")
        }
    }
}

private struct IndicadorDePassos: View {
    let atual: PassoDoGuia
    let feito: (PassoDoGuia) -> Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(PassoDoGuia.allCases, id: \.self) { p in
                HStack(spacing: 6) {
                    ZStack {
                        Circle().fill(p == atual ? Paleta.laranja : Color.secondary.opacity(0.2))
                        if feito(p) && p != atual {
                            Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.green)
                        } else {
                            Text("\(p.numero)").font(.caption.bold())
                                .foregroundStyle(p == atual ? Paleta.sobreLaranja : .secondary)
                        }
                    }
                    .frame(width: 22, height: 22)
                    Text(p.titulo).font(.callout)
                        .foregroundStyle(p == atual ? .primary : .secondary)
                        .fontWeight(p == atual ? .semibold : .regular)
                        .lineLimit(1).fixedSize()
                }
                if p.proximo != nil {
                    Rectangle().fill(Color.secondary.opacity(0.3)).frame(height: 1).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr(
            "Passo \(atual.numero) de \(PassoDoGuia.allCases.count): \(atual.titulo)",
            "Step \(atual.numero) of \(PassoDoGuia.allCases.count): \(atual.titulo)"))
    }
}

private struct PassoDePermissoes: View {
    let permissoes: PermissoesDoSistema

    var body: some View {
        Form {
            Section {
                Text(tr(
                    "As duas são opcionais: o Inari funciona sem elas, só com menos coisas.",
                    "Both are optional: Inari works without them, just with fewer features."))
                    .foregroundStyle(.secondary)
            } header: {
                Text(tr("Permissões do macOS", "macOS permissions")).font(.title2.bold())
            }
            Section {
                LinhaDeEstado(ok: permissoes.notificacoes == .permitida, texto: tr("Notificações", "Notifications"))
                Text(tr(
                    "Avisa quando uma sessão entrega, para ou faz uma pergunta, mesmo com a ilha fechada.",
                    "Tells you when a session delivers, stops or asks a question, even with the island closed."))
                    .font(.callout).foregroundStyle(.secondary)
                switch permissoes.notificacoes {
                case .permitida: EmptyView()
                case .naoPedida:
                    Button(tr("Permitir notificações", "Allow notifications")) {
                        Task { await permissoes.pedirNotificacoes() }
                    }
                    .disabled(!permissoes.notificacoesDisponiveis)
                case .negada:
                    Text(tr("Recusadas antes. Só dá para mudar nos Ajustes do Sistema.", "Declined before. It can only be changed in System Settings."))
                        .font(.callout).foregroundStyle(.orange)
                    Button(tr("Abrir Ajustes do Sistema", "Open System Settings")) { permissoes.abrirAjustesDeNotificacoes() }
                }
            }
            Section {
                LinhaDeEstado(ok: permissoes.acessibilidade, texto: tr("Acessibilidade", "Accessibility"))
                Text(tr(
                    "Deixa o cartão de sessão sugerida apertar Criar sessão, Fazer aqui ou Descartar no app do Claude, sem você abrir o app.",
                    "Lets the suggested-session card press Create session, Do it here or Dismiss in the Claude app, without you opening it."))
                    .font(.callout).foregroundStyle(.secondary)
                if !permissoes.acessibilidade {
                    Button(tr("Permitir na Acessibilidade", "Allow in Accessibility")) { permissoes.pedirAcessibilidade() }
                    Text(tr(
                        "O macOS abre Ajustes do Sistema › Privacidade e Segurança › Acessibilidade: ligue o Inari na lista.",
                        "macOS opens System Settings › Privacy & Security › Accessibility: turn Inari on in the list."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct LinhaDeEstado: View {
    let ok: Bool
    let texto: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(ok ? .green : .secondary)
            Text(texto).fontWeight(.semibold)
            Spacer()
            Text(ok ? tr("Feito", "Done") : tr("Pendente", "Pending"))
                .foregroundStyle(ok ? .green : .secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Bloco: View {
    let icone: String
    let titulo: String
    let texto: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icone).font(.title2).foregroundStyle(Paleta.laranja)
            Text(titulo).font(.headline)
            Text(texto).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
        .accessibilityElement(children: .combine)
    }
}
