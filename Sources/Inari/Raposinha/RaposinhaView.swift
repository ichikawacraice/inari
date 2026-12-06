import Foundation
import InariNucleo
import SwiftUI

struct RaposinhaView: View {
    @Binding var humor: HumorDaRaposinha
    /// Modo reunião (INA-F49): só o repouso, sem roteiro nem efeito, e a animação não avança o humor.
    var quieta = false
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var quadro: CGImage?
    @State private var inclinacao: Angle = .zero
    @State private var deslocamento: CGSize = .zero
    @State private var escala: CGFloat = 1
    @State private var olharParaDireita = false
    @State private var suave = false
    /// Cabeça do quadro mostrado em relação ao olhar-centro; nil esconde o acessório.
    @State private var ancora: AncoraDaCabeca?
    /// Patas e objetos da pose que vão por cima do acessório (INA-F75); nil sem nada à frente.
    @State private var frente: CGImage?
    /// Quadros seguidos em que a medida falhou e a âncora anterior foi mantida.
    @State private var faltasDeAncora = 0
    /// Vista do quadro mostrado; escolhe a arte do acessório (frente fora das vistas).
    @State private var vistaAtual: Vista = .frente
    /// Passo lateral das vistas; separado de `deslocamento`, que `tocar` zera ao fim.
    @State private var passoDaVista: CGFloat = 0
    @State private var largura: CGFloat = 0
    @State private var imagens = CacheDeImagens()
    /// A janela está à vista (INA-F88): encoberta, a raposinha não troca quadros nem dirige roteiros.
    @State private var visivel = true
    /// Voltou a se mexer (à vista de novo, ou sem "Reduzir movimento"): o laço segue do ciclo, sem repetir a entrada.
    @State private var retomar = false

    static let subpasta = "Recursos/raposinha"
    private static let catalogo = Bundle.module.resourceURL.flatMap {
        CatalogoDoKit(url: $0.appendingPathComponent("\(subpasta)/kit/sequencias.json"))
    }
    /// Dissolve entre os quadros de uma sequência PNG do kit.
    private static let dissolve: TimeInterval = 0.12
    /// Folga para o despertar do fim da birra não chegar antes do instante.
    private static let folgaDoDespertar: TimeInterval = 0.05
    // Movimento por código dos gestos sem arte própria (olhar de lado, olhar para cima).
    private static let idaDoMovimento: TimeInterval = 0.4
    private static let idaDaInclinacao: TimeInterval = 0.5
    private static let inclinacaoDaCabeca: Double = 9
    private static let esperaQuieta: Duration = .seconds(3600)
    private static let movimentoParado: TimeInterval = 1.2
    private static let inclinacaoDoLado: Double = 7
    private static let passoDoLado: CGFloat = 4
    private static let subidaParaCima: CGFloat = 4
    private static let escalaParaCima: CGFloat = 1.03
    /// Quadros soltos sem âncora que ainda seguram a anterior antes de o acessório sumir.
    private static let faltasToleradas = 2
    private static let molaDaVista = Animation.spring(response: 0.45, dampingFraction: 0.75)
    private static let variavelDoRelogio = "INARI_RELOGIO_DA_RAPOSINHA"
    private static let quadroDeReferencia = "kit/modelo/olhar-centro.png"
    static let pastaDosAcessorios = "kit/acessorios"
    private static let pastaDoModelo = "kit/modelo"

    /// Acessórios com PNG no kit: só eles entram no look (a arte do P7 chega depois do código, INA-F44).
    static let acessoriosComArte: Set<Acessorio> = {
        guard let base = Bundle.module.resourceURL else { return [] }
        let pasta = base.appendingPathComponent("\(subpasta)/\(pastaDosAcessorios)")
        return Set(Acessorio.allCases.filter {
            FileManager.default.fileExists(atPath: pasta.appendingPathComponent($0.arquivo).path)
        })
    }()

    /// Fator do relógio acelerado para a prova (≥ 1; padrão 1).
    static let fatorDoRelogio: Double = {
        let valor = Double(ProcessInfo.processInfo.environment[variavelDoRelogio] ?? "") ?? 1
        return max(valor, 1)
    }()

    /// O olhar-centro: o modelo sobre o qual a arte dos acessórios foi desenhada.
    static let modelo: CGImage? = {
        guard let base = Bundle.module.resourceURL else { return nil }
        let u = base.appendingPathComponent("\(subpasta)/\(quadroDeReferencia)")
        return AnimacaoWebP(url: u)?.proximo()?.imagem
    }()

    /// Medida do olhar-centro: tudo é comparado com ela.
    static let referencia: MedidaDaCabeca? = modelo.map { MedidorDaCabeca.medir($0) }

    /// Encoberta ou com "Reduzir movimento": pose parada, sem quadros nem diretor (regra 4 da bíblia).
    private var parado: Bool { reduzirMovimento || !visivel }

