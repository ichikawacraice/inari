import Testing
@testable import InariNucleo

@Suite struct PedidoDePermissaoTests {
    @Test func soPrecisaSemChaveComContasEDepoisDaRetomada() {
        #expect(PedidoDePermissao.precisa(estado: .sem, temContas: true, retomadaTentada: true))
        #expect(PedidoDePermissao.precisa(estado: .negada(.negou), temContas: true, retomadaTentada: true))
        #expect(PedidoDePermissao.precisa(estado: .negada(.semResposta), temContas: true, retomadaTentada: true))
        #expect(!PedidoDePermissao.precisa(estado: .sem, temContas: false, retomadaTentada: true))
        #expect(!PedidoDePermissao.precisa(estado: .sem, temContas: true, retomadaTentada: false))
        #expect(!PedidoDePermissao.precisa(estado: .lendo, temContas: true, retomadaTentada: true))
        #expect(!PedidoDePermissao.precisa(estado: .pronta, temContas: true, retomadaTentada: true))
    }

    /// Sem o comando `security`, clicar em "Permitir leitura" não resolve: vale a mensagem própria.
    @Test func semSecurityNaoPedePermissao() {
        #expect(!PedidoDePermissao.precisa(estado: .negada(.semSecurity), temContas: true, retomadaTentada: true))
    }
}
