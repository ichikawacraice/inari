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
    private static var porIdioma: [Idioma: DateFormatter] = [:]

    /// O formatador de hora do idioma atual, criado uma vez por idioma.
    static var hora: DateFormatter {
        let idioma = IdiomaDoApp.atual.idioma
        if let feito = porIdioma[idioma] { return feito }
        let feito = formatador("HH:mm", idioma)
        porIdioma[idioma] = feito
        return feito
    }

    private static func formatador(_ molde: String, _ idioma: Idioma) -> DateFormatter {
        let f = DateFormatter()
        f.locale = idioma.locale
        f.timeZone = fusoDeSaoPaulo
        f.dateFormat = molde
        return f
    }
}

/// `HH:mm` no mesmo dia; em outro, dia/mês na ordem do idioma (`06/01 09:05`, `01/06 09:05`), sempre em São Paulo.
@MainActor private func horaLegivel(_ data: Date, agora: Date = Date()) -> String {
    let mesmoDia = FormatosDeHora.calendario.isDate(data, inSameDayAs: agora)
    let hora = FormatosDeHora.hora.string(from: data)
    if mesmoDia { return hora }
    return "\(diaEMes(data, fuso: fusoDeSaoPaulo)) \(hora)"
}

private func textoDoPR(_ pr: Int?, _ estado: String?) -> String? {
    guard let pr else { return nil }
    let sufixo: String
    switch estado {
    case "MERGED": sufixo = tr(" mesclado", " merged")
    case "OPEN": sufixo = tr(" aberto", " open")
    case "CLOSED": sufixo = tr(" fechado", " closed")
    default: sufixo = ""
    }
    return "PR #\(pr)\(sufixo)"
}

/// Aba Sessões da ilha: ativas por projeto, a fila sem dona de todos os projetos e entregues.
struct SessoesView: View {
    let modelo: ModeloDeSessoes
    let orca: ModeloDoOrca
    /// Desliga o ajuste `sessoesDoAppClaude`: a aba deixa de mostrar as sessões do app do Claude.
    let aoLimparAppClaude: () -> Void
    let modo: ModoDaIlha
    /// A ilha fechada não desmonta a coluna (só some na opacidade): a coleta do uso segue este valor.
    let aberta: Bool

    @State private var abertos: Set<String> = []
    @State private var entreguesVisiveis = SessoesView.blocoDeEntregues
    @State private var pedidoAtendido = 0

    private static let blocoDeEntregues = 10

