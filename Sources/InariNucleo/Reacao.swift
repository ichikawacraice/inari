import Foundation

public enum Reacao: String, Sendable, CaseIterable {
    case repouso, piscada, comemoracao, ouvindo, triste, falando, carinho, resmungo, beberAgua, alongar
    case inclinarCabeca, olharDeLado, olharPraCima
    case acenarOi, comemorarComTrofeu, brava
    // Lote 3 (INA-F24): poses do kit v1.4, cada uma na sua hora (ver `HumorDaRaposinha`).
    case digitando, ampulheta, dormindo, avisando, respondeu, impaciente, assustada, surpresa
    case acenarTchau, cansada, resmungoFalando, escondendo, trocarChapeu, lendoNotinha
    case bocejo, cocarOrelha, farejar, espiar, pensar, ouvirMusica, acordar
    case digitarSozinha
    /// Cenas de aba (INA-F71): o laço do kit tocado só por `duracaoDaCenaDeAba`, para voltar à base.
    case cenaOuvindo, cenaDigitando, cenaAmpulheta
    /// Base enquanto toca música (INA-F53): de fone, repete a dancinha com notas a cada volta.
    case dancarComMusica
    // Arte v1.5 (INA-F38): poses novas dos roteiros.
    case trocarAcessorio, pulinho, abracarCoracao, admirar, dancinha, espreguicar
    // Arte v1.7 (INA-F85): expressões e comportamentos.
    case felizEmRepouso, corada, apaixonada, convencida, linguaDeFora, risada
    case emocionada, confusa, assobiando, pescandoDeSono, tomandoCafe, tomandoSorvete
    case comendoCupNoodles, disfarce, tomandoBubbleTea, comendoOnigiri, soprandoBolhas, lendoUmLivro
    case regandoPlantinha, tirandoSelfie, comendoPipoca, fazendoBolaDeChiclete, investigando, tocandoUkulele
    case espirro, mandandoBeijo
    // Arte v1.8 (INA-F92): eventos do app, arrasto e sono à noite.
    case prMergeado, testesFalharam, cotaAcabando, cotaAcabou, cotaRenovou, perguntaNova, perguntaRespondida
    case sessaoTravada, shh, entregandoPresente, sendoArrastada, pousando, boaNoite
    /// Batida de olhar, vista ou pausa de um roteiro (INA-F38): a tela mostra `HumorDaRaposinha.cena`.
    case cena

    /// Cenas que o palco toca ao trocar de aba (INA-F71); cada uma termina sozinha e volta à base.
    public static let cenasDeAba: [Reacao] = [.cenaOuvindo, .pensar, .cenaDigitando, .cenaAmpulheta, .lendoNotinha]

    /// Gestos que um clique sorteia (ver `HumorDaRaposinha.clique`).
    public static let gestosDeCarinho: [Reacao] = [.abracarCoracao, .carinho, .comemoracao, .acenarOi, .comemorarComTrofeu]

    /// Peso do abraço no coração no sorteio do clique; os outros gestos pesam 1.
    public static let pesoDoAbracoNoClique = 3

