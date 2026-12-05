import InariNucleo
import SwiftUI

/// Aba Agendados da ilha (INA-F57): o formulário do pedido e a lista dos que esperam a hora.
struct AgendaView: View {
    let modelo: ModeloDaAgenda
    /// A hora em que a cota renova (já com a margem); `nil` desliga "Quando a cota renovar".
    let renovacaoDaCota: Date?
    let modo: ModoDaIlha
    /// O campo de texto precisa do teclado: a ilha aberta sozinha ainda não é janela-chave.
    let aoPedirTeclado: () -> Void

    private enum Opcao: Hashable { case hora, cota }

    @State private var texto = ""
    @State private var sessoes: [SessaoRecente] = []
    /// `s:<sessaoDoApp>` ou `p:<pasta>`; vazio = nada escolhido.
    @State private var destino = ""
    @State private var opcao: Opcao = .hora
    @State private var hora = Date()
    @State private var recusa: String?
    @FocusState private var campoComFoco: Bool

    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }
    private var textoLimpo: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var pastas: [String] { pastasRecentes(sessoes) }

    var body: some View {
        formulario
        lista
    }

    // MARK: - Formulário

    private var formulario: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(tr("O que pedir", "What to ask"), text: $texto, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(Paleta.texto)
                .lineLimit(3...6)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 7))
                .focused($campoComFoco)
                .onTapGesture {
                    aoPedirTeclado()
                    campoComFoco = true
                }
            HStack(spacing: 8) {
                Text(tr("Para", "To")).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                Picker(tr("Para", "To"), selection: $destino) {
                    Text(tr("Escolha", "Choose")).tag("")
                    Section(tr("Sessões", "Sessions")) {
                        ForEach(sessoes) { s in Text(s.titulo).tag("s:" + s.sessaoDoApp) }
                    }
                    Section(tr("Sessão nova em", "New session in")) {
                        ForEach(pastas, id: \.self) { p in
                            Text(URL(fileURLWithPath: p).lastPathComponent).tag("p:" + p)
                        }
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            Picker(tr("Quando", "When"), selection: $opcao) {
                Text(tr("Hora", "Time")).tag(Opcao.hora)
                Text(rotuloDaCota).tag(Opcao.cota).disabled(renovacaoDaCota == nil)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            if opcao == .hora || renovacaoDaCota == nil {
                HStack(spacing: 8) {
                    DatePicker(tr("Hora", "Time"), selection: $hora, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                    Text(Calendar.current.isDateInToday(proximaOcorrencia(de: hora)) ? tr("hoje", "today") : tr("amanhã", "tomorrow"))
                        .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                }
            }
            HStack(spacing: 8) {
                Button(tr("Agendar", "Schedule"), action: agendar)
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
                    .disabled(textoLimpo.isEmpty)
                if let recusa {
                    Text(recusa).font(.system(size: 11)).foregroundStyle(Paleta.laranja)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
        .task { await carregarSessoes() }
    }

    private var rotuloDaCota: String {
        guard let renovacaoDaCota else { return tr("Quando a cota renovar", "When the quota resets") }
        return tr("Quando a cota renovar (\(Self.horaDoPedido(.hora(renovacaoDaCota))))", "When the quota resets (\(Self.horaDoPedido(.hora(renovacaoDaCota))))")
    }

    private func carregarSessoes() async {
        let raiz = PastaDoApp(raiz: PastaDoApp.padrao).sessoes
        sessoes = await Task.detached(priority: .utility) { sessoesRecentes(em: raiz) }.value
    }

    /// A próxima vez que o relógio marca esta hora: hoje se ainda não passou, senão amanhã.
    private func proximaOcorrencia(de hora: Date) -> Date {
        let cal = Calendar.current
        let c = cal.dateComponents([.hour, .minute], from: hora)
        return cal.nextDate(after: Date(), matching: c, matchingPolicy: .nextTime) ?? hora
    }

    private func destinoEscolhido() -> DestinoDoPedido? {
        if destino.hasPrefix("s:") {
            let id = String(destino.dropFirst(2))
            guard let s = sessoes.first(where: { $0.sessaoDoApp == id }) else { return nil }
            return .sessao(sessaoDoApp: s.sessaoDoApp, titulo: s.titulo)
        }
        if destino.hasPrefix("p:") { return .novaSessao(pasta: String(destino.dropFirst(2))) }
        return nil
    }

    private func agendar() {
        guard let alvo = destinoEscolhido() else {
            recusa = Self.frase(.destinoInvalido)
            return
        }
        let quando: QuandoDoPedido
        if opcao == .cota, let renovacaoDaCota {
            quando = .cotaRenovar(renovacaoDaCota)
        } else {
            quando = .hora(proximaOcorrencia(de: hora))
        }
        if let erro = modelo.agendar(texto: textoLimpo, destino: alvo, quando: quando) {
            recusa = Self.frase(erro)
        } else {
            recusa = nil
            texto = ""
        }
    }

    private static func frase(_ r: RecusaDoAgendamento) -> String {
        switch r {
        case .textoVazio: tr("Escreva o pedido", "Write the request")
        case .horaPassada: tr("Essa hora já passou", "That time has already passed")
        case .destinoInvalido: tr("Destino inválido", "Invalid destination")
        case .textoLongo: tr("Pedido longo demais", "Request is too long")
        }
    }

    // MARK: - Lista

    @ViewBuilder private var lista: some View {
        Text(tr("Agendados", "Scheduled")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
        if modelo.pedidos.isEmpty {
            Text(tr("Nada agendado.", "Nothing scheduled.")).font(.system(size: 13)).foregroundStyle(Paleta.secundario)
        }
        ForEach(modelo.pedidos) { p in
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.horaDoPedido(p.quando)).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                    Text(p.destino.nome).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(1)
                    Text(String(p.texto.split(separator: "\n", omittingEmptySubsequences: true).first ?? ""))
                        .font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
                }
                Spacer(minLength: 8)
                Button(tr("Cancelar", "Cancel")) {
                    guard aceitaClique(agora: Date(), ultimaMudanca: modelo.mudouEm) else { return }
                    modelo.cancelar(p.id)
                }
                .buttonStyle(BotaoContorno(altura: medidas.botao))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private static func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// `hoje 02:00`, `amanhã 02:00`, `sex 02:00` ou `quando a cota renovar · hoje 02:01`.
    private static func horaDoPedido(_ q: QuandoDoPedido) -> String {
        let cal = Calendar.current
        switch q {
        case .cotaRenovar(let d):
            return tr("quando a cota renovar · \(horaDoPedido(.hora(d)))", "when the quota resets · \(horaDoPedido(.hora(d)))")
        case .hora(let d):
            if cal.isDateInToday(d) { return tr("hoje \(hhmm(d))", "today \(hhmm(d))") }
            if cal.isDateInTomorrow(d) { return tr("amanhã \(hhmm(d))", "tomorrow \(hhmm(d))") }
            let dias = [tr("dom", "Sun"), tr("seg", "Mon"), tr("ter", "Tue"), tr("qua", "Wed"), tr("qui", "Thu"), tr("sex", "Fri"), tr("sáb", "Sat")]
            let dia = dias[(cal.component(.weekday, from: d) - 1) % 7]
            return "\(dia) \(hhmm(d))"
        }
    }
}
