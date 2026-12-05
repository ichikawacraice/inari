import Foundation
import InariNucleo

// Hook do Claude Code. Nunca escreve em stderr e sempre sai com 0:
// qualquer falha é silêncio, e o Claude Code segue com o aviso nativo.

signal(SIGPIPE, SIG_IGN)

guard let entrada = try? FileHandle.standardInput.readToEnd(),
      let evento = try? JSONDecoder().decode(EventoDeHook.self, from: entrada)
else { exit(0) }

// Hook do Claude Code e do Codex: o Codex o chama como `inari-hook codex` (INA-F41).
let envelope = envelopeDoHook(
    evento: evento,
    argumentos: CommandLine.arguments,
    ambiente: ProcessInfo.processInfo.environment,
    id: UUID()
)
let decisao = ClienteDeSocket.enviar(
    envelope,
    caminho: Caminhos.socket,
    esperarAte: evento.esperaResposta ? .seconds(120) : .milliseconds(200)
)

if let saida = saidaDoHook(para: evento, decisao: decisao, produto: envelope.produtoEfetivo) {
    saida.withUnsafeBytes { bruto in
        var feito = 0
        while feito < bruto.count {
            let n = write(STDOUT_FILENO, bruto.baseAddress! + feito, bruto.count - feito)
            if n > 0 { feito += n } else if n < 0 && errno == EINTR { continue } else { break }
        }
    }
}
exit(0)
