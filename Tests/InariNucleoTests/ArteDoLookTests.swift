import CoreGraphics
import Foundation
import ImageIO
import InariNucleo
import Testing

/// O look do dia com a arte real de `kit/acessorios/` (INA-F54): vistas, datas comemorativas e encaixe sem colisão.
@Suite struct ArteDoLookTests {
    private static let pasta = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha/kit/acessorios")

    private static func existe(_ arquivo: String) -> Bool {
        FileManager.default.fileExists(atPath: pasta.appendingPathComponent(arquivo).path)
    }

    private static let disponiveis = Set(Acessorio.allCases.filter { existe($0.arquivo) })

    /// As sete peças das datas (P7): só frente.
    private static let pecasDasDatas: Set<Acessorio> = [
        .oculosDeAnoNovo, .mascaraDeCarnaval, .serpentina, .orelhasDeCoelho, .chapeuDePalha, .lencoXadrez,
        .oculosDeCoracao,
    ]

    /// As 53 peças da v1.7: só frente.
    private static let pecasDaV17: Set<Acessorio> = [
        .folhaDeKitsune, .chapeuDeSapinho, .chapeuDeMorango, .boina, .chapeuDeCozinheiro, .chapeuDeDetetive,
        .cartolaDeMagico, .gorroDePompom, .chapeuDePescador, .aureola, .chifrinhosDeDiabinho, .capaceteDeObra,
        .boneDeHelice, .capeloDeFormatura, .coroaDeFlores,
        .oculosDeDisfarce, .oculos3d, .oculosDeNatacao, .oculosGatinho, .monoculo, .mascaraDeDormir,
        .tapaOlhoDePirata, .oculosDeRealidadeVirtual, .curativoNaBochecha, .adesivosDeCoracao,
        .pirulito, .palitinhoDeChocolate, .linguaDeSogra, .bolhaDeChiclete, .bigodePostico, .rosaNaBoca,
        .trevoNaBoca, .dentinhosDeVampiro,
        .protetorDeOrelha, .headsetGamer, .foneRetro,
        .brincoDeArgola, .prendedorDeMorango, .prendedorDeEstrela, .penaNaOrelha, .lapisAtrasDaOrelha,
        .folhinhaDeOutono, .cerejasNaOrelha, .sininhoNaOrelha,
        .gravataBorboleta, .bandana, .colarHavaiano, .babador, .gravata, .medalhaDeOuro, .colarDePerolas,
        .capaDeHeroi, .cracha,
    ]

    private static let soFrente = pecasDasDatas.union(pecasDaV17)

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()

    private static func dia(_ ano: Int, _ mes: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: ano, month: mes, day: d, hour: 12))!
    }

    @Test func todosOsArquivosExistem() {
        #expect(Self.disponiveis == Set(Acessorio.allCases))
    }

    @Test func vistasDeQuemTemTodas() {
        #expect(Acessorio.allCases.filter { !$0.temTodasAsVistas } == Acessorio.allCases.filter(Self.soFrente.contains))
        #expect(Self.pecasDaV17.count == 53)
        for acessorio in Acessorio.allCases where acessorio.temTodasAsVistas {
            for vista in [Vista.perfilEsq, .perfilDir, .costas] {
                let arquivo = acessorio.arquivo(em: vista)
                #expect(arquivo.map(Self.existe) == true, "\(acessorio) \(vista)")
            }
        }
    }

    static let datas: [(id: String, ano: Int, mes: Int, dia: Int)] = [
        ("natal", 2026, 12, 15), ("halloween", 2026, 10, 15), ("ano-novo", 2027, 1, 3), ("carnaval", 2027, 2, 8),
        ("pascoa", 2027, 3, 25), ("festa-junina", 2027, 6, 20), ("dia-dos-namorados", 2027, 6, 12),
    ]

    @Test(arguments: datas.indices)
    func cadaDataEhReconhecidaComArte(_ i: Int) throws {
        let caso = Self.datas[i]
        let agora = Self.dia(caso.ano, caso.mes, caso.dia)
        let data = try #require(
            CalendarioDeDatas.ativa(em: agora, calendario: Self.calendario, disponiveis: Self.disponiveis))
        #expect(data.id == caso.id)
        #expect(data.pecas.contains(where: Self.disponiveis.contains), "\(caso.id)")
    }

    /// Alfa de cada pixel do PNG, no tamanho dele.
    private static func alfa(_ arquivo: String) -> (largura: Int, valores: [UInt8])? {
        let url = pasta.appendingPathComponent(arquivo)
        guard let fonte = CGImageSourceCreateWithURL(url as CFURL, nil),
              let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, nil)
        else { return nil }
        let (l, a) = (imagem.width, imagem.height)
        var valores = [UInt8](repeating: 0, count: l * a)
        let desenhou = valores.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(
                data: bytes.baseAddress, width: l, height: a, bitsPerComponent: 8, bytesPerRow: l,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
            else { return false }
            ctx.draw(imagem, in: CGRect(x: 0, y: 0, width: l, height: a))
            return true
        }
        return desenhou ? (l, valores) : nil
    }

    /// Peça da data com peça de outro encaixe que a regra permite: nenhum pixel em comum. O fone fica de fora:
    /// ele se desenha por cima dos óculos e da máscara (as hastes passam por baixo da concha), de propósito. A boca
    /// também (INA-F85): a peça de boca fica na frente da serpentina e do lenço e encosta na borda dos óculos, e a
    /// composição de cada par foi conferida a olho.
    @Test func semColisaoForaDoFone() throws {
        let limiar: UInt8 = 25
        var alfas: [Acessorio: [UInt8]] = [:]
        for acessorio in Acessorio.allCases where acessorio.encaixe != .ouvidos {
            alfas[acessorio] = try #require(Self.alfa(acessorio.arquivo), "\(acessorio)").valores
        }
        let casos = Acessorio.allCases.filter { $0.encaixe != .ouvidos }
        for (i, a) in casos.enumerated() {
            for b in casos[(i + 1)...]
            where (Self.pecasDasDatas.contains(a) || Self.pecasDasDatas.contains(b)) && a.encaixe != .boca && b.encaixe != .boca
                && RegrasDeEncaixe.combinam(a, b) {
                let x = try #require(alfas[a]), y = try #require(alfas[b])
                #expect(x.count == y.count, "\(a) × \(b)")
                let comuns = zip(x, y).reduce(0) { $0 + ($1.0 > limiar && $1.1 > limiar ? 1 : 0) }
                #expect(comuns == 0, "\(a) × \(b): \(comuns) px")
            }
        }
    }
}
