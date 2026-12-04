import AppKit
import InariNucleo
import ServiceManagement
import SwiftUI

/// Hooks do Claude Code: estado, eventos, Instalar/Remover, backup e erro.
struct HooksView: View {
    @State private var instalado = false
    @State private var aviso: String?
    @State private var erro: String?

    private let instalador: InstaladorDeHooks?

    init() {
        instalador = InstaladorDeHooks.caminhoDoHook(noApp: Bundle.main.bundleURL)
            .map { InstaladorDeHooks(caminhoDoHook: $0) }
    }

    var body: some View {
        Section {
            Text("Hooks do Claude Code").fontWeight(.semibold)
            Text(instalado ? "Instalados em ~/.claude/settings.json." : "Não instalados.")
                .foregroundStyle(.secondary)
            if instalador == nil {
                Text("Só dá para instalar a partir do Inari.app (scripts/montar-app.sh). Este processo não está dentro de um .app.")
                    .font(.callout).foregroundStyle(.orange)
            }
            if !instalado {
                Text("Serão gravados em ~/.claude/settings.json (com backup antes):")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(InstaladorDeHooks.eventosGravados, id: \.nome) { evento in
                    Text("• \(descricao(evento))").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Instalar hooks") { executar { try $0.instalar(em: Caminhos.ajustesDoClaude) } }
                    .disabled(instalador == nil || instalado)
                Button("Remover hooks") { executar { try $0.desinstalar(de: Caminhos.ajustesDoClaude) } }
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
        let dados = try? Data(contentsOf: Caminhos.ajustesDoClaude)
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
            erro = "O ~/.claude/settings.json não é um JSON válido (ou a chave hooks tem formato inesperado). Nada foi alterado."
        } catch {
            erro = "Não consegui alterar o settings.json: \(error.localizedDescription)"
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
