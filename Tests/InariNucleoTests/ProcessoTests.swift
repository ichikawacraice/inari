import Foundation
import Testing
@testable import InariNucleo

@Suite(.timeLimit(.minutes(1))) struct ProcessoTests {
    private let sh = URL(fileURLWithPath: "/bin/sh")

    /// A2-4: o processo sai, mas um filho dele segura o pipe da saída aberto. Antes, a leitura esperava o EOF
    /// sem prazo (aqui, os 5 s do `sleep`); agora o prazo de 1 s vale até o fim da leitura.
    @Test func netoComOPipeAbertoNaoPrendeALeitura() async {
        let inicio = ContinuousClock.now
        let fim = await executarComPrazo(sh, ["-c", "sleep 5 & echo oi"], prazo: .seconds(1))
        let levou = ContinuousClock.now - inicio
        guard case .semResposta = fim else {
            Issue.record("esperava .semResposta, veio \(fim)")
            return
        }
        #expect(levou < .seconds(3))
    }

    @Test func saidaGrandeChegaInteira() async {
        let fim = await executarComPrazo(sh, ["-c", "head -c 300000 /dev/zero"], prazo: .seconds(10))
        guard case let .terminou(status, saida) = fim else {
            Issue.record("esperava .terminou, veio \(fim)")
            return
        }
        #expect(status == 0)
        #expect(saida.count == 300_000)
    }

    @Test func entradaEAmbienteChegamAoProcesso() async {
        let fim = await executarComPrazo(
            sh, ["-c", "read linha; printf '%s-%s' \"$linha\" \"$INARI_TESTE\""], entrada: Data("oi\n".utf8),
            ambiente: ["INARI_TESTE": "ok"], prazo: .seconds(10))
        guard case let .terminou(0, saida) = fim else {
            Issue.record("esperava .terminou(0), veio \(fim)")
            return
        }
        #expect(String(decoding: saida, as: UTF8.self) == "oi-ok")
    }

    @Test func prazoVencidoMataOProcesso() async {
        let pid = CaixaDoTeste<Int32>()
        let fim = await executarComPrazo(sh, ["-c", "exec sleep 30"], prazo: .milliseconds(300), aoIniciar: { pid.valor = $0 })
        guard case .semResposta = fim else {
            Issue.record("esperava .semResposta, veio \(fim)")
            return
        }
        // O `terminate` chega na hora; a espera é só pelo sinal ser entregue.
        var vivo = true
        for _ in 0..<50 {
            vivo = kill(pid.valor ?? 0, 0) == 0
            if !vivo { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        #expect(!vivo)
    }
}
