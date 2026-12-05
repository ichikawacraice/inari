import Foundation

/// Só leituras dos últimos 30 min entram na reta.
let janelaDoRitmo: TimeInterval = 30 * 60
/// Menos leituras ou menos tempo entre a primeira e a última que isso: não prevê.
let leiturasMinimas = 4
let espacoMinimo: TimeInterval = 10 * 60
/// % por minuto; abaixo disso a conta está parada ou caindo.
let ritmoMinimo = 0.05
/// R² da reta abaixo disso = ritmo instável.
let ajusteMinimo = 0.8
/// Última leitura mais velha que isso em relação a `agora`: não prevê.
let leituraVelha: TimeInterval = 10 * 60
let antecedenciaDoAviso: TimeInterval = 20 * 60
/// Novo aviso na mesma janela só se a previsão adiantar ao menos isso em relação à do último aviso.
let adiantamentoParaRepetir: TimeInterval = 15 * 60
/// `renovaEm` que mudou menos que isso é a mesma janela (a API varia segundos).
let toleranciaDaJanela: TimeInterval = 10 * 60

/// Uma leitura do uso da janela de 5 h.
public struct LeituraDeUso: Sendable, Equatable {
    public var em: Date
    public var uso: Double
    public var renovaEm: Date?

    public init(em: Date, uso: Double, renovaEm: Date?) {
        self.em = em
        self.uso = uso
        self.renovaEm = renovaEm
    }
}

/// Quando a cota de 5 h acaba no ritmo atual, e quando a janela renova.
public struct PrevisaoDeFim: Sendable, Equatable {
    public var acabaEm: Date
    public var renovaEm: Date

    public init(acabaEm: Date, renovaEm: Date) {
        self.acabaEm = acabaEm
        self.renovaEm = renovaEm
    }
}

/// Reta por mínimos quadrados nas leituras dos últimos 30 min; `nil` quando não dá para confiar nela.
public func preverFim(_ leituras: [LeituraDeUso], agora: Date) -> PrevisaoDeFim? {
    let recentes = leituras.filter { $0.em >= agora.addingTimeInterval(-janelaDoRitmo) }.sorted { $0.em < $1.em }
    guard recentes.count >= leiturasMinimas, let primeira = recentes.first, let ultima = recentes.last else {
        return nil
    }
    guard ultima.em.timeIntervalSince(primeira.em) >= espacoMinimo,
        agora.timeIntervalSince(ultima.em) <= leituraVelha,
        let renovaEm = ultima.renovaEm, ultima.uso < 100
    else { return nil }

    let xs = recentes.map { $0.em.timeIntervalSince(primeira.em) / 60 }
    let ys = recentes.map(\.uso)
    let n = Double(recentes.count)
    let mediaX = xs.reduce(0, +) / n
    let mediaY = ys.reduce(0, +) / n
    var sxx = 0.0, syy = 0.0, sxy = 0.0
    for (x, y) in zip(xs, ys) {
        sxx += (x - mediaX) * (x - mediaX)
        syy += (y - mediaY) * (y - mediaY)
        sxy += (x - mediaX) * (y - mediaY)
    }
    guard sxx > 0, syy > 0 else { return nil }
    let ritmo = sxy / sxx
    let ajuste = (sxy * sxy) / (sxx * syy)
    guard ritmo >= ritmoMinimo, ajuste >= ajusteMinimo else { return nil }

    let acabaEm = ultima.em.addingTimeInterval((100 - ultima.uso) / ritmo * 60)
    guard acabaEm < renovaEm else { return nil }
    return PrevisaoDeFim(acabaEm: acabaEm, renovaEm: renovaEm)
}

/// As leituras recentes de cada conta, só em memória.
public struct HistoricoDeUso: Sendable {
    private var porConta: [String: [LeituraDeUso]] = [:]

    public init() {}