    var body: some View {
        Group {
            if let quadro {
                // Corpo vivo por baixo; os gestos (INA-F17) se somam por cima.
                CorpoVivoView(
                    quadro: quadro, ancora: ancora, acessorio: acessorioDaCena, frente: frente, efeito: efeitoDaCena,
                    reduzirMovimento: reduzirMovimento,
                    transicao: suave && !reduzirMovimento ? Self.dissolve : 0
                )
                    .scaleEffect(escala, anchor: .bottom)
                    .rotationEffect(inclinacao, anchor: .bottom)
                    .offset(x: deslocamento.width + passoDaVista, y: deslocamento.height)
            } else {
                Color.clear
            }
        }
        .background(ObservadorDeOclusao(visivel: $visivel))
        .contentShape(Rectangle())
        .onChange(of: parado) { antes, agora in if antes && !agora { retomar = true } }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { largura = $0 }
        .onTapGesture { humor.clique(em: Date()) }
        .task(id: IdDoToque(toque: humor.toque, quieta: quieta, parado: parado)) {
            if quieta, humor.reacao != .shh { await ficarQuieta() } else { await tocar(humor.reacao) }
        }
        .task(id: [parado, quieta]) { if !quieta, !parado { await dirigir() } }
        .task(id: humor.fimDaBirra) { await esperarFimDaBirra() }
    }

    /// As peças visíveis compostas numa imagem, com a arte da vista atual. Na vista em que nenhuma peça tem arte,
    /// entrega a da frente (parada, escondida pela âncora nula), para a troca de vista não contar como troca de look.
    private var acessorioDaCena: (imagem: CGImage, pecas: [Acessorio])? {
        let pecas = humor.pecasNaTela(quieta: quieta)
        guard !pecas.isEmpty else { return nil }
        let naVista = pecas.compactMap { $0.arquivo(em: vistaAtual) }
        let arquivos = naVista.isEmpty ? pecas.map(\.arquivo) : naVista
        guard let imagem = imagens.composta(arquivos.map { "\(Self.pastaDosAcessorios)/\($0)" }, url: url) else {
            return nil
        }
        return (imagem, pecas)
    }

    private var efeitoDaCena: (imagem: CGImage, tipo: Efeito, numero: Int)? {
        guard !quieta, let toque = humor.efeito,
            let imagem = imagens.imagem("\(Self.pastaDosAcessorios)/\(toque.efeito.arquivo)", url: url)
        else { return nil }
        return (imagem, toque.efeito, toque.numero)
    }

