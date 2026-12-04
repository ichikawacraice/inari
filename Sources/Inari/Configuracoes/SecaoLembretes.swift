import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let lembretes = SecaoDeConfiguracao(
        id: "lembretes", titulo: "Lembretes", icone: "bell.badge", ordem: 30
    ) { modelo in AnyView(SecaoLembretesView(modelo: modelo)) }
}

private struct SecaoLembretesView: View {
    @Bindable var modelo: ModeloDoApp

    /// Segunda a domingo, com o `weekday` do `Calendar` (1 = dom … 7 = sáb).
    private static let dias: [(nome: String, weekday: Int)] = [
        ("seg", 2), ("ter", 3), ("qua", 4), ("qui", 5), ("sex", 6), ("sáb", 7), ("dom", 1),
    ]

    var body: some View {
        Form {
            Section("Lembretes") {
                lembrete("Beber água", ligado: $modelo.ajustes.lembretes.agua, minutos: $modelo.ajustes.lembretes.minutosAgua)
                lembrete(
                    "Levantar e alongar", ligado: $modelo.ajustes.lembretes.alongar,
                    minutos: $modelo.ajustes.lembretes.minutosAlongar)
            }
            Section("Horário") {
                Picker("Das", selection: inicio) {
                    ForEach(0...23, id: \.self) { Text(hora($0)).tag($0) }
                }
                Picker("às", selection: $modelo.ajustes.lembretes.fim) {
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
            Stepper("\(minutos.wrappedValue) min", value: minutos, in: ConfigDeLembretes.minutosValidos, step: 5)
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
