import InariNucleo
import SwiftUI

/// Aba Agendados da ilha (INA-F57): o formulário do pedido e a lista dos que esperam a hora.
struct AgendaView: View {
    let modelo: ModeloDaAgenda
    /// A hora em que a cota renova (já com a margem); `nil` desliga "Quando a cota renovar".
    let renovacaoDaCota: Date?
    let modo: ModoDaIlha
    /// Chats e workspaces do Orca para o "Para".
    let orca: (chats: [AgenteDoOrca], pastas: [PastaDoOrca])
    /// Desligado ("Mostrar só o Orca"), o "Para" não oferece o app do Claude.
    let comAppClaude: Bool
    /// O campo de texto precisa do teclado: a ilha aberta sozinha ainda não é janela-chave.
    let aoPedirTeclado: () -> Void

    private enum Opcao: Hashable { case hora, cota }

    @State private var texto = ""
    @State private var sessoes: [SessaoRecente] = []
    /// A lista do "Para" ainda está sendo lida: o menu e a pílula dizem isso em vez de ficar vazios.
    @State private var carregandoSessoes = true
    /// `s:<sessaoDoApp>`, `p:<pasta>`, `o:<sessão do Orca>` ou `w:<worktree do Orca>`; vazio = nada escolhido.
    @State private var destino = ""
    @State private var opcao: Opcao = .hora
    @State private var hora = Date()
    /// A hora exata de um atalho; mexer no relógio limpa e volta a `proximaOcorrencia(de: hora)`.
    @State private var escolhido: Date?
    @State private var mostraRelogio = false
    @State private var recusa: String?
    @FocusState private var campoComFoco: Bool
    @State private var frase = ""
    @State private var recusaDoLembrete: String?
    @FocusState private var lembreteComFoco: Bool

    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }
    private var textoLimpo: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var pastas: [String] { pastasRecentes(sessoes) }
    private var cotaAtiva: Bool { opcao == .cota && renovacaoDaCota != nil }
    private var alvoDaHora: Date { escolhido ?? proximaOcorrencia(de: hora) }

    var body: some View {
        lembreteRapido
        formulario
        lista
    }

    // MARK: - Lembrete rápido

    /// Uma linha: "15h ligar pro João" + Enter vira lembrete; sem hora reconhecível, a recusa aparece embaixo.
    private var lembreteRapido: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(tr("Lembrete: 15h ligar pro João", "Reminder: 3pm call mom"), text: $frase)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(Paleta.texto)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paleta.trilho, lineWidth: 1))
                .focused($lembreteComFoco)
                .onTapGesture {
                    aoPedirTeclado()
                    lembreteComFoco = true
                }
                .onSubmit {
                    recusaDoLembrete = modelo.lembrar(frase)
                    if recusaDoLembrete == nil { frase = "" }
                }
                .accessibilityLabel(tr("Lembrete rápido", "Quick reminder"))
            if let recusaDoLembrete {
                Text(recusaDoLembrete).font(.system(size: 11)).foregroundStyle(Paleta.laranja)
            }
        }
    }

    // MARK: - Formulário

    private var formulario: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Novo pedido", "New Request"))
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
            TextField(tr("O que pedir", "What to ask"), text: $texto, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(Paleta.texto)
                .lineLimit(3...6)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Paleta.trilho, lineWidth: 1))
                .focused($campoComFoco)
                .onTapGesture {
                    aoPedirTeclado()
                    campoComFoco = true
                }
            HStack(spacing: 8) {
                pilulaPara
                pilulaQuando
                Spacer(minLength: 4)
                if let recusa {
                    Text(recusa).font(.system(size: 11)).foregroundStyle(Paleta.laranja)
                        .lineLimit(1).truncationMode(.tail)
                }
                Button(tr("Agendar", "Schedule"), action: agendar)
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
                    .disabled(textoLimpo.isEmpty)
                    .layoutPriority(1)
            }
            if mostraRelogio && opcao == .hora {
                DatePicker(
                    tr("Hora", "Time"),
                    selection: Binding(get: { hora }, set: { hora = $0; escolhido = nil }),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
            }
            atalhos
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
        .task { await carregarSessoes() }
    }

    /// Teto do rótulo da pílula "Para": título de sessão longo é cortado em vez de estourar a linha do compor
    /// (o `.fixedSize()` do menu ignora a largura proposta, então o corte é no texto).
    private static let letrasNaPilula = 24

    private var nomeDoDestino: String {
        if destino.hasPrefix("s:") {
            let id = String(destino.dropFirst(2))
            guard let titulo = sessoes.first(where: { $0.sessaoDoApp == id })?.titulo else { return tr("Escolha", "Choose") }
            return titulo.count > Self.letrasNaPilula ? titulo.prefix(Self.letrasNaPilula - 1) + "…" : titulo
        }
        if destino.hasPrefix("p:") { return URL(fileURLWithPath: String(destino.dropFirst(2))).lastPathComponent }
        if let nome = destinoEscolhido().map(\.nome) {
            return nome.count > Self.letrasNaPilula ? nome.prefix(Self.letrasNaPilula - 1) + "…" : nome
        }
        return carregandoSessoes && comAppClaude ? tr("carregando…", "loading…") : tr("Escolha", "Choose")
    }

    /// Item do menu com a marca do macOS quando é o destino escolhido.
    private func opcaoDoPara(_ titulo: String, chave: String) -> some View {
        Toggle(titulo, isOn: Binding(get: { destino == chave }, set: { if $0 { destino = chave } }))
    }

    private var pilulaPara: some View {
        PilulaDeMenu(prefixo: tr("Para", "To"), rotulo: nomeDoDestino) {
            if !orca.chats.isEmpty {
                Section(tr("Chats do Orca", "Orca chats")) {
                    ForEach(orca.chats, id: \.orcaSessionId) { a in
                        opcaoDoPara(Self.tituloNoOrca(a), chave: "o:" + a.orcaSessionId)
                    }
                }
            }
            if !orca.pastas.isEmpty {
                Section(tr("Sessão nova no Orca em", "New Orca session in")) {
                    ForEach(orca.pastas) { p in
                        opcaoDoPara("\(p.nome) (\(p.agente))", chave: "w:" + p.id)
                    }
                }
            }
            if comAppClaude {
                if carregandoSessoes && sessoes.isEmpty {
                    Text(tr("Carregando sessões…", "Loading sessions…"))
                }
                Section(tr("Sessões do app do Claude", "Claude app sessions")) {
                    ForEach(sessoes) { s in
                        opcaoDoPara(s.titulo, chave: "s:" + s.sessaoDoApp)
                    }
                }
                Section(tr("Sessão nova no app do Claude em", "New Claude app session in")) {
                    ForEach(pastas, id: \.self) { p in
                        opcaoDoPara(URL(fileURLWithPath: p).lastPathComponent, chave: "p:" + p)
                    }
                }
            }
        }
    }

    private var pilulaQuando: some View {
        PilulaDeMenu(
            prefixo: tr("Quando", "When"),
            rotulo: cotaAtiva
                ? tr("quando a cota renovar", "when the quota resets")
                : textoDaHoraDoPedido(.hora(alvoDaHora))
        ) {
            Button(tr("Escolher hora", "Pick a time")) {
                hora = alvoDaHora
                escolhido = nil
                opcao = .hora
                mostraRelogio = true
            }
            Button(tr("Quando a cota renovar", "When the quota resets")) { opcao = .cota }
                .disabled(renovacaoDaCota == nil)
        }
    }

    // MARK: - Atalhos

    private func chip(_ rotulo: String, escolhido: Bool, cota: Bool = false, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Text(rotulo)
                .font(.system(size: 11))
                .foregroundStyle(cota ? Paleta.laranjaClaro : Paleta.textoSuave)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(cota ? Color.clear : Paleta.elevada, in: Capsule())
                .overlay {
                    if escolhido {
                        Capsule().strokeBorder(Paleta.laranja, lineWidth: 1)
                    } else if cota {
                        Capsule().strokeBorder(Paleta.bordaBrasa, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var chips: some View {
        HStack(spacing: 6) {
            if let renovacaoDaCota {
                chip(
                    tr(
                        "Quando a cota renovar · \(Self.hhmm(renovacaoDaCota))",
                        "When the quota resets · \(Self.hhmm(renovacaoDaCota))"),
                    escolhido: cotaAtiva, cota: true
                ) { opcao = .cota }
            }
            ForEach(Array(atalhosDeHora(agora: Date(), calendario: .current).enumerated()), id: \.offset) { _, atalho in
                let data = Self.data(do: atalho)
                chip(Self.rotulo(de: atalho), escolhido: opcao == .hora && escolhido == data) {
                    opcao = .hora
                    escolhido = data
                }
            }
        }
    }

    private var atalhos: some View {
        ViewThatFits(in: .horizontal) {
            chips
            ScrollView(.horizontal, showsIndicators: false) { chips }
        }
    }

    private static func data(do atalho: AtalhoDeHora) -> Date {
        switch atalho {
        case .emUmaHora(let d), .hojeAs22(let d), .amanhaAs9(let d): d
        }
    }

    private static func rotulo(de atalho: AtalhoDeHora) -> String {
        switch atalho {
        case .emUmaHora: tr("em 1 h", "in 1 h")
        case .hojeAs22(let d): tr("hoje \(hhmm(d))", "today \(hhmm(d))")
        case .amanhaAs9(let d): tr("amanhã \(hhmm(d))", "tomorrow \(hhmm(d))")
        }
    }

    private func carregarSessoes() async {
        let raiz = PastaDoApp(raiz: PastaDoApp.padrao).sessoes
        sessoes = await Task.detached(priority: .userInitiated) { sessoesRecentes(em: raiz) }.value
        carregandoSessoes = false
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
        if destino.hasPrefix("o:") {
            let id = String(destino.dropFirst(2))
            guard let a = orca.chats.first(where: { $0.orcaSessionId == id }) else { return nil }
            return .orca(sessao: id, titulo: Self.tituloNoOrca(a))
        }
        if destino.hasPrefix("w:") {
            let id = String(destino.dropFirst(2))
            guard let p = orca.pastas.first(where: { $0.id == id }) else { return nil }
            return .novaNoOrca(worktree: id, nome: p.nome, agente: p.agente)
        }
        return nil
    }

    private static func tituloNoOrca(_ a: AgenteDoOrca) -> String {
        let titulo = a.title?.isEmpty == false ? a.title! : (a.agent ?? "Orca")
        return a.repo.map { "\(titulo) · \($0)" } ?? titulo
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
            quando = .hora(alvoDaHora)
        }
        if let erro = modelo.agendar(texto: textoLimpo, destino: alvo, quando: quando) {
            recusa = Self.frase(erro)
        } else {
            recusa = nil
            texto = ""
            escolhido = nil
            mostraRelogio = false
        }
    }

    private static func frase(_ r: RecusaDoAgendamento) -> String {
        switch r {
        case .textoVazio: tr("Escreva o pedido", "Write the request")
        case .horaPassada: tr("Essa hora já passou", "That time has already passed")
        case .destinoInvalido: tr("Destino inválido", "Invalid destination")
        case .textoLongo: tr("Pedido longo demais", "Request is too long")
        case .semDisco: tr("Não consegui gravar o pedido", "Could not save the request")
        }
    }

    // MARK: - Lista

    @ViewBuilder private var lista: some View {
        let linhas = linhasDaAgenda(
            modelo.pedidos, renovacaoDaCota: renovacaoDaCota, agora: Date(), calendario: .current)
        let pendentes = modelo.lembretes.filter { !$0.naTela }
        ForEach(pendentes) { linhaDoLembrete($0) }
        if linhas.isEmpty && pendentes.isEmpty {
            Text(tr("Nada agendado.", "Nothing scheduled.")).font(.system(size: 13)).foregroundStyle(Paleta.secundario)
        }
        ForEach(linhas) { linha in
            switch linha {
            case .dia(let d):
                Text(Self.rotuloDoDia(d))
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
            case .marcoDaCota(let d):
                marco(d)
            case .pedido(let p):
                linhaDoPedido(p)
            }
        }
    }

    private static func rotuloDoDia(_ d: DiaDaAgenda) -> String {
        switch d {
        case .hoje: return tr("Hoje", "Today")
        case .amanha: return tr("Amanhã", "Tomorrow")
        case .outro(let data):
            return diaDaSemanaEDiaEMes(data)
        }
    }

    private func marco(_ d: Date) -> some View {
        HStack(spacing: 8) {
            Text(Self.hhmm(d)).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.laranja)
                .frame(width: 44, alignment: .trailing)
            Circle().strokeBorder(Paleta.laranja, lineWidth: 2).frame(width: 9, height: 9)
            Path { $0.move(to: CGPoint(x: 0, y: 0.5)); $0.addLine(to: CGPoint(x: 24, y: 0.5)) }
                .stroke(Paleta.bordaBrasa, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .frame(width: 24, height: 1)
            Text(tr("a cota renova", "quota resets")).font(.system(size: 11)).foregroundStyle(Paleta.laranjaClaro)
            Spacer(minLength: 0)
        }
    }

    private func linhaDoPedido(_ p: PedidoAgendado) -> some View {
        let primeiraLinha = String(p.texto.split(separator: "\n", omittingEmptySubsequences: true).first ?? "")
        return HStack(spacing: 8) {
            Text(Self.hhmm(p.quando.alvo)).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .frame(width: 44, alignment: .trailing)
            ZStack {
                Rectangle().fill(Paleta.trilho).frame(width: 1)
                Circle().fill(Paleta.texto).frame(width: 9, height: 9)
            }
            .frame(width: 9)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(primeiraLinha)
                        .font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
                    Text("→ " + p.destino.nome)
                        .font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).truncationMode(.tail)
                }
                Spacer(minLength: 4)
                Button {
                    guard aceitaClique(agora: Date(), ultimaMudanca: modelo.mudouEm) else { return }
                    modelo.cancelar(p.id)
                } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Paleta.secundario)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Cancelar pedido para \(p.destino.nome): \(primeiraLinha)", "Cancel request to \(p.destino.nome): \(primeiraLinha)"))
            }
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func linhaDoLembrete(_ l: LembreteRapido) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "bell").font(.system(size: 11)).foregroundStyle(Paleta.laranja)
            Text(textoDaHoraDoPedido(.hora(l.hora))).font(.system(size: 12, weight: .bold)).foregroundStyle(Paleta.texto)
            Text(l.texto).font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 4)
            Button {
                guard aceitaClique(agora: Date(), ultimaMudanca: modelo.mudouEm) else { return }
                modelo.concluirLembrete(l.id)
            } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Paleta.secundario)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("Cancelar lembrete: \(l.texto)", "Cancel reminder: \(l.texto)"))
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 10))
    }

    private static func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

}

