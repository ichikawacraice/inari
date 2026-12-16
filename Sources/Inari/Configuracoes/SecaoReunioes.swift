import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let reunioes = SecaoDeConfiguracao(
        id: "reunioes", titulo: tr("Reuniões", "Meetings"), icone: "calendar", ordem: 35
    ) { modelo in AnyView(SecaoReunioesView(modelo: modelo)) }
}

private struct SecaoReunioesView: View {
    @Bindable var modelo: ModeloDoApp

    var body: some View {
        Form {
            Section(tr("Reuniões do calendário", "Calendar meetings")) {
                Toggle(tr("Avisar das reuniões do calendário", "Alert me about calendar meetings"), isOn: $modelo.ajustes.reunioes)
                Text(tr(
                    "Lê o Calendário do Mac (que pode receber suas contas Google). Um cartão 10 e 1 min antes de cada reunião, com Entrar quando há link de Meet, Zoom ou Teams. Eventos de dia inteiro e os que você recusou ficam de fora.",
                    "Reads the Mac's Calendar (which can receive your Google accounts). A card 10 and 1 min before each meeting, with Join when there is a Meet, Zoom or Teams link. All-day events and the ones you declined are left out."))
                    .foregroundStyle(.secondary)
                if modelo.ajustes.reunioes && modelo.reunioes.acesso == .negado {
                    CalendarioNegadoView()
                }
                Toggle(tr("Modo reunião durante o evento", "Meeting mode during the event"), isOn: $modelo.ajustes.reuniaoNoEvento)
                    .disabled(!modelo.ajustes.reunioes)
            }
            if modelo.ajustes.reunioes && modelo.reunioes.acesso == .permitido && !modelo.reunioes.calendarios.isEmpty {
                Section(tr("Calendários que avisam", "Calendars that alert")) {
                    ForEach(modelo.reunioes.calendarios, id: \.id) { cal in
                        Toggle(isOn: avisa(cal.id)) {
                            Text(cal.nome)
                            if !cal.conta.isEmpty { Text(cal.conta) }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { modelo.reunioes.relerAcesso() }
    }

    private func avisa(_ id: String) -> Binding<Bool> {
        Binding(
            get: { !modelo.ajustes.calendariosIgnorados.contains(id) },
            set: { liga in
                modelo.ajustes.calendariosIgnorados.removeAll { $0 == id }
                if !liga { modelo.ajustes.calendariosIgnorados.append(id) }
            })
    }
}

/// Acesso ao Calendário negado: explica e leva aos Ajustes do Sistema (seções Reuniões e Conexões).
struct CalendarioNegadoView: View {
    var body: some View {
        Text(tr(
            "O Inari não tem acesso ao Calendário. Libere em Ajustes do Sistema › Privacidade e Segurança › Calendários e ligue de novo aqui.",
            "Inari has no access to Calendar. Allow it in System Settings › Privacy & Security › Calendars and turn this on again here."))
            .foregroundStyle(.orange)
        Button(tr("Abrir Ajustes do Sistema", "Open System Settings")) { abrirAjustesDoCalendario() }
    }
}