    /// O diretor escolhe um roteiro a cada espera, só com ela em repouso, à vista e sem "Reduzir movimento".
    /// Nem começa parada; reinicia quando isso muda (o ambiente não se atualiza dentro de uma task longa).
    private func dirigir() async {
        var diretor = DiretorDaRaposinha(fator: Self.fatorDoRelogio)
        var gerador = SystemRandomNumberGenerator()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(diretor.espera(usando: &gerador)))
            guard !Task.isCancelled, !parado, humor.reacao == .repouso else { continue }
            let agora = Date()
            let contexto = ContextoDoDiretor(
                agora: agora, hora: Calendar.current.component(.hour, from: agora),
                pecas: humor.pecasVisiveis, trocaPendente: humor.lookPendente != nil)
            _ = humor.roteiro(diretor.escolher(contexto, usando: &gerador))
        }
    }

    /// Mostra o quadro e mede a cabeça dele; vista sem acessório (perfil, costas) deixa a âncora nula.
    /// Sem acessório na cena não mede. Um quadro solto sem âncora segura a anterior por poucos quadros.
    /// `comFrente`: quadro de sequência do kit, que pode trazer patas ou objeto à frente do acessório (INA-F75);
    /// os quadros do modelo (olhares, vistas) não trazem e a ¾ daria falso positivo.
    private func mostrar(_ imagem: CGImage, comAcessorio: Bool = true, vista: Vista = .frente, comFrente: Bool = false) {
        quadro = imagem
        vistaAtual = vista
        defer {
            frente = comFrente ? ancora.flatMap { imagens.frente(de: imagem, ancora: $0, modelo: Self.modelo) } : nil
        }
        guard comAcessorio, !humor.pecasNaTela(quieta: quieta).isEmpty, let referencia = Self.referencia else {
            ancora = nil
            faltasDeAncora = 0
            return
        }
        let medida = imagens.medida(de: imagem)
        if let nova = MedidorDaCabeca.ancora(medida, referencia: referencia, anterior: ancora) {
            ancora = nova
            faltasDeAncora = 0
        } else if ancora != nil, faltasDeAncora < Self.faltasToleradas {
            faltasDeAncora += 1
        } else {
            ancora = nil
        }
    }

    /// Acorda o humor quando a birra completa os 2 min (INA-F28).
    private func esperarFimDaBirra() async {
        guard let fim = humor.fimDaBirra else { return }
        try? await Task.sleep(for: .seconds(max(0, fim.timeIntervalSinceNow) + Self.folgaDoDespertar))
        if !Task.isCancelled { humor.tempoPassou(em: Date()) }
    }

    /// Resolve arquivo ou pasta de `Recursos/raposinha/`, com subpasta (`kit/carinho/07.png`).
    private func url(_ nome: String) -> URL? {
        guard let base = Bundle.module.resourceURL else { return nil }
        let u = base.appendingPathComponent("\(Self.subpasta)/\(nome)")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    /// Quadro parado do repouso até a task ser cancelada; nunca avança o humor.
    private func ficarQuieta() async {
        defer { voltarAoLugar() }
        suave = false
        voltarAoLugar()
        if let parada = TocadorDeReacao.parada(reacao: .repouso, url: url, catalogo: Self.catalogo) {
            mostrar(parada, comFrente: true)
        }
        while !Task.isCancelled { try? await Task.sleep(for: Self.esperaQuieta) }
    }

    private func tocar(_ reacao: Reacao) async {
        defer { voltarAoLugar() }
        suave = false
        let retomando = retomar
        retomar = false
        if reacao == .cena {
            await tocarCena()
            return
        }
        // Qualquer outra reação devolve o passo das vistas ao centro, com a mesma mola.
        if passoDaVista != 0 { withAnimation(reduzirMovimento ? nil : Self.molaDaVista) { passoDaVista = 0 } }
        if let movimento = reacao.movimento, !parado {
            if let aberta = TocadorDeReacao.abrir(reacao.fontes, url: url, catalogo: Self.catalogo) {
                if let primeiro = aberta.quadros.proximo()?.imagem {
                    mostrar(primeiro, comFrente: aberta.fonte.sequencia != nil)
                }
            }
            await mover(movimento)
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        if parado {
            if let parada = TocadorDeReacao.parada(reacao: reacao, url: url, catalogo: Self.catalogo) {
                mostrar(parada, comFrente: true)
            }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { humor.animacaoTerminou() }
            return
        }
        guard let abertaInteira = TocadorDeReacao.abrir(reacao.fontes, url: url, catalogo: Self.catalogo) else {
            // Sem animação que decodifique: a imagem parada, como antes.
            if let parada = TocadorDeReacao.parada(reacao: reacao, url: url, catalogo: Self.catalogo) {
                mostrar(parada, comFrente: true)
            }
            humor.animacaoTerminou()
            return
        }
        let aberta = retomando && abertaInteira.laco ? abertaInteira.semEntrada() : abertaInteira
        suave = aberta.suave
        let doKit = aberta.fonte.sequencia != nil
        let terminou = await TocadorDeReacao.tocar(aberta) { mostrar($0, comFrente: doKit) }
        if terminou, !Task.isCancelled { humor.animacaoTerminou() }
    }

    /// Olhar, vista ou pausa de um roteiro. Com "Reduzir movimento": quadro parado, sem passo.
    private func tocarCena() async {
        guard let batida = humor.cena else {
            humor.animacaoTerminou()
            return
        }
        suave = !reduzirMovimento
        let segundos: TimeInterval
        var jaTocou = false
        switch batida {
        case .olhar(let o, let s):
            segundos = s
            if let imagem = imagemDoModelo(o.arquivo) { mostrar(imagem) }
        case .vista(let v, let s, let passo):
            segundos = s
            if let imagem = imagemDoModelo(v.arquivo) { mostrarVista(imagem, v) }
            if !reduzirMovimento {
                withAnimation(Self.molaDaVista) { passoDaVista = CGFloat(passo) * largura }
                // Passo com deslocamento: o laço `andando-*` do kit toca durante os `s` segundos.
                if !parado, let nome = Reacao.andando(vista: v, passo: passo),
                    let aberta = TocadorDeReacao.abrir(
                        [FonteDeReacao(sequencia: nome, duracaoAlvo: s)], url: url, catalogo: Self.catalogo)
                {
                    suave = aberta.suave
                    _ = await TocadorDeReacao.tocar(aberta) { mostrar($0, vista: v) }
                    jaTocou = true
                }
            }
        case .pausa(let s):
            segundos = s
        default:
            segundos = 0
        }
        if !jaTocou { try? await Task.sleep(for: .seconds(segundos)) }
        if !Task.isCancelled { humor.animacaoTerminou() }
    }

    /// Frente e três-quartos medem a âncora; perfil e costas com arte do acessório usam a âncora neutra
    /// (a arte já vem desenhada na vista); sem arte, o acessório some com fade.
    private func mostrarVista(_ imagem: CGImage, _ vista: Vista) {
        switch vista {
        case .frente, .tresQuartosEsq, .tresQuartosDir:
            mostrar(imagem, vista: vista)
        case .perfilEsq, .perfilDir, .costas:
            mostrar(imagem, comAcessorio: false, vista: vista)
            if humor.pecasNaTela(quieta: quieta).contains(where: { $0.arquivo(em: vista) != nil }) { ancora = .neutra }
        }
    }

    private func imagemDoModelo(_ arquivo: String) -> CGImage? {
        imagens.imagem("\(Self.pastaDoModelo)/\(arquivo)", url: url)
    }

    private func mover(_ movimento: MovimentoDeRepouso) async {
        let lado: CGFloat = olharParaDireita ? 1 : -1
        if movimento == .lado || movimento == .inclinar { olharParaDireita.toggle() }
        let ida = movimento == .inclinar ? Self.idaDaInclinacao : Self.idaDoMovimento
        withAnimation(.easeInOut(duration: ida)) {
            switch movimento {
            case .lado:
                inclinacao = .degrees(Self.inclinacaoDoLado * lado)
                deslocamento = CGSize(width: Self.passoDoLado * lado, height: 0)
            case .inclinar:
                inclinacao = .degrees(Self.inclinacaoDaCabeca * lado)
            case .cima:
                deslocamento = CGSize(width: 0, height: -Self.subidaParaCima)
                escala = Self.escalaParaCima
            }
        }
        try? await Task.sleep(for: .seconds(ida + Self.movimentoParado))
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: ida)) { voltarAoLugar() }
        try? await Task.sleep(for: .seconds(ida))
    }

    private func voltarAoLugar() {
        inclinacao = .zero
        deslocamento = .zero
        escala = 1
    }
}

