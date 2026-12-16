import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let ilha = SecaoDeConfiguracao(
        id: "ilha", titulo: tr("Ilha", "Island"), icone: "rectangle.topthird.inset.filled", ordem: 20
    ) { modelo in AnyView(SecaoIlhaView(modelo: modelo)) }
}

private struct SecaoIlhaView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section {
                Picker(tr("Tamanho", "Size"), selection: $modelo.ajustes.modo) {
                    Text(tr("Compacto", "Compact")).tag(ModoDaIlha.compacto)
                    Text(tr("Normal", "Normal")).tag(ModoDaIlha.normal)
                }
                .pickerStyle(.segmented)
                LabeledContent(tr("Tela", "Display")) { SeletorDeTela(tela: $modelo.ajustes.tela) }
                Toggle(tr("Abrir sozinha com aviso", "Open on its own for alerts"), isOn: $modelo.ajustes.abrirSozinha)
                Toggle(tr("Fechar sozinha quando a lista esvazia", "Close on its own when the list empties"), isOn: $modelo.ajustes.fecharSozinha)
                Toggle(tr("Fixar aberta (só o Recolher fecha)", "Keep open (only Collapse closes it)"), isOn: $modelo.ajustes.fixarAberta)
                Toggle(tr("Mostrar cota na barra", "Show quota in the bar"), isOn: $modelo.ajustes.mostrarCota)
                Toggle(tr("Mostrar CPU e memória com a ilha fechada", "Show CPU and memory with the island closed"), isOn: $modelo.ajustes.usoNaBarra)
                if LeitorDeReuniao.disponivel {
                    Toggle(tr("Discreta ao compartilhar a tela", "Low-key when sharing the screen"), isOn: $modelo.ajustes.reuniaoAutomatica)
                } else {
                    LabeledContent(tr("Discreta ao compartilhar a tela", "Low-key when sharing the screen"), value: tr("indisponível nesta versão do macOS", "not available on this macOS version"))
                }
                Picker(tr("Duração do foco", "Focus length"), selection: $modelo.ajustes.duracaoDoFoco) {
                    ForEach(ResumoDoFoco.duracoes, id: \.self) { Text("\($0) min").tag($0) }
                }
                Toggle(tr("Raposinha solta na tela (arraste para onde quiser)", "Little fox loose on screen (drag it anywhere)"), isOn: $modelo.ajustes.raposinhaSolta)
            }
            Section(tr("Resumo da manhã", "Morning summary")) {
                Toggle(tr("Mostrar o \"Bom dia\" na primeira abertura do dia", "Show \"Good morning\" the first time you open it each day"), isOn: $modelo.ajustes.resumoDaManha)
                Picker(tr("A partir de", "Not before"), selection: $modelo.ajustes.horaDoResumo) {
                    ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
                }
                .disabled(!modelo.ajustes.resumoDaManha)
                Text(tr(
                    "Reuniões de hoje, PRs esperando você, sessões do Orca, entregas do kit e a cota da conta em uso. Abre sozinho quando o Mac acorda depois dessa hora.",
                    "Today's meetings, PRs waiting on you, Orca sessions, kit deliveries and the quota of the account in use. Opens on its own when the Mac wakes after that time."))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