/// Dia da semana abreviado (`sex`).
private func diaDaSemana(_ d: Date) -> String {
    let dias = [tr("dom", "Sun"), tr("seg", "Mon"), tr("ter", "Tue"), tr("qua", "Wed"), tr("qui", "Thu"), tr("sex", "Fri"), tr("sáb", "Sat")]
    return dias[(Calendar.current.component(.weekday, from: d) - 1) % 7]
}

/// `hoje 02:00`, `amanhã 02:00`, `sex 02:00` ou `quando a cota renovar · hoje 02:01`.
func textoDaHoraDoPedido(_ q: QuandoDoPedido) -> String {
    let cal = Calendar.current
    func hhmm(_ d: Date) -> String {
        let c = cal.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    switch q {
    case .cotaRenovar(let d):
        return tr("quando a cota renovar · \(textoDaHoraDoPedido(.hora(d)))", "when the quota resets · \(textoDaHoraDoPedido(.hora(d)))")
    case .hora(let d):
        if cal.isDateInToday(d) { return tr("hoje \(hhmm(d))", "today \(hhmm(d))") }
        if cal.isDateInTomorrow(d) { return tr("amanhã \(hhmm(d))", "tomorrow \(hhmm(d))") }
        return "\(diaDaSemana(d)) \(hhmm(d))"
    }
}

/// Pílula do compor ("Para", "Quando"): prefixo apagado, valor escolhido e o ▾, abrindo um menu.
/// `.menuStyle(.button)` com botão plano desenha o rótulo inteiro; o `.borderlessButton` virava um botão do
/// AppKit com o título do primeiro texto e a pílula mostrava só "Para"/"Quando" (INA-F74).
struct PilulaDeMenu<Itens: View>: View {
    let prefixo: String
    let rotulo: String
    @ViewBuilder let itens: () -> Itens

    var body: some View {
        Menu(content: itens) {
            HStack(spacing: 4) {
                Text(prefixo).foregroundStyle(Paleta.secundario)
                Text(rotulo).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
                Text("▾").foregroundStyle(Paleta.secundario)
            }
            .font(.system(size: 12))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Paleta.elevada, in: Capsule())
            .overlay(Capsule().strokeBorder(Paleta.bordaElevada, lineWidth: 1))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
