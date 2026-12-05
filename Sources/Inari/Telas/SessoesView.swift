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
    static let doDia = formatador("HH:mm")
    static let deOutroDia = formatador("dd/MM HH:mm")

    private static func formatador(_ molde: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.timeZone = fusoDeSaoPaulo
        f.dateFormat = molde
        return f
    }
}

/// `HH:mm` no mesmo dia, `dd/MM HH:mm` em outro, sempre em São Paulo.
@MainActor private func horaLegivel(_ data: Date, agora: Date = Date()) -> String {
    let mesmoDia = FormatosDeHora.calendario.isDate(data, inSameDayAs: agora)
    return (mesmoDia ? FormatosDeHora.doDia : FormatosDeHora.deOutroDia).string(from: data)
}

private func textoDoPR(_ pr: Int?, _ estado: String?) -> String? {
    guard let pr else { return nil }
    let sufixo: String
    switch estado {
    case "MERGED": sufixo = " mergeado"
    case "OPEN": sufixo = " aberto"
    case "CLOSED": sufixo = " fechado"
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
        VStack(alignment: .leading, spacing: 4) {
            if let ausente = painel.ausente, ausente.ligado {
                let desde = ausente.desde.map { " · desde \(horaLegivel($0))" } ?? ""
                Text("Ausente ligado\(desde)").font(.system(size: 13, weight: .semibold)).foregroundStyle(Paleta.laranja)
            } else {
                Text("Ausente desligado").font(.system(size: 13)).foregroundStyle(Paleta.secundario)
            }
            Text("\(painel.emAndamento) em andamento · \(painel.entregues.count) entregues em 30 dias")
                .font(.system(size: 13)).foregroundStyle(Paleta.texto)
            if !painel.fresca {
                Text("Sem o status do app: abra uma sessão do Claude com a barra")
                    .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            }
        }
    }

    // MARK: - Sessões

    private func grupoView(_ grupo: GrupoDeSessoes) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(grupo.sigla).font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
            ForEach(grupo.sessoes) { cartao in cartaoDeSessao(cartao) }
            if !grupo.fila.isEmpty { fila(grupo) }
            ForEach(grupo.outras, id: \.id) { s in
                HStack(spacing: 8) {
                    Text(s.titulo).font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(s.rodando ? "rodando agora" : atividade(s.ultimaAtividade) ?? "")
                        .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                }
                .padding(.horizontal, 12)
            }
        }
    }

    private func atividade(_ data: Date?) -> String? {
        data.map { "há \(duracaoLegivel(Date().timeIntervalSince($0)))" }
    }

    private func fila(_ grupo: GrupoDeSessoes) -> some View {
        let id = "fila:\(grupo.id)"
        return VStack(alignment: .leading, spacing: 4) {
            Button { if filasAbertas.contains(id) { filasAbertas.remove(id) } else { filasAbertas.insert(id) } } label: {
                HStack(spacing: 6) {
                    Image(systemName: filasAbertas.contains(id) ? "chevron.down" : "chevron.right").font(.system(size: 10))
                    Text("Na fila · sem dona (\(grupo.fila.count))").font(.system(size: 12))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Paleta.secundario)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if filasAbertas.contains(id) {
                ForEach(grupo.fila) { i in
                    Text("\(i.rotulo) · \(i.titulo)").font(.system(size: 12)).foregroundStyle(Paleta.texto)
                        .lineLimit(2).padding(.leading, 16)
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func cartaoDeSessao(_ c: CartaoDeSessao) -> some View {
        let aberto = abertos.contains(c.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button { alternar(c.id) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(c.item.rotulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto).lineLimit(1)
                        Text(c.item.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                            .lineLimit(2).truncationMode(.tail)
                        Spacer(minLength: 0)
                        Text(c.estado.rotulo).font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(c.estado == .esperando || c.estado == .parada ? Paleta.laranja : Paleta.secundario)
                    }
                    esteiraView(c.esteira)
                    if let p = c.perguntas.first {
                        Text("Esperando você em \(p.rotulo)").font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Paleta.laranja)
                    }
                    if let motivo = c.motivo {
                        Text(motivo).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    let partes = [textoDoPR(c.pr, c.prEstado), c.rodando ? "rodando agora" : atividade(c.ultimaAtividade)]
                        .compactMap { $0 }
                    if !partes.isEmpty {
                        Text(partes.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(aberto ? "Recolhe o detalhe" : "Mostra o detalhe")
            if aberto { detalhe(c) }
            if let link = c.link {
                Button("Abrir sessão") { modelo.abrirSessao(link) }
                    .buttonStyle(BotaoContorno(altura: medidas.botao))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private func esteiraView(_ etapas: [EtapaNaEsteira]) -> some View {
        HStack(spacing: 8) {
            ForEach(etapas, id: \.nome) { e in
                HStack(spacing: 3) {
                    Image(systemName: icone(e.passo)).font(.system(size: 9))
                    Text(e.nome).font(.system(size: 11))
                }
                .foregroundStyle(e.passo == .agora ? Paleta.laranja : Paleta.secundario)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(rotuloDoPasso(e.passo)): \(e.nome)")
            }
        }
    }

    private func icone(_ p: PassoNaEsteira) -> String {
        switch p {
        case .feito: "checkmark"
        case .agora: "circle.fill"
        case .falta: "circle"
        }
    }

    private func rotuloDoPasso(_ p: PassoNaEsteira) -> String {
        switch p {
        case .feito: "feito"
        case .agora: "em andamento"
        case .falta: "falta"
        }
    }

    private func detalhe(_ c: CartaoDeSessao) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let a = c.item.andamento {
                if let feito = a.feito, !feito.isEmpty { bloco("Feito", feito) }
                if let falta = a.falta, !falta.isEmpty { bloco("Falta", falta) }
            }
            if c.tempos.semRegistro {
                Text("Sem registro de etapas").font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            } else {
                let porEtapa = c.tempos.etapas.map { "\($0.etapa) \(duracaoLegivel($0.segundos))" }.joined(separator: " · ")
                bloco("Tempo por etapa", porEtapa)
            }
            if let total = c.tempos.total { bloco("Total", duracaoLegivel(total)) }
            if let custo = c.custo { bloco("Custo", textoDoCusto(custo)) }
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
        return VStack(alignment: .leading, spacing: 6) {
            Text("Entregues").font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
            ForEach(visiveis) { i in cartaoDeEntrega(i) }
            if faltam > 0 {
                // Em blocos: são mais de mil entregues em 30 dias, e o VStack monta todas de uma vez.
                Button("Ver mais (\(faltam))") { entreguesVisiveis += Self.blocoDeEntregues }
                    .buttonStyle(BotaoContorno(altura: medidas.botao))
            }
        }
    }

    private func cartaoDeEntrega(_ i: ItemDoKit) -> some View {
        let id = "entrega:\(i.id)"
        let aberto = abertos.contains(id)
        return Button { alternar(id) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(i.rotulo).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto).lineLimit(1)
                    Text(i.titulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(2)
                    Spacer(minLength: 0)
                }
                if let e = i.entrega {
                    Text(e.desfecho).font(.system(size: 13)).foregroundStyle(Paleta.texto)
                        .fixedSize(horizontal: false, vertical: true)
                    let partes = [(e.em ?? i.atualizadoEm).map { horaLegivel($0) }, textoDoPR(i.pr, nil)].compactMap { $0 }
                    if !partes.isEmpty {
                        Text(partes.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                    }
                    if aberto {
                        if let r = e.resultado, !r.isEmpty { bloco("Resultado", r) }
                        if let m = e.medido, !m.isEmpty { bloco("Medido", m) }
                        if let n = e.naoMedido, !n.isEmpty { bloco("Não medido", n) }
                        if !e.proximos.isEmpty { bloco("Próximos", e.proximos.map { "· \($0)" }.joined(separator: "\n")) }
                        if let c = modelo.custo(de: i.id) { bloco("Custo", textoDoCusto(c)) }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(aberto ? "Recolhe o detalhe" : "Mostra o detalhe")
    }
}

// MARK: - Uso do computador

private struct UsoDoComputadorView: View {
    let modelo: ModeloDeSessoes

    private var rotuloFechado: String {
        guard let u = modelo.uso, u.erro == nil else { return "Uso do computador" }
        return "Uso do computador · CPU \(textoDePorcento(u.cpu)) · memória \(textoDeBytes(u.memoria)) de \(textoDeBytes(u.memoriaTotal))"
    }

    var body: some View {
        @Bindable var modelo = modelo
        VStack(alignment: .leading, spacing: 8) {
            Button { modelo.usoAberto.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: modelo.usoAberto ? "chevron.down" : "chevron.right").font(.system(size: 10))
                    Text(rotuloFechado).font(.system(size: 12, weight: .semibold)).lineLimit(2)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Paleta.secundario)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(modelo.usoAberto ? "Recolhe o uso" : "Mostra o uso")
            if modelo.usoAberto { conteudo }
        }
        .padding(.horizontal, 12)
    }

    @ViewBuilder private var conteudo: some View {
        if let u = modelo.uso {
            if let erro = u.erro {
                Text("Não deu para ler os processos: \(erro)").font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            } else {
                let maior = max(u.grupos.map(\.cpu).max() ?? 0, 1)
                let mostrados = Array(u.grupos.prefix(8))
                ForEach(mostrados) { g in linha(g, maior: maior) }
                if u.grupos.count > 8 {
                    Text("mais \(u.grupos.count - 8) grupos").font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                }
            }
        } else {
            Text("Medindo…").font(.system(size: 12)).foregroundStyle(Paleta.secundario)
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
        return lista.map { "\($0.tipo) há \(duracaoLegivel(TimeInterval($0.segundos)))" }.joined(separator: " · ")
    }
}
