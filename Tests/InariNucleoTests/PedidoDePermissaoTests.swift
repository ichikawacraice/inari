import Testing
@testable import InariNucleo

@Suite struct PedidoDePermissaoTests {
    @Test func soPrecisaSemChaveComContasEDepoisDaRetomada() {
        let estados: [EstadoDaChave] = [.sem, .lendo, .pronta, .negada(.negou), .negada(.semResposta)]
        for estado in estados {
            for temContas in [true, false] {
                for retomadaTentada in [true, false] {
                    let esperado: Bool
                    switch estado {
                    case .sem, .negada: esperado = temContas && retomadaTentada
                    case .lendo, .pronta: esperado = false
                    }
                    let obtido = PedidoDePermissao.precisa(
                        estado: estado, temContas: temContas, retomadaTentada: retomadaTentada)
                    #expect(obtido == esperado, "\(estado) contas=\(temContas) retomada=\(retomadaTentada)")
                }
            }
        }
    }
}
