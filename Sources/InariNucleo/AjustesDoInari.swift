import Foundation

/// Ajustes do operador gravados entre aberturas. Chave ausente → padrão (versão antiga não zera tudo).
public struct AjustesDoInari: Codable, Sendable, Equatable {
    public var modo: ModoDaIlha = .normal
    public var tela: PreferenciaDeTela = .comNotch
    public var abrirSozinha = true
    public var fecharSozinha = true
    /// Ilha aberta fixa: não fecha ao clicar fora, no Esc nem com a lista vazia (INA-F70).
    public var fixarAberta = false
    public var som = true
    public var mostrarCota = true
    public var lembretes = ConfigDeLembretes()
    /// Cartão "troca sugerida" quando a conta em uso passa de `limiteDeTroca`% na maior cota (5 h ou semana).
    public var sugerirTroca = true
    public var limiteDeTroca = 85
    /// Avisos do GitHub lidos pelo `gh` do Mac.
    public var github = true
    /// Perguntas das sessões do Orca, lidas pelo `orca` do Mac (sem hook).
    public var orca = true
    /// Sessões do app do Claude e itens abertos do kit na aba Sessões; desligado, a aba mostra só o Orca (e as entregues).
    public var sessoesDoAppClaude = true
    /// Atalho global que abre e fecha a ilha.
    public var atalho: AtalhoDaIlha = .controleOpcaoI
    /// Ilha discreta sozinha quando a tela é gravada ou compartilhada (INA-F49).
    public var reuniaoAutomatica = true
    /// Mostra a música tocando na ilha e deixa a raposinha dançar (INA-F53).
    public var musica = true

    /// O pedido de permissão de Acessibilidade já apareceu uma vez.
    public var pediuAcessibilidade = false

    /// Manda "continue" às sessões do app paradas por cota quando ela volta (INA-F47).
    public var retomarPorCota = true

    /// Idioma da interface: o do macOS ou um fixo (INA-F64).
    public var idioma: PreferenciaDeIdioma = .automatico
    /// Lembrete raro de apoio na aba Ajustes (INA-F58).
    public var lembrarDeApoiar = true
    /// Quando o lembrete apareceu (ou começou a contar); `nil` antes disso.
    public var ultimoLembreteDeApoio: Date?

    /// CPU e memória do sistema na pílula fechada (INA-F73).
    public var usoNaBarra = false

    /// A raposinha numa janela própria, fora da ilha (INA-F80).
    public var raposinhaSolta = false
    /// Onde ela foi deixada; `nil` antes do primeiro arrasto.
    public var posicaoDaRaposinha: PontoNaTela?

    /// Notificação do sistema quando uma dona entrega, para ou pergunta (INA-F91).
    public var avisarDonas = true

    /// O guia de primeira abertura já foi mostrado (INA-F95).
    public var guiaVisto = false

    /// Cartões das reuniões do Calendário do Mac, 10 e 1 min antes. Ligar pede o acesso ao Calendário.
    public var reunioes = false
    /// Liga o modo reunião durante o evento (com `reunioes` ligado).
    public var reuniaoNoEvento = true
    /// Calendários (`calendarIdentifier`) que não avisam; vazio = todos avisam.
    public var calendariosIgnorados: [String] = []

    /// Cartão "Bom dia" na primeira abertura do dia.
    public var resumoDaManha = true
    /// Antes desta hora (São Paulo) o resumo espera.
    public var horaDoResumo = 6
    /// Minutos do Foco (um de `ResumoDoFoco.duracoes`).
    public var duracaoDoFoco = 25

