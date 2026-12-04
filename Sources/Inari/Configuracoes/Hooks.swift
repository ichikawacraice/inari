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

    init(produto: Produto) {
        self.produto = produto
        origem = InstaladorDeHooks.caminhoDoHook(noApp: Bundle.main.bundleURL)
        // Codex: a cópia fixa, para a confiança do `/hooks` valer entre builds (INA-F41).
        let caminho = produto == .codex ? origem.map { _ in HookFixo.caminho().path } : origem
        instalador = caminho.map { InstaladorDeHooks(caminhoDoHook: $0, produto: produto) }
    }

    private var arquivo: URL {
        switch produto {
        case .claude: Caminhos.ajustesDoClaude
        case .codex: PastaDoCodex.hooks
        }
    }

    /// Caminho como o operador o reconhece (`~/…`).
    private var nomeDoArquivo: String {
        let casa = FileManager.default.homeDirectoryForCurrentUser.path
        let caminho = arquivo.path
        return caminho.hasPrefix(casa) ? "~" + caminho.dropFirst(casa.count) : caminho
    }

    private var titulo: String {
        switch produto {
        case .claude: "Hooks do Claude Code"
        case .codex: "Hooks do Codex"
        }
    }

    var body: some View {
        Section {
            Text(titulo).fontWeight(.semibold)
            Text(instalado ? "Instalados em \(nomeDoArquivo)." : "Não instalados.")
                .foregroundStyle(.secondary)
            if instalador == nil {
                Text("Só dá para instalar a partir do Inari.app (scripts/montar-app.sh). Este processo não está dentro de um .app.")
                    .font(.callout).foregroundStyle(.orange)
            }
            if instalado && produto == .codex {
                Text("Lembrete: o Codex só roda hook em que você confiou. Se ainda não fez, abra o Codex, digite /hooks e confie nos hooks do Inari (no app: Ajustes > Hooks). Basta uma vez.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !instalado {
                Text("Serão gravados em \(nomeDoArquivo) (com backup antes):")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(InstaladorDeHooks.eventosGravados(para: produto), id: \.self) { evento in
                    Text("• \(descricao(evento))").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Instalar hooks") {
                    executar { [arquivo, produto, origem] instalador in
                        if produto == .codex, let origem,
                           HookFixo.atualizar(origem: URL(fileURLWithPath: origem)) == nil {
                            throw CocoaError(.fileWriteUnknown, userInfo: [
                                NSLocalizedDescriptionKey: "não consegui copiar o inari-hook para \(HookFixo.caminho().path)",
                            ])
                        }
                        return try instalador.instalar(em: arquivo)
                    }
                }
                    .disabled(instalador == nil || instalado)
                Button("Remover hooks") { executar { [arquivo] in try $0.desinstalar(de: arquivo) } }
                    .disabled(instalador == nil || !instalado)
            }
            if let aviso { Text(aviso).font(.callout).foregroundStyle(.green) }
            if let erro { Text(erro).font(.callout).foregroundStyle(.orange) }
        }
        .onAppear(perform: atualizar)
    }

    private func descricao(_ evento: InstaladorDeHooks.Evento) -> String {
        var texto = evento.nome
        if let matcher = evento.matcher { texto += " (\(matcher))" }
        return texto + ", limite de \(evento.timeout) s"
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
                aviso = "Feito. Backup do arquivo anterior: \(backup.path)"
            } else {
                aviso = "Feito. Não havia arquivo anterior para copiar (ou nada mudou), então não há backup."
            }
        } catch ErroDoInstalador.jsonInvalido {
            erro = "O \(nomeDoArquivo) não é um JSON válido (ou a chave hooks tem formato inesperado). Nada foi alterado."
        } catch {
            erro = "Não consegui mudar o \(nomeDoArquivo): \(error.localizedDescription)"
        }
        atualizar()
    }
}

/// "Abrir no login" (`SMAppService`).
struct AbrirNoLoginToggle: View {
    @State private var abreNoLogin = false
    @State private var erro: String?

    var body: some View {
        Toggle("Abrir ao ligar o Mac", isOn: Binding(get: { abreNoLogin }, set: { mudarLogin($0) }))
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
            erro = "Não consegui mudar \"Abrir no login\": \(error.localizedDescription)"
        }
        atualizar()
    }
}