/// Identifica a task do toque: muda com o toque do humor, com o modo reunião e com Reduzir movimento.
private struct IdDoToque: Hashable {
    let toque: HumorDaRaposinha.Toque
    let quieta: Bool
    /// Encoberta ou "Reduzir movimento": ao mudar, o toque recomeça parado ou animado na hora (INA-F88).
    let parado: Bool
}

/// Imagens do kit já decodificadas, por nome. Classe de propósito: guardar não redesenha a tela.
@MainActor
final class CacheDeImagens {
    private var porNome: [String: CGImage] = [:]
    /// Frente de cada quadro (INA-F75), pelo quadro e pela âncora; guarda o quadro para o id não ser reusado.
    private var frentes: [ObjectIdentifier: (quadro: CGImage, ancora: AncoraDaCabeca, frente: CGImage?)] = [:]
    /// Medida da cabeça de cada quadro, pelo quadro (o tocador repete as mesmas imagens entre voltas, INA-F88).
    private var medidas: [ObjectIdentifier: (quadro: CGImage, medida: MedidaDaCabeca)] = [:]
    /// Acima disto (reação nova, quadros novos), a guarda das frentes e das medidas recomeça.
    private static let limiteDeFrentes = 64

    func medida(de quadro: CGImage) -> MedidaDaCabeca {
        let id = ObjectIdentifier(quadro)
        if let guardada = medidas[id], guardada.quadro === quadro { return guardada.medida }
        let nova = MedidorDaCabeca.medir(quadro)
        if medidas.count >= Self.limiteDeFrentes { medidas.removeAll() }
        medidas[id] = (quadro, nova)
        return nova
    }

    func frente(de quadro: CGImage, ancora: AncoraDaCabeca, modelo: CGImage?) -> CGImage? {
        let id = ObjectIdentifier(quadro)
        if let guardada = frentes[id], guardada.ancora == ancora { return guardada.frente }
        guard let modelo else { return nil }
        let nova = FrenteDaPose.frente(quadro, modelo: modelo, ancora: ancora)
        if frentes.count >= Self.limiteDeFrentes { frentes.removeAll() }
        frentes[id] = (quadro, ancora, nova)
        return nova
    }

    func imagem(_ nome: String, url: (String) -> URL?) -> CGImage? {
        if let guardada = porNome[nome] { return guardada }
        guard let nova = TocadorDeReacao.parada([nome], url: url) else { return nil }
        porNome[nome] = nova
        return nova
    }

    /// As imagens `nomes` desenhadas uma sobre a outra (INA-F44); guardada pelo conjunto de nomes.
    func composta(_ nomes: [String], url: (String) -> URL?) -> CGImage? {
        if nomes.count == 1 { return imagem(nomes[0], url: url) }
        let chave = nomes.joined(separator: "+")
        if let guardada = porNome[chave] { return guardada }
        let camadas = nomes.compactMap { imagem($0, url: url) }
        guard camadas.count == nomes.count, let nova = CompositorDeLook.compor(camadas) else { return nil }
        porNome[chave] = nova
        return nova
    }
}
