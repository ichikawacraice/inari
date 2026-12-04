import Foundation
import Synchronization
import Testing
@testable import InariNucleo

/// Cofre na memória que registra as chamadas; nunca toca o Keychain.
private actor CofreRegistrado: CofreDaChave {
    private(set) var bytes: [UInt8]?
    private(set) var lidos = 0
    private(set) var apagados = 0
    private(set) var guardados = 0
    private let guardarFalha: Bool
    /// Simula o v1: ao apagar, apaga também o item do cofre atual.
    private var tambemApaga: CofreRegistrado?

    init(_ bytes: [UInt8]? = nil, guardarFalha: Bool = false) {
        self.bytes = bytes
        self.guardarFalha = guardarFalha
    }

    func aoApagarApagaTambem(_ outro: CofreRegistrado) { tambemApaga = outro }
    func ler() async -> ChaveDoApp? { lidos += 1; return bytes.map { ChaveDoApp(bytes: $0) } }
    func guardar(_ chave: ChaveDoApp) async -> Bool {
        guardados += 1
        if guardarFalha { return false }
        bytes = chave.comBytes { Array($0) }
        return true
    }
    func apagar() async {
        apagados += 1
        bytes = nil
        await tambemApaga?.apagarSemEco()
    }
    func apagarSemEco() { apagados += 1; bytes = nil }
}

private final class Contador: Sendable {
    private let n = Mutex(0)
    var valor: Int { n.withLock { $0 } }
    func somar() { n.withLock { $0 += 1 } }
}

private let k1 = Array<UInt8>(0..<16)
private let k2 = Array<UInt8>(16..<32)
private let k3 = Array<UInt8>(32..<48)

@Suite struct CofreComMigracaoTests {
    private func cofre(_ atual: CofreRegistrado, _ outros: [CofreRegistrado], _ limpezas: Contador) -> CofreComMigracao {
        CofreComMigracao(atual: atual, outros: outros, limparOutros: { limpezas.somar() })
    }

    @Test func lerDoAtualNaoLeOOutroMasLimpa() async {
        let atual = CofreRegistrado(k1), outro = CofreRegistrado(k2), l = Contador()
        let chave = await cofre(atual, [outro], l).ler()
        #expect(chave?.bytesParaTeste() == k1)
        #expect(await outro.lidos == 0)
        #expect(await outro.apagados == 1)
        #expect(l.valor == 1)
        #expect(await atual.bytes == k1)
    }

    /// O ajudante real apaga o próprio item antes de gravar: com a chave já no atual, regravar só arrisca perdê-la.
    @Test func lerDoAtualNaoRegravaOAtual() async {
        let atual = CofreRegistrado(k1), outro = CofreRegistrado(k2), l = Contador()
        _ = await cofre(atual, [outro], l).ler()
        #expect(await atual.guardados == 0)
    }

    @Test func lerDoAtualRegravaSeOOutroApagouOAtual() async {
        let atual = CofreRegistrado(k1), outro = CofreRegistrado(k2), l = Contador()
        await outro.aoApagarApagaTambem(atual)
        let chave = await cofre(atual, [outro], l).ler()
        #expect(chave?.bytesParaTeste() == k1)
        #expect(await atual.guardados == 1)
        #expect(await atual.bytes == k1)
        #expect(l.valor == 1)
    }

    @Test func lerSemChaveNoAtualMigraDoOutro() async {
        let atual = CofreRegistrado(), outro = CofreRegistrado(k2), l = Contador()
        let chave = await cofre(atual, [outro], l).ler()
        #expect(chave?.bytesParaTeste() == k2)
        #expect(await atual.bytes == k2)
        #expect(await outro.apagados == 1)
        #expect(l.valor == 1)
    }

    @Test func migraDoPrimeiroOutroComChave() async {
        let atual = CofreRegistrado(), a = CofreRegistrado(), b = CofreRegistrado(k2), c = CofreRegistrado(k3)
        let l = Contador()
        let chave = await cofre(atual, [a, b, c], l).ler()
        #expect(chave?.bytesParaTeste() == k2)
        #expect(await c.lidos == 0)
    }

    @Test func gravarNoAtualFalhouNaoApagaOsOutros() async {
        let atual = CofreRegistrado(guardarFalha: true), outro = CofreRegistrado(k2), l = Contador()
        let chave = await cofre(atual, [outro], l).ler()
        #expect(chave?.bytesParaTeste() == k2)
        #expect(await outro.apagados == 0)
        #expect(l.valor == 0)
    }

    @Test func outroQueApagaOAtualFazRegravar() async {
        let atual = CofreRegistrado(), outro = CofreRegistrado(k2), l = Contador()
        await outro.aoApagarApagaTambem(atual)
        let chave = await cofre(atual, [outro], l).ler()
        #expect(chave?.bytesParaTeste() == k2)
        #expect(await atual.bytes == k2)
        #expect(l.valor == 1)
    }

    @Test func semChaveEmLugarNenhumEhNil() async {
        let atual = CofreRegistrado(), outro = CofreRegistrado(), l = Contador()
        #expect(await cofre(atual, [outro], l).ler() == nil)
        #expect(l.valor == 0)
    }

    @Test func semOutrosSeComportaComoOAtual() async {
        let atual = CofreRegistrado(k1), l = Contador()
        let c = cofre(atual, [], l)
        #expect(await c.ler()?.bytesParaTeste() == k1)
        #expect(await c.guardar(ChaveDoApp(bytes: k2)) == true)
        #expect(await atual.bytes == k2)
        #expect(l.valor == 0)
    }

    @Test func apagarApagaTodosELimpa() async {
        let atual = CofreRegistrado(k1), a = CofreRegistrado(k2), b = CofreRegistrado(k3), l = Contador()
        await cofre(atual, [a, b], l).apagar()
        #expect(await atual.bytes == nil)
        #expect(await a.apagados == 1)
        #expect(await b.apagados == 1)
        #expect(l.valor == 1)
    }

    @Test func guardarDaLeituraComGestoTambemLimpaOsOutros() async {
        let atual = CofreRegistrado(), outro = CofreRegistrado(k2), l = Contador()
        let gravou = await cofre(atual, [outro], l).guardar(ChaveDoApp(bytes: k1))
        #expect(gravou == true)
        #expect(await atual.bytes == k1)
        #expect(await outro.apagados == 1)
        #expect(l.valor == 1)
    }
}