    private var nomeBase: String {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca, .cena: "00-repouso"
        case .piscada: "01-piscada"
        case .comemoracao, .comemorarComTrofeu: "02-comemoracao"
        case .ouvindo: "03-ouvindo"
        case .triste: "04-triste"
        case .falando: "05-falando"
        case .carinho, .acenarOi: "06-carinho"
        case .resmungo, .brava: "07-resmungo"
        case .beberAgua: "09-beber-agua"
        case .alongar: "10-levantar-e-alongar"
        case .avisando, .respondeu: "05-falando"
        case .digitando, .ampulheta, .dormindo, .impaciente, .assustada, .surpresa, .acenarTchau, .cansada,
             .resmungoFalando, .escondendo, .trocarChapeu, .lendoNotinha, .bocejo, .cocarOrelha, .farejar,
             .espiar, .pensar, .ouvirMusica, .acordar, .digitarSozinha,
             .trocarAcessorio, .pulinho, .abracarCoracao, .admirar, .dancinha, .espreguicar, .dancarComMusica,
             .cenaOuvindo, .cenaDigitando, .cenaAmpulheta,
             .felizEmRepouso, .corada, .apaixonada, .convencida, .linguaDeFora, .risada,
             .emocionada, .confusa, .assobiando, .pescandoDeSono, .tomandoCafe, .tomandoSorvete,
             .comendoCupNoodles, .disfarce, .tomandoBubbleTea, .comendoOnigiri, .soprandoBolhas, .lendoUmLivro,
             .regandoPlantinha, .tirandoSelfie, .comendoPipoca, .fazendoBolaDeChiclete, .investigando, .tocandoUkulele,
             .espirro, .mandandoBeijo,
             .prMergeado, .testesFalharam, .cotaAcabando, .cotaAcabou, .cotaRenovou, .perguntaNova,
             .perguntaRespondida, .sessaoTravada, .shh, .entregandoPresente, .sendoArrastada, .pousando, .boaNoite:
            "00-repouso"
        }
    }

    /// Sequência do kit que a reação toca (pasta em `Recursos/raposinha/kit/`).
    private var sequenciaDoKit: String? {
        switch self {
        case .ouvindo, .cenaOuvindo: "ouvindo"
        case .carinho: "carinho"
        case .resmungo, .brava: "resmungo"
        case .comemoracao: "comemoracao"
        case .acenarOi: "acenando-oi"
        case .comemorarComTrofeu: "comemorando-com-trofeu"
        case .triste: "triste"
        case .beberAgua: "bebendo-agua"
        case .alongar: "levantando-e-alongando"
        case .digitando, .digitarSozinha, .cenaDigitando: "digitando"
        case .ampulheta, .cenaAmpulheta: "segurando-a-ampulheta"
        case .dormindo: "dormindo"
        case .impaciente: "impaciente-tamborilando"
        case .assustada: "assustada"
        case .surpresa: "surpresa"
        case .acenarTchau: "acenando-tchau"
        case .cansada: "cansada-suando"
        case .resmungoFalando: "resmungo-falando"
        case .escondendo: "escondendo"
        case .trocarChapeu: "trocando-de-chapeu"
        case .lendoNotinha: "lendo-a-notinha"
        case .bocejo: "bocejo"
        case .cocarOrelha: "cocando-a-orelha"
        case .farejar: "farejando"
        case .espiar: "espiando"
        case .pensar: "pensando"
        // O laço `ouvindo-musica` já traz o fone desenhado (INA-F92).
        case .ouvirMusica, .dancarComMusica: "ouvindo-musica"
        case .acordar: "cochilando-e-acordando"
        case .trocarAcessorio: "trocando-de-acessorio"
        case .pulinho: "pulinho"
        case .abracarCoracao: "abracando-coracao"
        case .admirar: "admirando"
        case .dancinha: "dancinha"
        case .espreguicar: "espreguicando"
        case .felizEmRepouso: "feliz-em-repouso"
        case .corada: "corada"
        case .apaixonada: "apaixonada"
        case .convencida: "convencida"
        case .linguaDeFora: "lingua-de-fora"
        case .risada: "risada"
        case .emocionada: "emocionada"
        case .confusa: "confusa"
        case .assobiando: "assobiando"
        case .pescandoDeSono: "pescando-de-sono"
        case .tomandoCafe: "tomando-cafe"
        case .tomandoSorvete: "tomando-sorvete"
        case .comendoCupNoodles: "comendo-cup-noodles"
        case .disfarce: "disfarce"
        case .tomandoBubbleTea: "tomando-bubble-tea"
        case .comendoOnigiri: "comendo-onigiri"
        case .soprandoBolhas: "soprando-bolhas"
        case .lendoUmLivro: "lendo-um-livro"
        case .regandoPlantinha: "regando-plantinha"
        case .tirandoSelfie: "tirando-selfie"
        case .comendoPipoca: "comendo-pipoca"
        case .fazendoBolaDeChiclete: "fazendo-bola-de-chiclete"
        case .investigando: "investigando"
        case .tocandoUkulele: "tocando-ukulele"
        case .espirro: "espirro"
        case .mandandoBeijo: "mandando-beijo"
        // Arte v1.8 (INA-F92)
        case .prMergeado: "pr-mergeado"
        case .testesFalharam: "testes-falharam"
        case .cotaAcabando: "cota-acabando"
        case .cotaAcabou: "cota-acabou"
        case .cotaRenovou: "cota-renovou"
        case .perguntaNova: "pergunta-nova"
        case .perguntaRespondida: "pergunta-respondida"
        case .sessaoTravada: "sessao-travada"
        case .shh: "shh"
        case .entregandoPresente: "entregando-presente"
        case .sendoArrastada: "sendo-arrastada"
        case .pousando: "pousando"
        case .boaNoite: "boa-noite"
        default: nil
        }
    }

    /// Sequências do kit que já trazem uma peça desenhada, por encaixe (INA-F83): o laço `ouvindo` tem o fone fininho
    /// antigo na cabeça. A tela não compõe peça desses encaixes por cima, para nunca mostrar duas.
    private static let encaixesDesenhadosNoKit: [String: Set<Encaixe>] = [
        "ouvindo": [.ouvidos], "ouvindo-musica": [.ouvidos], "boa-noite": [.topo],
    ]

    /// Encaixes que a arte desta reação já desenha (ver `encaixesDesenhadosNoKit`).
    public var encaixesDesenhados: Set<Encaixe> {
        sequenciaDoKit.flatMap { Self.encaixesDesenhadosNoKit[$0] } ?? []
    }

    /// Duração da fala antiga (10 s); a fala nova repete ciclos de 600 ms até perto disso.
    public static let duracaoDaFalaAntiga: TimeInterval = 10

    /// Fala curta de aviso (2 s) e de resposta (3 s).
    public static let duracaoDaFalaDeAviso: TimeInterval = 2
    public static let duracaoDaFalaDeResposta: TimeInterval = 3
    /// Laço de uma vez: o tamborilar impaciente e a música (gesto raro).
    public static let duracaoDoImpaciente: TimeInterval = 3
    public static let duracaoDaMusica: TimeInterval = 20
    public static let duracaoDeDigitarSozinha: TimeInterval = 8
    public static let duracaoDaCenaDeAba: TimeInterval = 3
    /// Voltas do laço `ouvindo-musica` (1,38 s) por ciclo da base com música.
    public static let duracaoDaDancaComMusica: TimeInterval = 12.8
    /// Três voltas do laço `feliz-em-repouso` (1,44 s cada).
    public static let duracaoDoContente: TimeInterval = 4.3

    /// Quadro da cara brava (resmungo) e da cara triste (triste) usado na ação do repouso vivo (`acaoDe`) e na
    /// reserva sem o laço do kit (`pose`).
    static let poseSustentada = 3

    /// Fontes da animação, em ordem de preferência: o kit primeiro, a arte antiga de reserva.
    /// `01-piscada.webp` tem três piscadas (quadros 1–14, 16–30, 32–46) e é o único WebP com
    /// recorte, que só vale para ele. A reação do kit vem da sequência (ritmo do app); o WebP
    /// antigo só entra se ela faltar.
    public var fontes: [FonteDeReacao] {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca:
            [FonteDeReacao("v13-repouso.png"), FonteDeReacao("00-repouso.png")]
        case .cena:
            [Self.reservaParada]
        case .piscada:
            [
                FonteDeReacao(sequencia: "piscada"),
                FonteDeReacao("v13-piscada.webp"),
                FonteDeReacao("01-piscada.webp", trecho: 1...14),
            ]
        case .falando:
            [FonteDeReacao("v13-fala.webp", duracaoAlvo: Self.duracaoDaFalaAntiga), FonteDeReacao("05-falando.webp")]
        case .avisando:
            [
                FonteDeReacao(sequencia: "falando-com-voce"),
                FonteDeReacao("v13-fala.webp", duracaoAlvo: Self.duracaoDaFalaDeAviso),
                FonteDeReacao("05-falando.webp"),
            ]
        case .respondeu:
            [
                FonteDeReacao(sequencia: "pronto"),
                FonteDeReacao("v13-fala.webp", duracaoAlvo: Self.duracaoDaFalaDeResposta),
                FonteDeReacao("05-falando.webp"),
            ]
        case .brava:
            [
                FonteDeReacao(sequencia: "brava-em-repouso", acaoDe: "resmungo", poseDaAcao: Self.poseSustentada),
                FonteDeReacao(sequencia: "resmungo", pose: Self.poseSustentada),
                FonteDeReacao("07-resmungo.webp"),
            ]
        case .triste:
            [
                FonteDeReacao(sequencia: "triste-em-repouso", acaoDe: "triste", poseDaAcao: Self.poseSustentada),
                FonteDeReacao(sequencia: "triste", pose: Self.poseSustentada),
                FonteDeReacao("04-triste.webp"),
            ]
        case .impaciente:
            [FonteDeReacao(sequencia: "impaciente-tamborilando", duracaoAlvo: Self.duracaoDoImpaciente), Self.reservaParada]
        case .ouvirMusica:
            [FonteDeReacao(sequencia: "ouvindo-musica", duracaoAlvo: Self.duracaoDaMusica), Self.reservaParada]
        case .digitarSozinha:
            [FonteDeReacao(sequencia: "digitando", duracaoAlvo: Self.duracaoDeDigitarSozinha), Self.reservaParada]
        case .cenaOuvindo, .cenaDigitando, .cenaAmpulheta:
            [sequenciaDoKit.map { FonteDeReacao(sequencia: $0, duracaoAlvo: Self.duracaoDaCenaDeAba) }, Self.reservaParada]
                .compactMap { $0 }
        case .dancarComMusica:
            [FonteDeReacao(sequencia: "ouvindo-musica", duracaoAlvo: Self.duracaoDaDancaComMusica), Self.reservaParada]
        case .felizEmRepouso:
            [FonteDeReacao(sequencia: "feliz-em-repouso", duracaoAlvo: Self.duracaoDoContente), Self.reservaParada]
        case .digitando, .ampulheta, .dormindo, .assustada, .surpresa, .acenarTchau, .cansada, .resmungoFalando,
             .escondendo, .trocarChapeu, .lendoNotinha, .bocejo, .cocarOrelha, .farejar, .espiar, .pensar, .acordar,
             .trocarAcessorio, .pulinho, .abracarCoracao, .admirar, .dancinha, .espreguicar,
             .corada, .apaixonada, .convencida, .linguaDeFora, .risada, .emocionada,
             .confusa, .assobiando, .pescandoDeSono, .tomandoCafe, .tomandoSorvete, .comendoCupNoodles,
             .disfarce, .tomandoBubbleTea, .comendoOnigiri, .soprandoBolhas, .lendoUmLivro, .regandoPlantinha,
             .tirandoSelfie, .comendoPipoca, .fazendoBolaDeChiclete, .investigando, .tocandoUkulele, .espirro,
             .mandandoBeijo,
             .prMergeado, .testesFalharam, .cotaAcabando, .cotaAcabou, .cotaRenovou, .perguntaNova,
             .perguntaRespondida, .sessaoTravada, .shh, .entregandoPresente, .sendoArrastada, .pousando, .boaNoite:
            // Pose nova sem arte antiga: a reserva é a imagem parada do repouso.
            [sequenciaDoKit.map { FonteDeReacao(sequencia: $0) }, Self.reservaParada].compactMap { $0 }
        default:
            [sequenciaDoKit.map { FonteDeReacao(sequencia: $0) }, FonteDeReacao("\(nomeBase).webp")].compactMap { $0 }
        }
    }

    /// Laço de caminhada do kit para a vista e o passo de um roteiro (INA-F92); nil sem deslocamento no sentido da vista.
    public static func andando(vista: Vista, passo: Double) -> String? {
        if vista == .tresQuartosDir, passo > 0 { return "andando-dir" }
        if vista == .tresQuartosEsq, passo < 0 { return "andando-esq" }
        return nil
    }

    private static let reservaParada = FonteDeReacao("v13-repouso.png")

    /// Imagens paradas (PNG) para "Reduzir movimento", em ordem de preferência.
    public var paradas: [String] {
        switch self {
        case .repouso, .olharDeLado, .olharPraCima, .inclinarCabeca, .cena: ["v13-repouso.png", "00-repouso.png"]
        case .piscada, .falando, .avisando, .respondeu: ["v13-repouso.png", "\(nomeBase).png"]
        case .digitando, .ampulheta, .dormindo, .impaciente, .assustada, .surpresa, .acenarTchau, .cansada,
             .resmungoFalando, .escondendo, .trocarChapeu, .lendoNotinha, .bocejo, .cocarOrelha, .farejar,
             .espiar, .pensar, .ouvirMusica, .acordar, .digitarSozinha,
             .trocarAcessorio, .pulinho, .abracarCoracao, .admirar, .dancinha, .espreguicar, .dancarComMusica,
             .cenaOuvindo, .cenaDigitando, .cenaAmpulheta,
             .felizEmRepouso, .corada, .apaixonada, .convencida, .linguaDeFora, .risada,
             .emocionada, .confusa, .assobiando, .pescandoDeSono, .tomandoCafe, .tomandoSorvete,
             .comendoCupNoodles, .disfarce, .tomandoBubbleTea, .comendoOnigiri, .soprandoBolhas, .lendoUmLivro,
             .regandoPlantinha, .tirandoSelfie, .comendoPipoca, .fazendoBolaDeChiclete, .investigando, .tocandoUkulele,
             .espirro, .mandandoBeijo,
             .prMergeado, .testesFalharam, .cotaAcabando, .cotaAcabou, .cotaRenovou, .perguntaNova,
             .perguntaRespondida, .sessaoTravada, .shh, .entregandoPresente, .sendoArrastada, .pousando, .boaNoite:
            ["v13-repouso.png", "00-repouso.png"]
        default:
            // A pose do kit vem do catálogo (`TocadorDeReacao.parada(reacao:url:catalogo:)`); aqui, o PNG antigo de reserva.
            ["\(nomeBase).png"]
        }
    }

    /// Gesto feito por código sobre o PNG de repouso, enquanto não há arte própria.
    public var movimento: MovimentoDeRepouso? {
        switch self {
        case .olharDeLado: .lado
        case .olharPraCima: .cima
        case .inclinarCabeca: .inclinar
        default: nil
        }
    }
}