    public static let limitesDeTroca = 60...95

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case modo, tela, abrirSozinha, fecharSozinha, fixarAberta, som, mostrarCota, lembretes, sugerirTroca, limiteDeTroca, github, orca, sessoesDoAppClaude, atalho, reuniaoAutomatica, musica, pediuAcessibilidade, retomarPorCota, idioma, lembrarDeApoiar, ultimoLembreteDeApoio, usoNaBarra, raposinhaSolta, posicaoDaRaposinha, avisarDonas, guiaVisto, reunioes, reuniaoNoEvento, calendariosIgnorados, resumoDaManha, horaDoResumo, duracaoDoFoco
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let p = AjustesDoInari()
        modo = try c.decodeIfPresent(ModoDaIlha.self, forKey: .modo) ?? p.modo
        tela = try c.decodeIfPresent(PreferenciaDeTela.self, forKey: .tela) ?? p.tela
        abrirSozinha = try c.decodeIfPresent(Bool.self, forKey: .abrirSozinha) ?? p.abrirSozinha
        fecharSozinha = try c.decodeIfPresent(Bool.self, forKey: .fecharSozinha) ?? p.fecharSozinha
        fixarAberta = try c.decodeIfPresent(Bool.self, forKey: .fixarAberta) ?? p.fixarAberta
        som = try c.decodeIfPresent(Bool.self, forKey: .som) ?? p.som
        mostrarCota = try c.decodeIfPresent(Bool.self, forKey: .mostrarCota) ?? p.mostrarCota
        lembretes = (try c.decodeIfPresent(ConfigDeLembretes.self, forKey: .lembretes) ?? p.lembretes).normalizada()
        sugerirTroca = try c.decodeIfPresent(Bool.self, forKey: .sugerirTroca) ?? p.sugerirTroca
        let limite = try c.decodeIfPresent(Int.self, forKey: .limiteDeTroca) ?? p.limiteDeTroca
        limiteDeTroca = min(max(limite, Self.limitesDeTroca.lowerBound), Self.limitesDeTroca.upperBound)
        github = try c.decodeIfPresent(Bool.self, forKey: .github) ?? p.github
        orca = try c.decodeIfPresent(Bool.self, forKey: .orca) ?? p.orca
        sessoesDoAppClaude = try c.decodeIfPresent(Bool.self, forKey: .sessoesDoAppClaude) ?? p.sessoesDoAppClaude
        atalho = (try? c.decodeIfPresent(AtalhoDaIlha.self, forKey: .atalho)) ?? p.atalho
        reuniaoAutomatica = try c.decodeIfPresent(Bool.self, forKey: .reuniaoAutomatica) ?? p.reuniaoAutomatica
        musica = try c.decodeIfPresent(Bool.self, forKey: .musica) ?? p.musica
        pediuAcessibilidade = try c.decodeIfPresent(Bool.self, forKey: .pediuAcessibilidade) ?? p.pediuAcessibilidade
        retomarPorCota = try c.decodeIfPresent(Bool.self, forKey: .retomarPorCota) ?? p.retomarPorCota
        idioma = (try? c.decodeIfPresent(PreferenciaDeIdioma.self, forKey: .idioma)) ?? p.idioma
        lembrarDeApoiar = try c.decodeIfPresent(Bool.self, forKey: .lembrarDeApoiar) ?? p.lembrarDeApoiar
        ultimoLembreteDeApoio = try c.decodeIfPresent(Date.self, forKey: .ultimoLembreteDeApoio)
        usoNaBarra = try c.decodeIfPresent(Bool.self, forKey: .usoNaBarra) ?? p.usoNaBarra
        raposinhaSolta = try c.decodeIfPresent(Bool.self, forKey: .raposinhaSolta) ?? p.raposinhaSolta
        posicaoDaRaposinha = try? c.decodeIfPresent(PontoNaTela.self, forKey: .posicaoDaRaposinha)
        avisarDonas = try c.decodeIfPresent(Bool.self, forKey: .avisarDonas) ?? p.avisarDonas
        guiaVisto = try c.decodeIfPresent(Bool.self, forKey: .guiaVisto) ?? p.guiaVisto
        reunioes = try c.decodeIfPresent(Bool.self, forKey: .reunioes) ?? p.reunioes
        reuniaoNoEvento = try c.decodeIfPresent(Bool.self, forKey: .reuniaoNoEvento) ?? p.reuniaoNoEvento
        calendariosIgnorados = try c.decodeIfPresent([String].self, forKey: .calendariosIgnorados) ?? p.calendariosIgnorados
        resumoDaManha = try c.decodeIfPresent(Bool.self, forKey: .resumoDaManha) ?? p.resumoDaManha
        horaDoResumo = min(max(try c.decodeIfPresent(Int.self, forKey: .horaDoResumo) ?? p.horaDoResumo, 0), 23)
        let foco = try c.decodeIfPresent(Int.self, forKey: .duracaoDoFoco) ?? p.duracaoDoFoco
        duracaoDoFoco = ResumoDoFoco.duracoes.contains(foco) ? foco : p.duracaoDoFoco
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(modo, forKey: .modo)
        try c.encode(tela, forKey: .tela)
        try c.encode(abrirSozinha, forKey: .abrirSozinha)
        try c.encode(fecharSozinha, forKey: .fecharSozinha)
        try c.encode(fixarAberta, forKey: .fixarAberta)
        try c.encode(som, forKey: .som)
        try c.encode(mostrarCota, forKey: .mostrarCota)
        try c.encode(lembretes, forKey: .lembretes)
        try c.encode(sugerirTroca, forKey: .sugerirTroca)
        try c.encode(limiteDeTroca, forKey: .limiteDeTroca)
        try c.encode(github, forKey: .github)
        try c.encode(orca, forKey: .orca)
        try c.encode(sessoesDoAppClaude, forKey: .sessoesDoAppClaude)
        try c.encode(atalho, forKey: .atalho)
        try c.encode(reuniaoAutomatica, forKey: .reuniaoAutomatica)
        try c.encode(musica, forKey: .musica)
        try c.encode(pediuAcessibilidade, forKey: .pediuAcessibilidade)
        try c.encode(retomarPorCota, forKey: .retomarPorCota)
        try c.encode(idioma, forKey: .idioma)
        try c.encode(lembrarDeApoiar, forKey: .lembrarDeApoiar)
        try c.encodeIfPresent(ultimoLembreteDeApoio, forKey: .ultimoLembreteDeApoio)
        try c.encode(usoNaBarra, forKey: .usoNaBarra)
        try c.encode(raposinhaSolta, forKey: .raposinhaSolta)
        try c.encodeIfPresent(posicaoDaRaposinha, forKey: .posicaoDaRaposinha)
        try c.encode(avisarDonas, forKey: .avisarDonas)
        try c.encode(guiaVisto, forKey: .guiaVisto)
        try c.encode(reunioes, forKey: .reunioes)
        try c.encode(reuniaoNoEvento, forKey: .reuniaoNoEvento)
        try c.encode(calendariosIgnorados, forKey: .calendariosIgnorados)
        try c.encode(resumoDaManha, forKey: .resumoDaManha)
        try c.encode(horaDoResumo, forKey: .horaDoResumo)
        try c.encode(duracaoDoFoco, forKey: .duracaoDoFoco)
    }
}
