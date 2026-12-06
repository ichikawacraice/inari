import AppKit
import InariNucleo
import ServiceManagement
import SwiftUI

/// Hooks do Claude Code ou do Codex (INA-F41): estado, eventos, Instalar/Remover, backup e erro.
struct HooksView: View {
    let produto: Produto

    @State private var instalado = false
    @State private var aviso: String?
    @State private var erro: String?

    private let instalador: InstaladorDeHooks?
    /// O `inari-hook` dentro deste `.app`.
    private let origem: String?
    /// Outro arquivo no lugar do de verdade (capturas do guia, INA-F95).
    private let arquivoFixo: URL?
    /// No guia, a lista de eventos fica recolhida para o botão Instalar caber na tela.
    private let eventosRecolhidos: Bool

    init(produto: Produto, arquivo: URL? = nil, eventosRecolhidos: Bool = false) {
        self.produto = produto
        arquivoFixo = arquivo
        self.eventosRecolhidos = eventosRecolhidos
        origem = InstaladorDeHooks.caminhoDoHook(noApp: Bundle.main.bundleURL)
        // Codex: a cópia fixa, para a confiança do `/hooks` valer entre builds (INA-F41).
        let caminho = produto == .codex ? origem.map { _ in HookFixo.caminho().path } : origem
        instalador = caminho.map { InstaladorDeHooks(caminhoDoHook: $0, produto: produto) }
    }

    private var arquivo: URL { arquivoFixo ?? arquivoReal }

    private var arquivoReal: URL {
        switch produto {
        case .claude: Caminhos.ajustesDoClaude
        case .codex: PastaDoCodex.hooks
        }
    }

    /// Caminho como o operador o reconhece (`~/…`).
    private var nomeDoArquivo: String {
        let casa = FileManager.default.homeDirectoryForCurrentUser.path
        let caminho = arquivoReal.path
        return caminho.hasPrefix(casa) ? "~" + caminho.dropFirst(casa.count) : caminho
    }

    private var titulo: String {
        switch produto {
        case .claude: tr("Hooks do Claude Code", "Claude Code hooks")
        case .codex: tr("Hooks do Codex", "Codex hooks")
        }
    }

    var body: some View {
        Section {
            Text(titulo).fontWeight(.semibold)
            Text(instalado ? tr("Instalados em \(nomeDoArquivo).", "Installed in \(nomeDoArquivo).") : tr("Não instalados.", "Not installed."))
                .foregroundStyle(.secondary)
            if instalador == nil {
                Text(tr("Só dá para instalar a partir do Inari.app (scripts/montar-app.sh). Este processo não está dentro de um .app.", "Can only be installed from Inari.app (scripts/montar-app.sh). This process is not inside an .app."))
                    .font(.callout).foregroundStyle(.orange)
            }
            if instalado && produto == .codex {
                Text(tr("Lembrete: o Codex só roda hook em que você confiou. Se ainda não fez, abra o Codex, digite /hooks e confie nos hooks do Inari (no app: Ajustes > Hooks). Basta uma vez.", "Reminder: Codex only runs hooks you have trusted. If you have not yet, open Codex, type /hooks and trust the Inari hooks (in the app: Settings > Hooks). Once is enough."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !instalado {
                Text(tr("Serão gravados em \(nomeDoArquivo) (com backup antes):", "Will be written to \(nomeDoArquivo) (backed up first):"))
                    .font(.callout).foregroundStyle(.secondary)
                if eventosRecolhidos {
                    DisclosureGroup(tr("Ver os \(eventos.count) eventos", "See the \(eventos.count) events")) { listaDeEventos }
                        .font(.callout)
                } else {
                    listaDeEventos
                }
            }
            HStack {
                Button(tr("Instalar hooks", "Install hooks")) {
                    executar { [arquivo, produto, origem] instalador in
                        if produto == .codex, let origem,
                           HookFixo.atualizar(origem: URL(fileURLWithPath: origem)) == nil {
                            throw CocoaError(.fileWriteUnknown, userInfo: [
                                NSLocalizedDescriptionKey: tr("não consegui copiar o inari-hook para \(HookFixo.caminho().path)", "could not copy inari-hook to \(HookFixo.caminho().path)"),
                            ])
                        }
                        return try instalador.instalar(em: arquivo)
                    }
                }
                    .disabled(instalador == nil || instalado)
                Button(tr("Remover hooks", "Remove hooks")) { executar { [arquivo] in try $0.desinstalar(de: arquivo) } }
                    .disabled(instalador == nil || !instalado)
            }
            if let aviso { Text(aviso).font(.callout).foregroundStyle(.green) }
            if let erro { Text(erro).font(.callout).foregroundStyle(.orange) }
        }
        .onAppear(perform: atualizar)
    }

    private var eventos: [InstaladorDeHooks.Evento] { InstaladorDeHooks.eventosGravados(para: produto) }

    private var listaDeEventos: some View {
        ForEach(eventos, id: \.self) { evento in
            Text("• \(descricao(evento))").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func descricao(_ evento: InstaladorDeHooks.Evento) -> String {
        var texto = evento.nome
        if let matcher = evento.matcher { texto += " (\(matcher))" }
        return texto + tr(", limite de \(evento.timeout) s", ", limit of \(evento.timeout) s")
    }

    private func atualizar() {
        let dados = try? Data(contentsOf: arquivo)
        instalado = instalador?.estaInstalado(dados) ?? false
    }

    private func executar(_ acao: (InstaladorDeHooks) throws -> URL?) {
        guard let instalador else { return }
        aviso = nil
        erro = nil
        do {
            if let backup = try acao(instalador) {
                aviso = tr("Feito. Backup do arquivo anterior: \(backup.path)", "Done. Backup of the previous file: \(backup.path)")
            } else {
                aviso = tr("Feito. Não havia arquivo anterior para copiar (ou nada mudou), então não há backup.", "Done. There was no previous file to copy (or nothing changed), so there is no backup.")
            }
        } catch ErroDoInstalador.jsonInvalido {
            erro = tr("O \(nomeDoArquivo) não é um JSON válido (ou a chave hooks tem formato inesperado). Nada foi alterado.", "\(nomeDoArquivo) is not valid JSON (or the hooks key has an unexpected format). Nothing was changed.")
        } catch {
            erro = tr("Não consegui mudar o \(nomeDoArquivo): \(error.localizedDescription)", "Could not change \(nomeDoArquivo): \(error.localizedDescription)")
        }
        atualizar()
    }
}

/// "Abrir no login" (`SMAppService`).
struct AbrirNoLoginToggle: View {
    @State private var abreNoLogin = false
    @State private var erro: String?

    var body: some View {
        Toggle(tr("Abrir ao ligar o Mac", "Open at login"), isOn: Binding(get: { abreNoLogin }, set: { mudarLogin($0) }))
            .onAppear(perform: atualizar)
        if let erro { Text(erro).font(.callout).foregroundStyle(.orange) }
    }

    private func atualizar() {
        abreNoLogin = SMAppService.mainApp.status == .enabled
    }

    private func mudarLogin(_ ligar: Bool) {
        erro = nil
        do {
            if ligar { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            erro = tr("Não consegui mudar \"Abrir no login\": \(error.localizedDescription)", "Could not change \"Open at login\": \(error.localizedDescription)")
        }
        atualizar()
    }
}