public struct FonteDeReacao: Equatable, Sendable {
    public let arquivo: String
    /// Sequência do kit (`kit/sequencias.json`); com ela o `arquivo` é vazio.
    public let sequencia: String?
    public let trecho: ClosedRange<Int>?
    public let duracaoAlvo: TimeInterval?
    /// Reserva de estado sem prazo (birra, cota perto) sem o laço do kit: segura este quadro da própria sequência e
    /// repete a ação de vez em quando (`RitmoDoApp.sustentado`), em vez de tocar uma vez e parar no último quadro.
    public let pose: Int?
    /// Repouso vivo: `sequencia` é o laço do kit e `acaoDe` a sequência da ação, que volta a cada
    /// `RitmoDoApp.lacosEntreAcoes` laços (`RitmoDoApp.repousoComAcao`), a partir de `poseDaAcao`.
    public let acaoDe: String?
    public let poseDaAcao: Int?

    public init(_ arquivo: String, trecho: ClosedRange<Int>? = nil, duracaoAlvo: TimeInterval? = nil) {
        self.arquivo = arquivo
        self.sequencia = nil
        self.trecho = trecho
        self.duracaoAlvo = duracaoAlvo
        self.pose = nil
        self.acaoDe = nil
        self.poseDaAcao = nil
    }

