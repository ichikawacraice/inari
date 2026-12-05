import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let lembretes = SecaoDeConfiguracao(
        id: "lembretes", titulo: tr("Lembretes", "Reminders"), icone: "bell.badge", ordem: 30
    ) { modelo in AnyView(SecaoLembretesView(modelo: modelo)) }
}

private struct SecaoLembretesView: View {
    @Bindable var modelo: ModeloDoApp

    /// Segunda a domingo, com o `weekday` do `Calendar` (1 = dom … 7 = sáb).
    private static var dias: [(nome: String, weekday: Int)] {
        [
            (tr("seg", "Mon"), 2), (tr("ter", "Tue"), 3), (tr("qua", "Wed"), 4), (tr("qui", "Thu"), 5),
            (tr("sex", "Fri"), 6), (tr("sáb", "Sat"), 7), (tr("dom", "Sun"), 1),
        ]
    }

    var body: some View {
        Form {
            Section(tr("Lembretes", "Reminders")) {
                lembrete(tr("Beber água", "Drink water"), ligado: $modelo.ajustes.lembretes.agua, minutos: $modelo.ajustes.lembretes.minutosAgua)
                lembrete(
                    tr("Levantar e alongar", "Stand up and stretch"), ligado: $modelo.ajustes.lembretes.alongar,
                    minutos: $modelo.ajustes.lembretes.minutosAlongar)
            }
            Section(tr("Horário", "Schedule")) {
                Picker(tr("Das", "From"), selection: inicio) {
                    ForEach(0...23, id: \.self) { Text(hora($0)).tag($0) }
                }
                Picker(tr("às", "to"), selection: $modelo.ajustes.lembretes.fim) {
                    ForEach((modelo.ajustes.lembretes.inicio + 1)...24, id: \.self) { Text(hora($0)).tag($0) }
                }
                ForEach(Self.dias, id: \.weekday) { dia in
                    Toggle(dia.nome, isOn: diaMarcado(dia.weekday))
                }
                Text(modelo.ajustes.lembretes.resumoDoHorario).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func lembrete(_ titulo: String, ligado: Binding<Bool>, minutos: Binding<Int>) -> some View {
        HStack {
            Toggle(titulo, isOn: ligado)
            Spacer()
            Stepper(tr("\(minutos.wrappedValue) min", "\(minutos.wrappedValue) min"), value: minutos, in: ConfigDeLembretes.minutosValidos, step: 5)
        }
    }

    private func hora(_ h: Int) -> String { String(format: "%02d:00", h) }

    /// Mexer no início empurra o fim para manter fim > início.
    private var inicio: Binding<Int> {
        Binding(
            get: { modelo.ajustes.lembretes.inicio },
            set: { novo in
                modelo.ajustes.lembretes.inicio = novo
                if modelo.ajustes.lembretes.fim <= novo { modelo.ajustes.lembretes.fim = novo + 1 }
            })
    }

    private func diaMarcado(_ weekday: Int) -> Binding<Bool> {
        Binding(
            get: { modelo.ajustes.lembretes.dias.contains(weekday) },
            set: { ligado in
                if ligado { modelo.ajustes.lembretes.dias.insert(weekday) } else { modelo.ajustes.lembretes.dias.remove(weekday) }
            })
    }
}
