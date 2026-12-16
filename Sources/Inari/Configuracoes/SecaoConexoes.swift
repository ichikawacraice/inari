import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let conexoes = SecaoDeConfiguracao(
        id: "conexoes", titulo: tr("Conexões", "Connections"), icone: "link", ordem: 15
    ) { modelo in AnyView(SecaoConexoesView(modelo: modelo)) }
}

/// Tudo o que o Inari lê: se existe no Mac, se está ligado e o que instala. Só Claude Code e Codex instalam (hooks).
private struct SecaoConexoesView: View {
    @Bindable var modelo: ModeloDoApp

    @State private var detectadas = ConexoesDetectadas(orca: false, claudeCode: false, codex: false, kit: false)
    @State private var hooksDoClaude = false
    @State private var hooksDoCodex = false

    private var sugestoes: [FonteDoInari] {
        conexoesASugerir(detectadas, orcaLigado: modelo.ajustes.orca, hooksDoClaude: hooksDoClaude, hooksDoCodex: hooksDoCodex)
    }

    var body: some View {
        Form {
            if !sugestoes.isEmpty {
                Section {
                    Label(
                        tr("Encontrei no Mac e ainda está desligado: \(sugestoes.map(nome).formatted(.list(type: .and))).",
                           "Found on this Mac and still off: \(sugestoes.map(nome).formatted(.list(type: .and)))."),
                        systemImage: "sparkles")
                }
            }
            Section {
                Toggle(isOn: $modelo.ajustes.orca) {
                    Cabecalho(nome: nome(.orca), detectada: detectadas.orca, instala: tr("nada", "nothing"))
                }
            } footer: {
                Text(tr(
                    "Perguntas e esperas das sessões do Orca viram cartões, sem hook. Com o Orca ligado, os hooks disparados dentro dele são ignorados para não repetir o cartão.",
                    "Questions and waits from Orca sessions become cards, with no hooks. With Orca on, hooks fired inside it are ignored so cards are not repeated."))
            }
            Section {
                Cabecalho(nome: nome(.claudeCode), detectada: detectadas.claudeCode, instala: tr("hooks em \(curto(Caminhos.ajustesDoClaude))", "hooks in \(curto(Caminhos.ajustesDoClaude))"))
                Toggle(
                    tr("Sessões do app do Claude e itens do kit na aba Sessões", "Claude app sessions and kit items in the Sessions tab"),
                    isOn: $modelo.ajustes.sessoesDoAppClaude)
            }
            HooksView(produto: .claude)
            Section {
                Cabecalho(nome: nome(.codex), detectada: detectadas.codex, instala: tr("hooks em \(curto(PastaDoCodex.hooks))", "hooks in \(curto(PastaDoCodex.hooks))"))
            }
            HooksView(produto: .codex)
            Section {
                Cabecalho(nome: nome(.kit), detectada: detectadas.kit, instala: tr("nada; só lê os arquivos do kit", "nothing; it only reads the kit's files"))
                Text(detectadas.kit
                    ? tr("Perguntas e itens do kit aparecem nas abas Perguntas e Sessões. Pasta: \(raizDoKit().path)",
                         "Kit questions and items show up in the Questions and Sessions tabs. Folder: \(raizDoKit().path)")
                    : tr("Sem o kit, a aba Perguntas não aparece e a aba Sessões mostra só as sessões. Nada a ligar.",
                         "Without the kit, the Questions tab is hidden and the Sessions tab shows only sessions. Nothing to turn on."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle(isOn: $modelo.ajustes.github) {
                    Cabecalho(nome: nome(.github), detectada: nil, instala: tr("nada; usa o gh do Mac", "nothing; it uses the Mac's gh"))
                }
                Text(.init(estadoDoGitHub)).font(.callout).foregroundStyle(.secondary)
                Button(tr("Ler agora", "Read now")) { modelo.github.lerAgora() }
                    .disabled(!modelo.ajustes.github)
            } footer: {
                Text(tr("Menções, pedidos de revisão e atualizações nos itens que você abriu. Dispensar só esconde no Inari.", "Mentions, review requests, and updates on items you opened. Dismissing only hides it in Inari."))
            }
            Section {
                Toggle(isOn: $modelo.ajustes.musica) {
                    Cabecalho(nome: nome(.musica), detectada: nil, instala: tr("nada", "nothing"))
                }
            } footer: {
                Text(tr("A música tocando aparece na ilha e a raposinha dança.", "Now playing shows in the island and the little fox dances."))
            }
            Section {
                // Ligar pede o acesso ao Calendário (`ModeloDasReunioes.ligar`).
                Toggle(isOn: $modelo.ajustes.reunioes) {
                    Cabecalho(nome: nome(.calendario), detectada: nil, instala: tr("nada", "nothing"))
                }
                if modelo.ajustes.reunioes && modelo.reunioes.acesso == .negado {
                    CalendarioNegadoView()
                } else {
                    Text(estadoDoCalendario).font(.callout).foregroundStyle(.secondary)
                }
                Button(tr("Adicionar conta Google", "Add Google account")) { abrirContasDeInternet() }
            } footer: {
                Text(tr("Um cartão 10 e 1 min antes de cada reunião. A conta Google entra em Ajustes do Sistema › Contas de Internet, com Calendários ligado. Os calendários que avisam se escolhem na seção Reuniões.", "A card 10 and 1 min before each meeting. Google accounts are added in System Settings › Internet Accounts, with Calendars on. Choose which calendars alert you in the Meetings section."))
            }
        }
        .formStyle(.grouped)
        .task {
            // Relê enquanto a seção está aberta: instalar hooks ou o Orca muda a sugestão.
            while !Task.isCancelled {
                reler()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func reler() {
        modelo.reunioes.relerAcesso()
        detectadas = .lerDoMac()
        hooksDoClaude = InstaladorDeHooks.temHooksDoInari(try? Data(contentsOf: Caminhos.ajustesDoClaude))
        hooksDoCodex = InstaladorDeHooks.temHooksDoInari(try? Data(contentsOf: PastaDoCodex.hooks))
    }

    private func curto(_ url: URL) -> String { (url.path as NSString).abbreviatingWithTildeInPath }

    private func nome(_ c: FonteDoInari) -> String {
        switch c {
        case .orca: "Orca"
        case .claudeCode: "Claude Code"
        case .codex: "Codex"
        case .kit: "ichikawa-plugins"
        case .github: "GitHub"
        case .musica: tr("Música", "Music")
        case .calendario: tr("Calendário", "Calendar")
        }
    }

    private var estadoDoGitHub: String {
        switch modelo.github.estado {
        case .ok: tr("Verificando as notificações do GitHub com pelo menos 1 minuto entre verificações.", "Checking GitHub notifications at least 1 minute apart.")
        case .lendo: tr("Lendo…", "Reading…")
        case .desligado: tr("Desligado.", "Off.")
        case .semGh: tr("GitHub CLI não encontrado. Instale com `brew install gh` e entre com `gh auth login`.", "GitHub CLI not found. Install it with `brew install gh` and sign in with `gh auth login`.")
        case .deslogado: tr("Entre no GitHub pelo Terminal com `gh auth login`.", "Sign in to GitHub in Terminal with `gh auth login`.")
        case .falhou: tr("Não consegui ler as notificações agora; tento de novo no próximo minuto.", "Could not read notifications now; trying again in the next minute.")
        }
    }

    private var estadoDoCalendario: String {
        guard modelo.ajustes.reunioes else { return tr("Desligado.", "Off.") }
        return modelo.reunioes.acesso == .permitido
            ? tr("Acesso ao Calendário permitido.", "Calendar access allowed.")
            : tr("Esperando você permitir o acesso ao Calendário.", "Waiting for you to allow Calendar access.")
    }
}

/// Nome, se foi achado no Mac (`nil` = não se detecta) e o que instala.
private struct Cabecalho: View {
    let nome: String
    let detectada: Bool?
    let instala: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(nome).fontWeight(.semibold)
                if let detectada {
                    Text(detectada ? tr("encontrado neste Mac", "found on this Mac") : tr("não encontrado neste Mac", "not found on this Mac"))
                        .font(.caption).foregroundStyle(detectada ? .green : .secondary)
                }
            }
            Text(tr("Instala: \(instala)", "Installs: \(instala)")).font(.caption).foregroundStyle(.secondary)
        }
    }
}