    public init(sequencia: String, duracaoAlvo: TimeInterval? = nil, pose: Int? = nil) {
        self.arquivo = ""
        self.sequencia = sequencia
        self.trecho = nil
        self.duracaoAlvo = duracaoAlvo
        self.pose = pose
        self.acaoDe = nil
        self.poseDaAcao = nil
    }

    public init(sequencia: String, acaoDe: String, poseDaAcao: Int) {
        self.arquivo = ""
        self.sequencia = sequencia
        self.trecho = nil
        self.duracaoAlvo = nil
        self.pose = nil
        self.acaoDe = acaoDe
        self.poseDaAcao = poseDaAcao
    }

    /// 1 sem alvo; senão max(1, round(alvo / duracaoDoCiclo)).
    public func ciclos(duracaoDoCiclo: TimeInterval) -> Int {
        guard let duracaoAlvo, duracaoDoCiclo > 0 else { return 1 }
        return max(1, Int((duracaoAlvo / duracaoDoCiclo).rounded()))
    }
}

public enum MovimentoDeRepouso: Sendable {
    case lado, cima, inclinar
}

/// Sinais do Claude Code que o humor entende, por sessão.
public enum SinalDoClaude: Sendable, Equatable {
    case pedidoEnviado(sessao: String), respondeu(sessao: String), falhou(sessao: String)
    case sessaoComecou(sessao: String), sessaoTerminou(sessao: String)
    /// Parada esperando o operador (`idle_prompt`): cobre o Esc no meio do turno, que não manda `Stop`.
    case ficouParada(sessao: String)
    /// O turno ficou sem nenhum evento por tempo demais (processo morto sem `Stop`): a sessão deixa de trabalhar.
    case turnoSumiu(sessao: String)
}

