import AppKit
import InariNucleo
import SwiftUI

private let fusoDeSaoPaulo = TimeZone(identifier: "America/Sao_Paulo") ?? .current

/// Formatadores feitos uma vez: a lista de entregues chama a hora em cada cartão a cada redesenho.
@MainActor private enum FormatosDeHora {
    static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = fusoDeSaoPaulo
        return c
    }()
    private static var porIdioma: [Idioma: (doDia: DateFormatter, deOutroDia: DateFormatter)] = [:]

    /// Os dois formatadores do idioma atual, criados uma vez por idioma.
    static var atuais: (doDia: DateFormatter, deOutroDia: DateFormatter) {
        let idioma = IdiomaDoApp.atual.idioma
        if let feitos = porIdioma[idioma] { return feitos }
        let feitos = (
            doDia: formatador("HH:mm", idioma),
            deOutroDia: formatador("dd/MM HH:mm", idioma)
        )
        porIdioma[idioma] = feitos
        return feitos
    }

    private static func formatador(_ molde: String, _ idioma: Idioma) -> DateFormatter {
        let f = DateFormatter()
        f.locale = idioma.locale
        f.timeZone = fusoDeSaoPaulo
        f.dateFormat = molde
        return f
    }
}

/// `HH:mm` no mesmo dia, `dd/MM HH:mm` (`MM/dd HH:mm` em inglês) em outro, sempre em São Paulo.
@MainActor private func horaLegivel(_ data: Date, agora: Date = Date()) -> String {
    let mesmoDia = FormatosDeHora.calendario.isDate(data, inSameDayAs: agora)
    return (mesmoDia ? FormatosDeHora.atuais.doDia : FormatosDeHora.atuais.deOutroDia).string(from: data)
}

private func textoDoPR(_ pr: Int?, _ estado: String?) -> String? {
    guard let pr else { return nil }
    let sufixo: String
    switch estado {
    case "MERGED": sufixo = tr(" mergeado", " merged")
    case "OPEN": sufixo = tr(" aberto", " open")
    case "CLOSED": sufixo = tr(" fechado", " closed")
    default: sufixo = ""
    }
    return "PR #\(pr)\(sufixo)"
}

/// Aba Sessões da ilha: sessões por projeto, entregues e o uso do computador.
struct SessoesView: View {
    let modelo: ModeloDeSessoes
    let modo: ModoDaIlha
    /// A ilha fechada não desmonta a coluna (só some na opacidade): a coleta do uso segue este valor.
    let aberta: Bool

    @State private var abertos: Set<String> = []
    @State private var entreguesVisiveis = SessoesView.blocoDeEntregues
    @State private var filasAbertas: Set<String> = []