    public mutating func registrar(conta: String, _ l: LeituraDeUso) {
        var serie = porConta[conta] ?? []
        if let ultima = serie.last {
            if l.em == ultima.em { return }
            let renovou: Bool
            if let a = l.renovaEm, let b = ultima.renovaEm {
                renovou = abs(a.timeIntervalSince(b)) >= toleranciaDaJanela
            } else {
                renovou = false
            }
            if l.uso < ultima.uso - 1 || renovou { serie = [] }
        }
        serie.append(l)
        serie.removeAll { $0.em < l.em.addingTimeInterval(-janelaDoRitmo) }
        porConta[conta] = serie
    }

    public func leituras(conta: String) -> [LeituraDeUso] {
        porConta[conta] ?? []
    }

    public mutating func substituir(conta: String, por leituras: [LeituraDeUso]) {
        porConta[conta] = leituras
    }
}

/// Avisa uma vez por janela, quando o fim está a 20 min ou menos; de novo só se a previsão adiantar 15 min.
public struct VigiaDePrevisao: Sendable {
    private var ultimoAviso: [String: PrevisaoDeFim] = [:]

    public init() {}

    public mutating func avaliar(conta: String, previsao: PrevisaoDeFim?, agora: Date) -> PrevisaoDeFim? {
        guard let previsao, previsao.acabaEm.timeIntervalSince(agora) <= antecedenciaDoAviso else { return nil }
        if let anterior = ultimoAviso[conta],
            abs(anterior.renovaEm.timeIntervalSince(previsao.renovaEm)) < toleranciaDaJanela,
            previsao.acabaEm > anterior.acabaEm.addingTimeInterval(-adiantamentoParaRepetir)
        {
            return nil
        }
        ultimoAviso[conta] = previsao
        return previsao
    }
}

func horaCurta(_ data: Date, fuso: TimeZone) -> String {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fuso
    let h = c.dateComponents([.hour, .minute], from: data)
    return String(format: "%02d:%02d", h.hour ?? 0, h.minute ?? 0)
}

/// `acaba ~21:40 no ritmo atual`.
public func textoDaPrevisaoNaLinha(_ p: PrevisaoDeFim, fuso: TimeZone = .current) -> String {
    let hora = horaCurta(p.acabaEm, fuso: fuso)
    return tr("acaba ~\(hora) no ritmo atual", "runs out ~\(hora) at the current pace")
}

/// `"60,64,68"`: um valor por minuto terminando em `agora`, renovação em +90 min; texto torto → `nil`.
public func serieForcada(_ texto: String, agora: Date) -> [LeituraDeUso]? {
    let usos = texto.split(separator: ",", omittingEmptySubsequences: false).map {
        Double($0.trimmingCharacters(in: .whitespaces))
    }
    guard !usos.isEmpty, !usos.contains(where: { $0 == nil }) else { return nil }
    return usos.enumerated().map { i, uso in
        LeituraDeUso(
            em: agora.addingTimeInterval(-Double(usos.count - 1 - i) * 60), uso: uso ?? 0,
            renovaEm: agora.addingTimeInterval(90 * 60))
    }
}

/// O cartão de troca disparado pela previsão: a conta ativa do produto e o destino com mais folga.
public func sugestaoPorPrevisao(
    _ linhas: [LinhaDeConta], previsao: PrevisaoDeFim, produto: Produto
) -> SugestaoDeTroca? {
    let doProduto = linhas.filter { $0.produto == produto }
    guard let ativa = doProduto.first(where: \.ativa) else { return nil }
    let uso = ativa.usoCincoHoras ?? 0 // o texto com previsão não mostra o uso
    let destino = contaComMaisFolga(doProduto)
    let maiorDestino = destino?.maiorCota
    return SugestaoDeTroca(
        contaEmUso: ativa.id, nomeEmUso: ativa.nome, uso: uso, janela: "5 h",
        destino: destino?.id, nomeDestino: destino?.nome, usoDestino: maiorDestino?.uso,
        janelaDestino: maiorDestino?.rotulo, produto: produto, previsao: previsao)
}