/// Ações do operador sobre um aviso.
public enum AcaoDoOperador: Sendable { case aprovou, negou, dispensou }

/// O que a raposinha mostra: a base e as reações de uma vez por cima.
///
/// Base, da mais forte para a mais fraca: ampulheta (esperando no app do Claude) · ouvindo (pendência) ·
/// digitando (alguma sessão trabalhando) · triste (cota perto) · dormindo (10 min parada) · repouso.
/// Acima de todas ficam a birra e o lembrete aberto (INA-F28), aplicados em `voltarAoRepouso`.
///
/// Birra (INA-F28): cliques demais fazem ela resmungar e ficar `.brava` por `duracaoDaBirra`,
/// contados do clique que disparou. Na birra o clique é ignorado e a brava vence a base; uma
/// reação de outro motivo (lembrete, comemoração) toca e volta à brava. Quem mostra chama
/// `tempoPassou(em:)` no `fimDaBirra`; um clique depois do fim também encerra a birra.
///
/// Lembretes (INA-F28): enquanto um lembrete está aberto ela repete bebendo água ou alongando
/// (no lugar da base); com os dois abertos, intercala. Lembrete novo toca na hora. Na birra, o
/// lembrete toca uma vez e ela volta à brava; acabada a birra, o laço do lembrete continua.
///
/// Sono (INA-F24): parada em repouso há `tempoParaDormir` sem evento, clique ou lembrete, ela boceja
/// (uma vez) e a base vira `.dormindo`. Quem mostra chama `tempoPassou(em:)` de tempos em tempos.
/// Qualquer evento acorda: toca `.acordar` e, ao terminar, o evento guardado (se for de uma vez) e a base.
public struct HumorDaRaposinha: Sendable {
    private static let janelaDeCliques: TimeInterval = 60
    private static let cliquesParaBirra = 6
    public static let duracaoDaBirra: TimeInterval = 120
    public static let tempoParaDormir: TimeInterval = 600

    private var base: Reacao = .repouso
    private var atual: Reacao = .repouso
    private var cliques: [Date] = []
    private var haPendencia = false
    private var cotaPerto = false
    private var esperando = false
    private var sessoesTrabalhando: Set<String> = []
    private var dormindo = false
    private var guardado: Reacao?
    private var ultimaAtividade: Date?
    private var ultimoCarinho: Reacao?
    private var lembretes: [TipoDeLembrete] = []
    private var ultimoLembrete: TipoDeLembrete?
    private var repeticao = 0
    private var fila: [Batida] = []
    private var roteiroAtivo = false
    private var tocandoMusica = false
    private var acessorioDaCena: Acessorio?
    /// Sobe a cada efeito e nunca volta, nem quando a interrupção zera `efeito`: a tela toca de novo.
    private var numeroDoEfeito = 0
    public private(set) var fimDaBirra: Date?
    /// Calendário em que o sono lê a hora: de noite (22 h às 6 h) ela dorme com `.boaNoite`.
    public var calendario: Calendar = .current

    /// Muda a cada reação nova, inclusive quando o mesmo lembrete ou aviso toca de novo: é o que a tela observa.
    public struct Toque: Hashable, Sendable {
        public let reacao: Reacao
        public let repeticao: Int
    }

    /// Efeito solto que um roteiro disparou; `numero` sobe a cada um, para a tela tocar de novo.
    public struct ToqueDeEfeito: Hashable, Sendable {
        public let efeito: Efeito
        public let numero: Int
    }

    /// Batida de olhar, vista ou pausa em curso (`reacao == .cena`), senão nil.
    public private(set) var cena: Batida?
    public private(set) var efeito: ToqueDeEfeito?
    public private(set) var look: LookDoDia?
    public private(set) var lookPendente: LookDoDia?

    public init() {}

    public var emRoteiro: Bool { roteiroAtivo }

    /// Dormindo, o gorro; senão o look do dia, com o acessório da cena vestido por cima (tira o que não combina).
    public var pecasVisiveis: [Acessorio] {
        if base == .dormindo { return [.gorro] }
        // A arte de trocar de chapéu já traz o chapéu desenhado.
        if atual == .trocarChapeu { return [] }
        var pecas = look?.pecas ?? []
        if tocandoMusica, !pecas.contains(where: \.ehFone) { pecas = RegrasDeEncaixe.vestindo(.fone, sobre: pecas) }
        guard let cena = acessorioDaCena else { return pecas }
        return RegrasDeEncaixe.vestindo(cena, sobre: pecas)
    }