    /// Itens do kit em andamento (se a aba os mostra) mais as sessões do Orca que não terminaram.
    static func emAndamento(_ sessoes: ModeloDeSessoes, _ orca: ModeloDoOrca) -> Int {
        (sessoes.comAppClaude ? sessoes.painel.emAndamento : 0)
            + orca.grupos.reduce(0) { $0 + $1.agentes.filter { $0.state != "done" }.count }
    }
    /// Id da seção Entregues: a ilha rola até ela no clique de uma notificação de entrega (INA-F91).
    static let idDasEntregues = "secao-entregues"
    private var painel: PainelDeSessoes { modelo.painel }
    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }

    /// Abre Entregues uma vez por clique numa notificação de entrega, mesmo se a aba montar depois do pedido.
    private func atenderPedidoDeEntregues() {
        guard modelo.pedidosDeEntregues > pedidoAtendido else { return }
        pedidoAtendido = modelo.pedidosDeEntregues
        abertos.insert("entregues")
    }

    private func alternar(_ id: String) {
        if abertos.contains(id) { abertos.remove(id) } else { abertos.insert(id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            topo
            if !orca.grupos.isEmpty { ForEach(orca.grupos) { grupoDoOrca($0) } }
            if modelo.comAppClaude {
                ativas
                if !painel.fila.isEmpty { fila }
            } else if orca.grupos.isEmpty {
                semSessao
            }
            if !painel.entregues.isEmpty { entregues.id(Self.idDasEntregues) }
        }
        .onChange(of: modelo.pedidosDeEntregues) { atenderPedidoDeEntregues() }
        .onAppear { atenderPedidoDeEntregues() }
    }

    // MARK: - Topo

    private var topo: some View {
        let hoje = entreguesHoje(painel.entregues, agora: Date(), calendario: FormatosDeHora.calendario)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                // O modo ausente é do kit: sem `ausente.json`, o chip não aparece.
                if let ausente = painel.ausente {
                    if ausente.ligado {
                        let desde = ausente.desde.map { tr(" · desde \(horaLegivel($0))", " · since \(horaLegivel($0))") } ?? ""
                        chip(tr("Ausente ligado\(desde)", "Away mode on\(desde)"), cor: Paleta.laranja)
                    } else {
                        chip(tr("Ausente desligado", "Away mode off"))
                    }
                }
                let rodando = Self.emAndamento(modelo, orca)
                chip(tr("\(rodando) em andamento", "\(rodando) running"))
                chip(tr("\(hoje) entregues hoje", "\(hoje) delivered today"), ponto: Paleta.salvia)
                Spacer(minLength: 0)
            }
            if modelo.comAppClaude, !painel.grupos.isEmpty || !painel.fila.isEmpty {
                HStack(spacing: 8) {
                    if !painel.fresca {
                        Text(tr("Sem o status do app: abra uma sessão do Claude com a barra", "No app status: open a Claude session with the bar"))
                            .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                    Spacer(minLength: 0)
                    Button(tr("Mostrar só o Orca", "Show only Orca"), action: aoLimparAppClaude)
                        .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(Paleta.laranjaClaro)
                        .help(tr(
                            "Some com as sessões do app do Claude e os itens abertos do kit. Para voltar: Ajustes → Conexões.",
                            "Hides Claude app sessions and open kit items. To bring them back: Settings → Connections."))
                }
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

    private var semSessao: some View {
        Text(tr("Nenhuma sessão ativa", "No active sessions"))
            .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            .padding(.horizontal, 12)
    }

    // MARK: - Orca

    /// Um projeto do Orca: as sessões dele, com o estado; clicar abre o workspace no Orca.
    private func grupoDoOrca(_ grupo: GrupoDoOrca) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(grupo.projeto) · Orca · \(grupo.agentes.count)")
                .font(.system(size: 11, weight: .semibold)).textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Paleta.secundario)
            VStack(spacing: 0) {
                ForEach(Array(grupo.agentes.enumerated()), id: \.element.orcaSessionId) { indice, a in
                    if indice > 0 { divisor }
                    linhaDoOrca(a)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func linhaDoOrca(_ a: AgenteDoOrca) -> some View {
        let (rotulo, cor): (String, Color) = a.esperaNoOrca
            ? (tr("esperando você", "waiting for you"), Paleta.laranja)
            : a.state == "working" ? (tr("trabalhando", "working"), Paleta.salvia)
            : (atividade(a.atualizadoEm) ?? "", Paleta.contorno)
        return Button { Task { await orca.abrir(worktree: a.worktreeId) } } label: {
            HStack(spacing: 8) {
                Circle().fill(cor).frame(width: 6, height: 6)
                Text(a.title?.isEmpty == false ? a.title! : (a.agent ?? "Orca"))
                    .font(.system(size: 12)).foregroundStyle(Paleta.texto)
                    .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                Spacer(minLength: 0)
                Text(rotulo).font(.system(size: 11)).foregroundStyle(a.esperaNoOrca ? Paleta.laranja : Paleta.secundario)
                    .lineLimit(1).fixedSize()
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(tr("Abre a sessão no Orca", "Opens the session in Orca"))
    }

    // MARK: - Ativas

    @ViewBuilder private var ativas: some View {
        if painel.grupos.isEmpty && orca.grupos.isEmpty {
            semSessao
        } else {
            ForEach(painel.grupos) { grupo in grupoView(grupo) }
        }
    }

    /// Um projeto: cabeçalho com o nome da pasta e um cartão com as sessões do kit e, depois, as outras.
    private func grupoView(_ grupo: GrupoDeSessoes) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(grupo.projeto) · \(grupo.sessoes.count + grupo.outras.count)")
                .font(.system(size: 11, weight: .semibold)).textCase(.uppercase).tracking(0.8)
                .foregroundStyle(Paleta.secundario)
            VStack(spacing: 0) {
                ForEach(Array(grupo.sessoes.enumerated()), id: \.element.id) { indice, c in
                    if indice > 0 { divisor }
                    linhaDeSessao(c)
                }
                ForEach(Array(grupo.outras.enumerated()), id: \.element.id) { indice, s in
                    if indice > 0 || !grupo.sessoes.isEmpty { divisor }
                    linhaDeOutra(s)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var divisor: some View { Rectangle().fill(Paleta.trilho).frame(height: 1) }

    private func atividade(_ data: Date?) -> String? {
        data.map { tr("há \(duracaoLegivel(Date().timeIntervalSince($0)))", "\(duracaoLegivel(Date().timeIntervalSince($0))) ago") }
    }

    /// Sessão sem item do kit: título e atividade; aberta, o PR e o botão para abrir.
    private func linhaDeOutra(_ s: SessaoDoApp) -> some View {
        let id = "outra:\(s.id)"
        let aberto = abertos.contains(id)
        return VStack(alignment: .leading, spacing: 8) {
            Button { alternar(id) } label: {
                HStack(spacing: 8) {
                    Text(s.titulo).font(.system(size: 12)).foregroundStyle(Paleta.texto)
                        .lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                    Spacer(minLength: 0)
                    Text(s.rodando ? tr("agora", "now") : atividade(s.ultimaAtividade) ?? "")
                        .font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).fixedSize()
                }
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberto ? tr("Recolhe o detalhe", "Collapses the detail") : tr("Mostra o detalhe", "Shows the detail"))
            if aberto {
                VStack(alignment: .leading, spacing: 8) {
                    if let pr = textoDoPR(s.pr, s.prEstado) {
                        Text(pr).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                    if let link = s.link {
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

    // MARK: - Na fila sem dona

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

    /// Itens sem dona de todos os projetos numa lista só, com o projeto de cada um à direita.
    private var fila: some View {
        let itens = painel.fila
        let aberta = abertos.contains("fila")
        return VStack(alignment: .leading, spacing: 2) {
            linhaRecolhida(tr("Na fila sem dona · \(itens.count)", "Queued, unassigned · \(itens.count)"), aberta: aberta) {
                alternar("fila")
            }
            if aberta {
                ForEach(itens) { i in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i.rotulo) · \(i.titulo)").font(.system(size: 12)).foregroundStyle(Paleta.texto)
                            .lineLimit(2).layoutPriority(-1)
                        Spacer(minLength: 0)
                        Text(i.projeto).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(1).fixedSize()
                    }
                    .padding(.horizontal, 12).padding(.leading, 16)
                }
            }
        }
    }

    // MARK: - Linha de sessão do kit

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
        .accessibilityLabel(etapas.first(where: { $0.passo == .agora }).map {
            tr("etapa atual: \($0.nome)", "current stage: \($0.nome)")
        } ?? tr("sem etapa", "no stage"))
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
                .frame(minHeight: 24)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberta ? tr("Recolhe a lista", "Collapses the list") : tr("Mostra a lista", "Shows the list"))
            if aberta {
                VStack(spacing: 0) {
                    ForEach(Array(visiveis.enumerated()), id: \.element.id) { indice, i in
                        if indice > 0 { divisor }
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