    private static let blocoDeEntregues = 10
    private var painel: PainelDeSessoes { modelo.painel }
    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }

    private func alternar(_ id: String) {
        if abertos.contains(id) { abertos.remove(id) } else { abertos.insert(id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            topo
            ForEach(painel.grupos) { grupo in grupoView(grupo) }
            if !painel.entregues.isEmpty { entregues }
            UsoDoComputadorView(modelo: modelo)
        }
        .onAppear { modelo.coletarUso(visivel: aberta) }
        .onChange(of: aberta) { _, agora in modelo.coletarUso(visivel: agora) }
        .onDisappear { modelo.coletarUso(visivel: false) }
    }

    // MARK: - Topo

    private var topo: some View {
        let hoje = entreguesHoje(painel.entregues, agora: Date(), calendario: FormatosDeHora.calendario)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let ausente = painel.ausente, ausente.ligado {
                    let desde = ausente.desde.map { tr(" · desde \(horaLegivel($0))", " · since \(horaLegivel($0))") } ?? ""
                    chip(tr("Ausente ligado\(desde)", "Away mode on\(desde)"), cor: Paleta.laranja)
                } else {
                    chip(tr("Ausente desligado", "Away mode off"))
                }
                chip(tr("\(painel.emAndamento) em andamento", "\(painel.emAndamento) running"))
                chip(tr("\(hoje) entregues hoje", "\(hoje) delivered today"), ponto: Paleta.salvia)
                Spacer(minLength: 0)
            }
            if !painel.fresca {
                Text(tr("Sem o status do app: abra uma sessão do Claude com a barra", "No app status: open a Claude session with the bar"))
                    .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
            }
        }
    }

    private func chip(_ texto: String, cor: Color = Paleta.texto, ponto: Color? = nil) -> some View {
        HStack(spacing: 5) {
            if let ponto { Circle().fill(ponto).frame(width: 6, height: 6) }
            Text(texto).font(.system(size: 11)).foregroundStyle(cor).lineLimit(1)
        }
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background(Paleta.elevada, in: Capsule())
        .fixedSize()
    }

    // MARK: - Sessões

    private func grupoView(_ grupo: GrupoDeSessoes) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(grupo.sessoes.isEmpty ? grupo.sigla : "\(grupo.sigla) · \(grupo.sessoes.count)")
                .font(.system(size: 11, weight: .semibold)).textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Paleta.secundario)
            if !grupo.sessoes.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(grupo.sessoes.enumerated()), id: \.element.id) { indice, c in
                        if indice > 0 { Rectangle().fill(Paleta.trilho).frame(height: 1) }
                        linhaDeSessao(c)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
            }
            if !grupo.fila.isEmpty { fila(grupo) }
            if !grupo.outras.isEmpty { outras(grupo) }
        }
    }

    private func atividade(_ data: Date?) -> String? {
        data.map { tr("há \(duracaoLegivel(Date().timeIntervalSince($0)))", "\(duracaoLegivel(Date().timeIntervalSince($0))) ago") }
    }

    /// Linha recolhida: chevron, rótulo de 12 pt e altura 24; o conteúdo aberto vem abaixo.
    private func linhaRecolhida(_ rotulo: String, aberta: Bool, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            HStack(spacing: 6) {
                Image(systemName: aberta ? "chevron.down" : "chevron.right").font(.system(size: 10))
                Text(rotulo).font(.system(size: 12)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Paleta.secundario)
            .frame(minHeight: 24)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(aberta ? tr("Recolhe a lista", "Collapses the list") : tr("Mostra a lista", "Shows the list"))
    }

    private func alternarFila(_ id: String) {
        if filasAbertas.contains(id) { filasAbertas.remove(id) } else { filasAbertas.insert(id) }
    }

    private func fila(_ grupo: GrupoDeSessoes) -> some View {
        let id = "fila:\(grupo.id)"
        let aberta = filasAbertas.contains(id)
        return VStack(alignment: .leading, spacing: 2) {
            linhaRecolhida(tr("Na fila sem dona · \(grupo.fila.count)", "Queued, unassigned · \(grupo.fila.count)"), aberta: aberta) { alternarFila(id) }
            if aberta {
                ForEach(grupo.fila) { i in
                    Text("\(i.rotulo) · \(i.titulo)").font(.system(size: 12)).foregroundStyle(Paleta.texto)
                        .lineLimit(2).padding(.horizontal, 12).padding(.leading, 16)
                }
            }
        }
    }

    private func outras(_ grupo: GrupoDeSessoes) -> some View {
        let id = "outras:\(grupo.id)"
        let aberta = filasAbertas.contains(id)
        return VStack(alignment: .leading, spacing: 2) {
            linhaRecolhida(tr("Outras sessões · \(grupo.outras.count)", "Other sessions · \(grupo.outras.count)"), aberta: aberta) { alternarFila(id) }
            if aberta {
                ForEach(grupo.outras, id: \.id) { s in
                    HStack(spacing: 8) {
                        Text(s.titulo).font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).layoutPriority(-1)
                        Spacer(minLength: 0)
                        Text(s.rodando ? tr("rodando agora", "running now") : atividade(s.ultimaAtividade) ?? "")
                            .font(.system(size: 11)).foregroundStyle(Paleta.secundario).fixedSize()
                    }
                    .padding(.horizontal, 12).padding(.leading, 16)
                }
            }
        }
    }

    private func textoDoEstado(_ c: CartaoDeSessao) -> String {
        if c.estado == .trabalhando, let agora = c.esteira.first(where: { $0.passo == .agora }) { return agora.nome }
        return c.estado.rotulo
    }

    private func linhaDeSessao(_ c: CartaoDeSessao) -> some View {
        let aberto = abertos.contains(c.id)
        let atencao = c.estado == .esperando || c.estado == .parada
        return VStack(alignment: .leading, spacing: 8) {
            Button { alternar(c.id) } label: {
                HStack(spacing: 8) {
                    Text(c.item.rotulo).font(.system(size: 12, weight: .bold)).foregroundStyle(Paleta.texto).lineLimit(1).fixedSize()
                    Text(c.item.titulo).font(.system(size: 12)).foregroundStyle(Paleta.textoSuave)
                        .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                    Spacer(minLength: 0)
                    esteiraView(c.esteira)
                    Text(textoDoEstado(c)).font(.system(size: 11))
                        .foregroundStyle(atencao ? Paleta.laranja : Paleta.secundario).lineLimit(1).fixedSize()
                    Text(c.rodando ? tr("agora", "now") : atividade(c.ultimaAtividade) ?? "")
                        .font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberto ? tr("Recolhe o detalhe", "Collapses the detail") : tr("Mostra o detalhe", "Shows the detail"))
            if aberto {
                VStack(alignment: .leading, spacing: 8) {
                    if let p = c.perguntas.first {
                        Text(tr("Esperando você em \(p.rotulo)", "Waiting for you in \(p.rotulo)")).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Paleta.laranja)
                    }
                    if let motivo = c.motivo {
                        Text(motivo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let pr = textoDoPR(c.pr, c.prEstado) {
                        Text(pr).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                    detalhe(c)
                    if let link = c.link {
                        Button(tr("Abrir sessão", "Open session")) { modelo.abrirSessao(link) }
                            .buttonStyle(BotaoContorno(altura: medidas.botao))
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Esteira compacta: cinco barrinhas, uma por etapa.
    private func esteiraView(_ etapas: [EtapaNaEsteira]) -> some View {
        HStack(spacing: 3) {
            ForEach(etapas, id: \.nome) { e in
                RoundedRectangle(cornerRadius: 2)
                    .fill(corDoPasso(e.passo))
                    .frame(width: 8, height: 4)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("etapa atual: \(etapas.first(where: { $0.passo == .agora })?.nome ?? "-")",
                               "current stage: \(etapas.first(where: { $0.passo == .agora })?.nome ?? "-")"))
    }

    private func corDoPasso(_ p: PassoNaEsteira) -> Color {
        switch p {
        case .feito: Paleta.secundario
        case .agora: Paleta.laranja
        case .falta: Paleta.trilho
        }
    }

    private func detalhe(_ c: CartaoDeSessao) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let a = c.item.andamento {
                if let feito = a.feito, !feito.isEmpty { bloco(tr("Feito", "Done"), feito) }
                if let falta = a.falta, !falta.isEmpty { bloco(tr("Falta", "To do"), falta) }
            }
            if c.tempos.semRegistro {
                Text(tr("Sem registro de etapas", "No stage record")).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            } else {
                let porEtapa = c.tempos.etapas.map { "\(nomeDaEtapa($0.etapa)) \(duracaoLegivel($0.segundos))" }.joined(separator: " · ")
                bloco(tr("Tempo por etapa", "Time per stage"), porEtapa)
            }
            if let total = c.tempos.total { bloco(tr("Total", "Total"), duracaoLegivel(total)) }
            if let custo = c.custo { bloco(tr("Custo", "Cost"), textoDoCusto(custo)) }
        }
    }

    private func bloco(_ rotulo: String, _ conteudo: String, cor: Color = Paleta.secundario) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rotulo).font(.system(size: 11, weight: .semibold)).foregroundStyle(cor)
            Text(conteudo).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    // MARK: - Entregues

    private var entregues: some View {
        let todas = painel.entregues
        let visiveis = Array(todas.prefix(entreguesVisiveis))
        let faltam = todas.count - visiveis.count
        let hoje = entreguesHoje(todas, agora: Date(), calendario: FormatosDeHora.calendario)
        let aberta = abertos.contains("entregues")
        return VStack(alignment: .leading, spacing: 2) {
            Button { alternar("entregues") } label: {
                HStack(spacing: 6) {
                    Image(systemName: aberta ? "chevron.down" : "chevron.right").font(.system(size: 10))
                    Circle().fill(Paleta.salvia).frame(width: 6, height: 6)
                    Text(tr("Entregues · \(hoje) hoje · \(todas.count) em 30 dias", "Delivered · \(hoje) today · \(todas.count) in 30 days"))
                        .font(.system(size: 12)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Paleta.secundario)
                .frame(minHeight: 30)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberta ? tr("Recolhe a lista", "Collapses the list") : tr("Mostra a lista", "Shows the list"))
            if aberta {
                VStack(spacing: 0) {
                    ForEach(Array(visiveis.enumerated()), id: \.element.id) { indice, i in
                        if indice > 0 { Rectangle().fill(Paleta.trilho).frame(height: 1) }
                        linhaDeEntrega(i)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
                if faltam > 0 {
                    // Em blocos: são mais de mil entregues em 30 dias, e o VStack monta todas de uma vez.
                    Button(tr("Ver mais (\(faltam))", "Show more (\(faltam))")) { entreguesVisiveis += Self.blocoDeEntregues }
                        .buttonStyle(BotaoContorno(altura: medidas.botao))
                }
            }
        }
    }

    private func linhaDeEntrega(_ i: ItemDoKit) -> some View {
        let id = "entrega:\(i.id)"
        let aberto = abertos.contains(id)
        let hora = (i.entrega?.em ?? i.atualizadoEm).map { horaLegivel($0) }
        return VStack(alignment: .leading, spacing: 8) {
            Button { alternar(id) } label: {
                HStack(spacing: 8) {
                    Text(i.rotulo).font(.system(size: 12, weight: .bold)).foregroundStyle(Paleta.texto).lineLimit(1).fixedSize()
                    Text(i.titulo).font(.system(size: 12)).foregroundStyle(Paleta.textoSuave)
                        .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                    Spacer(minLength: 0)
                    if let hora {
                        Text(hora).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).fixedSize()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberto ? tr("Recolhe o detalhe", "Collapses the detail") : tr("Mostra o detalhe", "Shows the detail"))
            if aberto, let e = i.entrega {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e.desfecho).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                        .fixedSize(horizontal: false, vertical: true)
                    if let pr = textoDoPR(i.pr, nil) {
                        Text(pr).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                    if let r = e.resultado, !r.isEmpty { bloco(tr("Resultado", "Result"), r) }
                    if let m = e.medido, !m.isEmpty { bloco(tr("Medido", "Measured"), m) }
                    if let n = e.naoMedido, !n.isEmpty { bloco(tr("Não medido", "Not measured"), n) }
                    if !e.proximos.isEmpty { bloco(tr("Próximos", "Next"), e.proximos.map { "· \($0)" }.joined(separator: "\n")) }
                    if let c = modelo.custo(de: i.id) { bloco(tr("Custo", "Cost"), textoDoCusto(c)) }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Uso do computador

private struct UsoDoComputadorView: View {
    let modelo: ModeloDeSessoes

    private var rotuloFechado: String {
        guard let u = modelo.uso, u.erro == nil else { return tr("Uso do computador", "Computer usage") }
        return tr(
            "Uso do computador · CPU \(textoDePorcento(u.cpu)) · memória \(textoDeBytes(u.memoria)) de \(textoDeBytes(u.memoriaTotal))",
            "Computer usage · CPU \(textoDePorcento(u.cpu)) · memory \(textoDeBytes(u.memoria)) of \(textoDeBytes(u.memoriaTotal))")
    }

    var body: some View {
        @Bindable var modelo = modelo
        VStack(alignment: .leading, spacing: 2) {
            Button { modelo.usoAberto.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: modelo.usoAberto ? "chevron.down" : "chevron.right").font(.system(size: 10))
                    Text(rotuloFechado).font(.system(size: 12)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Paleta.secundario)
                .frame(minHeight: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(modelo.usoAberto ? tr("Recolhe o uso", "Collapses the usage") : tr("Mostra o uso", "Shows the usage"))
            if modelo.usoAberto { conteudo }
        }
        .padding(.horizontal, 12)
    }

    @ViewBuilder private var conteudo: some View {
        if let u = modelo.uso {
            if let erro = u.erro {
                Text(tr("Não deu para ler os processos: \(erro)", "Could not read the processes: \(erro)")).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            } else {
                let maior = max(u.grupos.map(\.cpu).max() ?? 0, 1)
                let mostrados = Array(u.grupos.prefix(8))
                ForEach(mostrados) { g in linha(g, maior: maior) }
                if u.grupos.count > 8 {
                    Text(tr("mais \(u.grupos.count - 8) grupos", "\(u.grupos.count - 8) more groups")).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                }
            }
        } else {
            Text(tr("Medindo…", "Measuring…")).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
        }
    }

    private func linha(_ g: GrupoDeUso, maior: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(g.codigo.map { "\($0) · \(g.nome)" } ?? g.nome).font(.system(size: 12)).foregroundStyle(Paleta.texto)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(textoDePorcento(g.cpu)) · \(textoDeBytes(g.memoria))")
                    .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Paleta.preto)
                    Capsule().fill(Paleta.laranja).frame(width: max(2, geo.size.width * min(1, g.cpu / maior)))
                }
            }
            .frame(height: 4)
            if let t = trabalhos(g) {
                Text(t).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(2)
            }
        }
    }

    private func trabalhos(_ g: GrupoDeUso) -> String? {
        let lista = g.trabalhos.isEmpty ? (g.principal.map { [$0] } ?? []) : g.trabalhos
        guard !lista.isEmpty else { return nil }
        return lista.map { tr("\($0.tipo) há \(duracaoLegivel(TimeInterval($0.segundos)))", "\(tipoEmIngles($0.tipo)) \(duracaoLegivel(TimeInterval($0.segundos))) ago") }.joined(separator: " · ")
    }
}

/// O tipo de trabalho é dado do núcleo (comparado lá em português); aqui só se mostra em inglês.
private func tipoEmIngles(_ tipo: String) -> String {
    switch tipo {
    case "teste": "test"
    case "sessão do Claude": "Claude session"
    default: tipo
    }
}