    /// As peças que a tela compõe sobre o quadro: as visíveis menos as do encaixe que a arte já desenha (INA-F83).
    /// Quieta (modo reunião), a tela mostra o repouso, e é a arte dele que conta.
    public func pecasNaTela(quieta: Bool = false) -> [Acessorio] {
        let desenhados = (quieta ? Reacao.repouso : atual).encaixesDesenhados
        return pecasVisiveis.filter { !desenhados.contains($0.encaixe) }
    }

    public var reacao: Reacao { atual }
    public var toque: Toque { Toque(reacao: atual, repeticao: repeticao) }

    private static func animacao(_ tipo: TipoDeLembrete) -> Reacao {
        tipo == .agua ? .beberAgua : .alongar
    }

    /// Fim de uma reação de uma vez: o evento guardado ao acordar; brava na birra, senão o lembrete aberto
    /// (intercalando), senão a base.
    private mutating func voltarAoRepouso() {
        if let g = guardado {
            guardado = nil
            atual = g
            repeticao += 1
            return
        }
        if fimDaBirra != nil { atual = .brava; return }
        let proximo = lembretes.first { $0 != ultimoLembrete } ?? lembretes.first
        guard let proximo else {
            atual = base
            if base == .dancarComMusica {
                repeticao += 1
                tocarNotas()
            }
            return
        }
        tocarLembrete(proximo)
    }

    private mutating func tocarLembrete(_ tipo: TipoDeLembrete) {
        largarRoteiro(interrompido: true)
        ultimoLembrete = tipo
        repeticao += 1
        atual = Self.animacao(tipo)
    }

    /// A base sem o sono: o que ela estaria fazendo se não estivesse cochilando.
    private var baseSemSono: Reacao {
        if esperando { return .ampulheta }
        if haPendencia { return .ouvindo }
        if tocandoMusica { return .dancarComMusica }
        if !sessoesTrabalhando.isEmpty { return .digitando }
        return cotaPerto ? .triste : .repouso
    }

    /// Reação de uma vez. Dormindo (ou ainda acordando), acorda primeiro e guarda `r` para depois.
    private mutating func tocar(_ r: Reacao) {
        if dormindo {
            acordar(guardando: r)
        } else if atual == .acordar {
            guardado = r
        } else {
            largarRoteiro(interrompido: true)
            guardado = nil
            atual = r
            repeticao += 1
        }
    }

    private mutating func acordar(guardando r: Reacao?) {
        dormindo = false
        base = baseSemSono
        guardado = r
        atual = .acordar
        repeticao += 1
    }

    private mutating func atividade(em instante: Date) {
        ultimaAtividade = instante
    }

    public mutating func pendenciasMudaram(para n: Int) {
        haPendencia = n > 0
        recalcularBase()
    }

    /// A cota da conta ativa chegou perto do fim (ou deixou de estar).
    public mutating func cotaMudou(perto: Bool) {
        let passou = perto && !cotaPerto
        cotaPerto = perto
        recalcularBase()
        if passou { tocar(.cotaAcabando) }
    }

    // MARK: eventos do app e arrasto (INA-F92)

    public mutating func cotaAcabou(em instante: Date) { evento(.cotaAcabou, em: instante) }
    public mutating func cotaRenovou(em instante: Date) { evento(.cotaRenovou, em: instante) }
    public mutating func perguntaChegou(em instante: Date) { evento(.perguntaNova, em: instante) }
    public mutating func perguntaRespondida(em instante: Date) { evento(.perguntaRespondida, em: instante) }
    /// Dormindo (ou acordando) ela já está quieta: nada de guardar um "shh" para depois da reunião.
    public mutating func reuniaoComecou(em instante: Date) {
        guard !dormindo, atual != .acordar else { return }
        evento(.shh, em: instante)
    }
    public mutating func donaEntregou(em instante: Date) { evento(.entregandoPresente, em: instante) }
    /// Fim do Foco: comemora com o troféu.
    public mutating func focoAcabou(em instante: Date) { evento(.comemorarComTrofeu, em: instante) }
    /// PR do operador integrado entre duas leituras do GitHub (INA-F93).
    public mutating func prIntegrado(em instante: Date) { evento(.prMergeado, em: instante) }
    /// CI de um PR aberto do operador passou a falhar (INA-F93).
    public mutating func ciFalhou(em instante: Date) { evento(.testesFalharam, em: instante) }

    private mutating func evento(_ r: Reacao, em instante: Date) {
        atividade(em: instante)
        tocar(r)
    }

    /// Pegou a raposinha solta: o laço `sendo-arrastada` não tem fim e fica até `arrastoTerminou`. Dormindo, acorda
    /// sem animação.
    public mutating func arrastoComecou(em instante: Date) {
        atividade(em: instante)
        largarRoteiro(interrompido: true)
        if dormindo {
            dormindo = false
            base = baseSemSono
        }
        guardado = nil
        atual = .sendoArrastada
        repeticao += 1
    }

    /// Soltou: pousa e volta à base.
    public mutating func arrastoTerminou(em instante: Date) {
        atividade(em: instante)
        tocar(.pousando)
    }

    /// Algum pedido segue aberto no app do Claude e o Inari espera por ele.
    public mutating func esperandoNoApp(_ sim: Bool) {
        esperando = sim
        recalcularBase()
    }

    /// A música começou ou parou de tocar (INA-F53). Tocando, a base vira `.dancarComMusica` (abaixo da
    /// ampulheta e do ouvindo) e o fone entra em `pecasVisiveis`; as notas sobem ao entrar e a cada volta.
    public mutating func musicaMudou(dancando: Bool) {
        guard dancando != tocandoMusica else { return }
        tocandoMusica = dancando
        recalcularBase()
        if dancando, base == .dancarComMusica, atual == .dancarComMusica { tocarNotas() }
    }

    private mutating func tocarNotas() {
        dispararEfeito(.notas)
    }

    private mutating func recalcularBase() {
        let semSono = baseSemSono
        if dormindo {
            // Só uma base que não seja o repouso acorda; o sono sobrevive às bases que o repouso também tem.
            if semSono != .repouso { acordar(guardando: nil) }
            return
        }
        // Roteiro (música, digitar sozinha…) só vale parada: a base nova o corta.
        let cede = atual == base || (semSono != base && roteiroAtivo)
        base = semSono
        if cede {
            largarRoteiro(interrompido: true)
            atual = semSono
        }
    }

    public mutating func clique(em instante: Date) {
        var gerador = SystemRandomNumberGenerator()
        clique(em: instante, usando: &gerador)
    }

    public mutating func clique<G: RandomNumberGenerator>(em instante: Date, usando gerador: inout G) {
        atividade(em: instante)
        tempoPassou(em: instante)
        if fimDaBirra != nil { return }
        cliques.append(instante)
        if cliques.count > Self.cliquesParaBirra { cliques.removeFirst(cliques.count - Self.cliquesParaBirra) }
        if cliques.count == Self.cliquesParaBirra, instante.timeIntervalSince(cliques[0]) <= Self.janelaDeCliques {
            cliques.removeAll()
            fimDaBirra = instante.addingTimeInterval(Self.duracaoDaBirra)
            tocar(.resmungo)
            return
        }
        let opcoes = Reacao.gestosDeCarinho.filter { $0 != ultimoCarinho }
        let pesos = opcoes.map { $0 == .abracarCoracao ? Reacao.pesoDoAbracoNoClique : 1 }
        var sorteio = Int.random(in: 0..<max(pesos.reduce(0, +), 1), using: &gerador)
        var gesto: Reacao = .carinho
        for (opcao, peso) in zip(opcoes, pesos) {
            if sorteio < peso { gesto = opcao; break }
            sorteio -= peso
        }
        ultimoCarinho = gesto
        tocar(gesto)
        if gesto == .abracarCoracao { dispararEfeito(.coracao) }
    }

    /// O relógio andou: encerra a birra se `instante` chegou ao fim dela (a brava parada volta à base) e põe
    /// para dormir quem está em repouso há `tempoParaDormir` sem atividade.
    public mutating func tempoPassou(em instante: Date) {
        if let fim = fimDaBirra, instante >= fim {
            fimDaBirra = nil
            if atual == .brava { voltarAoRepouso() }
        }
        if dormindo { return }
        // Ocupada (base que não é o repouso, lembrete aberto, birra): o relógio do sono recomeça.
        if baseSemSono != .repouso || !lembretes.isEmpty || fimDaBirra != nil {
            ultimaAtividade = instante
            return
        }
        guard let ultima = ultimaAtividade else { ultimaAtividade = instante; return }
        if atual == .repouso, instante.timeIntervalSince(ultima) >= Self.tempoParaDormir {
            dormindo = true
            base = .dormindo
            let hora = calendario.component(.hour, from: instante)
            atual = (hora >= 22 || hora < 6) ? .boaNoite : .bocejo
            repeticao += 1
        }
    }

    /// Lembretes abertos na tela, na ordem do vencimento. O novo toca na hora; o que fechou sai do laço.
    public mutating func lembretesMudaram(para abertos: [TipoDeLembrete]) {
        let novos = abertos.filter { !lembretes.contains($0) }
        lembretes = abertos
        if let novo = novos.last {
            if dormindo {
                // Acorda; ao terminar, `voltarAoRepouso` entra no laço do lembrete.
                acordar(guardando: nil)
            } else if atual != .acordar {
                tocarLembrete(novo)
            }
            return
        }
        if let tocando = TipoDeLembrete.allCases.first(where: { Self.animacao($0) == atual }), !abertos.contains(tocando) {
            voltarAoRepouso()
        }
    }

    /// A ilha trocou de aba (INA-F71): toca a cena da aba, se houver. Na birra, com lembrete aberto ou com
    /// pendência (a base já é ouvindo) a raposinha não larga o que está fazendo.
    public mutating func abaMudou(para cena: Reacao?) {
        guard let cena, fimDaBirra == nil, lembretes.isEmpty, !haPendencia else { return }
        tocar(cena)
    }

    /// "Bebi" / "Alonguei".
    public mutating func lembreteConfirmado() {
        tocar(.comemoracao)
    }

    public mutating func animacaoTerminou() {
        if roteiroAtivo { avancar() } else { voltarAoRepouso() }
    }

    // MARK: roteiros e look do dia (INA-F38)

    /// Começa o roteiro do diretor; só parada em repouso, sem birra e fora de outro roteiro. False se ignorou.
    public mutating func roteiro(_ r: Roteiro) -> Bool {
        guard atual == .repouso, fimDaBirra == nil, !roteiroAtivo else { return false }
        roteiroAtivo = true
        fila = r.batidas
        avancar()
        return true
    }

    /// Aplica o look já (início do app, "Reduzir movimento").
    public mutating func vestirLook(_ l: LookDoDia) {
        look = l
    }

    /// Guarda o look novo; só a batida `vestirDoDia` o aplica.
    /// Aplica já o look que estava à espera da batida (sem cena: "Reduzir movimento"). Sem pendente, nada.
    public mutating func vestirPendente() {
        guard let pendente = lookPendente else { return }
        look = pendente
        lookPendente = nil
    }

    public mutating func proporLook(_ l: LookDoDia) {
        lookPendente = l
    }

    /// Joga fora o look que esperava a batida (a escolha na Lojinha vale mais).
    public mutating func descartarPendente() {
        lookPendente = nil
    }

    /// Corre as batidas que não bloqueiam até uma que bloqueia; fila vazia encerra o roteiro.
    private mutating func avancar() {
        while !fila.isEmpty {
            let batida = fila.removeFirst()
            switch batida {
            case .efeito(let e):
                dispararEfeito(e)
            case .vestir(let a):
                acessorioDaCena = a
            case .tirar:
                acessorioDaCena = nil
            case .vestirDoDia:
                if let pendente = lookPendente {
                    look = pendente
                    lookPendente = nil
                }
            case .pose(let r):
                cena = nil
                atual = r
                repeticao += 1
                return
            case .olhar, .vista, .pausa:
                cena = batida
                atual = .cena
                repeticao += 1
                return
            }
        }
        largarRoteiro()
        voltarAoRepouso()
    }

    private mutating func dispararEfeito(_ e: Efeito) {
        numeroDoEfeito += 1
        efeito = ToqueDeEfeito(efeito: e, numero: numeroDoEfeito)
    }

    /// Fim ou interrupção: some a fila, a cena e o acessório da cena. Só a interrupção (evento, clique, base)
    /// zera o efeito; no fim natural a tela deixa o efeito em curso terminar.
    private mutating func largarRoteiro(interrompido: Bool = false) {
        if interrompido, roteiroAtivo { efeito = nil }
        roteiroAtivo = false
        fila = []
        cena = nil
        acessorioDaCena = nil
    }

    // MARK: sinais do Claude e do operador (INA-F24)

    /// Pedido enviado põe a sessão para trabalhar (o 3º ao mesmo tempo toca `.cansada`); resposta tira a
    /// sessão e, sem pendência, toca `.respondeu`; falha tira; início e fim de sessão acenam.
    public mutating func sinal(_ s: SinalDoClaude, em instante: Date) {
        atividade(em: instante)
        switch s {
        case .pedidoEnviado(let sessao):
            let antes = sessoesTrabalhando.count
            sessoesTrabalhando.insert(sessao)
            recalcularBase()
            if antes == 2, sessoesTrabalhando.count == 3 { tocar(.cansada) }
        case .respondeu(let sessao):
            sessoesTrabalhando.remove(sessao)
            recalcularBase()
            if !haPendencia { tocar(.respondeu) }
        case .falhou(let sessao), .ficouParada(let sessao), .turnoSumiu(let sessao):
            sessoesTrabalhando.remove(sessao)
            recalcularBase()
        case .sessaoComecou:
            tocar(.acenarOi)
        case .sessaoTerminou(let sessao):
            sessoesTrabalhando.remove(sessao)
            recalcularBase()
            tocar(.acenarTchau)
        }
    }

    /// Aviso novo na caixa (a diferença da lista de pendências, pelo tipo).
    public mutating func avisoChegou(_ tipo: Pendencia.Tipo, em instante: Date) {
        atividade(em: instante)
        switch tipo {
        case .permissao, .pergunta, .pedidoNoApp: tocar(.avisando)
        case .sessaoParada: tocar(.impaciente)
        case .sessaoTravada: tocar(.sessaoTravada)
        case .turnoFalhou: tocar(.assustada)
        case .sessaoSugerida: tocar(.surpresa)
        }
    }

    public mutating func operador(_ a: AcaoDoOperador, em instante: Date) {
        atividade(em: instante)
        switch a {
        case .aprovou: tocar(.comemoracao)
        case .negou: tocar(.resmungoFalando)
        case .dispensou: tocar(.escondendo)
        }
    }

    public mutating func contaTrocou(em instante: Date) {
        atividade(em: instante)
        tocar(.trocarChapeu)
    }

    /// A ilha abriu; com avisos pendentes ela lê a notinha. Sem avisos só conta como atividade.
    /// Não corta uma reação de uma vez: a ilha que abre sozinha chega logo depois do aviso que a abriu.
    public mutating func ilhaAbriu(comAvisos: Bool, em instante: Date) {
        atividade(em: instante)
        guard comAvisos, dormindo || atual == base || roteiroAtivo else { return }
        tocar(.lendoNotinha)
    }
}
