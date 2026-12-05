import CoreGraphics
import Testing
@testable import InariNucleo

@Suite struct GeometriaDaIlhaTests {
    @Test func medidasNormais() {
        let m = MedidasDaIlha.de(.normal)
        #expect(m.largura == 700)
        #expect(m.alturaMinima == 236)
        #expect(m.raposinha == 100)
        #expect(m.inicioDoConteudo == 148)
        #expect(m.botao == 28)
        #expect(m.linhaDeAviso == 0)
        #expect(m.linhaDeConta == 46)
        #expect(m.linhaDeAjuste == 42)
        #expect(m.espacoEntreAvisos == 8)
    }

    @Test func medidasCompactas() {
        let m = MedidasDaIlha.de(.compacto)
        #expect(m.largura == 620)
        #expect(m.alturaMinima == 184)
        #expect(m.raposinha == 68)
        #expect(m.inicioDoConteudo == 112)
        #expect(m.botao == 26)
        #expect(m.linhaDeAviso == 38)
        #expect(m.linhaDeConta == 34)
        #expect(m.linhaDeAjuste == 34)
        #expect(m.espacoEntreAvisos == 6)
    }

    @Test func constantes() {
        #expect(MedidasDaIlha.larguraFechada == 300)
        #expect(MedidasDaIlha.larguraFechadaComAvisoECota == 340)
        #expect(MedidasDaIlha.alturaFechadaMinima == 32)
        #expect(MedidasDaIlha.alturaMaxima == 560)
        #expect(MedidasDaIlha.topo == 40)
        #expect(MedidasDaIlha.margemDoConteudo == 42)
        #expect(MedidasDaIlha.rodape == 12)
    }

    @Test func alturaAbertaComClamp() {
        #expect(alturaAberta(conteudo: 50, modo: .normal) == 236)
        #expect(alturaAberta(conteudo: 50, modo: .compacto) == 184)
        #expect(alturaAberta(conteudo: 300, modo: .normal) == 354)
        #expect(alturaAberta(conteudo: 900, modo: .normal) == 560)
    }

    /// Conteúdo que cabe na altura máxima nunca transborda a rolagem: sem barra de rolagem
    /// (que, com "Mostrar barras: sempre", empurrava a tabela de Contas 7 pt — INA-F37).
    @Test func rolagemCabeOConteudoAteOTeto() {
        for conteudo: CGFloat in [0, 50, 362, 506] {
            #expect(alturaDaRolagem(conteudo: conteudo, modo: .normal) >= conteudo)
        }
        #expect(alturaDaRolagem(conteudo: 900, modo: .normal) == 506)
    }

    @Test func alturaFechadaCobreONotch() {
        #expect(alturaFechada(notch: 0) == 32)
        #expect(alturaFechada(notch: 37) == 37)
    }

    @Test func larguraFechadaPorConteudo() {
        #expect(larguraFechada(comAviso: true, comCota: true) == 340)
        #expect(larguraFechada(comAviso: true, comCota: false) == 300)
        #expect(larguraFechada(comAviso: false, comCota: true) == 300)
        #expect(larguraFechada(comAviso: false, comCota: false) == 300)
    }

    @Test func larguraCabeSelo() {
        #expect(larguraFechada(comAviso: true, comCota: true, comSelo: true) == 380)
        #expect(larguraFechada(comAviso: false, comCota: true, comSelo: true) == 340)
        #expect(larguraFechada(comAviso: false, comCota: false, comSelo: true) == 300)
        #expect(larguraFechada(comAviso: true, comCota: false, comSelo: true, caracteresDoTitulo: 40, notch: 0) == 388)
    }

    @Test func musicaContaComoElemento() {
        #expect(
            larguraFechada(comAviso: true, comCota: false, comMusica: true)
                == larguraFechada(comAviso: true, comCota: true))
        #expect(larguraFechada(comAviso: false, comCota: false, comMusica: true) == MedidasDaIlha.larguraFechada)
    }

    /// O letreiro tem espaço fixo: com título, soma a largura dele à faixa direita; sem título, cabe na base.
    @Test func letreiroDaMusicaTemEspacoFixo() {
        #expect(MedidasDoLetreiro.largura == 140)
        let semTitulo = larguraFechada(
            comAviso: false, comCota: true, comMusica: true, direitaDaMusica: MedidasDoLetreiro.naFaixa,
            caracteresDoTitulo: 0, notch: 0)
        #expect(semTitulo == 340)
        let comTitulo = larguraFechada(
            comAviso: true, comCota: false, comMusica: true, direitaDaMusica: MedidasDoLetreiro.naFaixa,
            caracteresDoTitulo: 40, notch: 0)
        #expect(comTitulo == 354 + MedidasDoLetreiro.naFaixa)
    }

    @Test func larguraFechadaComTitulo() {
        for notch: CGFloat in [0, 200] {
            #expect(larguraFechada(comAviso: true, comCota: false, caracteresDoTitulo: 0, notch: notch) == 300)
            #expect(larguraFechada(comAviso: true, comCota: true, caracteresDoTitulo: 0, notch: notch) == 340)
        }
        #expect(larguraFechada(comAviso: true, comCota: false, caracteresDoTitulo: 40, notch: 0) == 354)
        #expect(larguraFechada(comAviso: true, comCota: false, caracteresDoTitulo: 10, notch: 0) == 300)
        #expect(larguraFechada(comAviso: true, comCota: false, caracteresDoTitulo: 20, notch: 200) == 572)
        #expect(larguraFechada(comAviso: true, comCota: false, caracteresDoTitulo: 40, notch: 200) == 640)
        #expect(MedidasDaIlha.larguraFechadaMaxima == 640)
    }

    @Test func larguraFechadaComUso() {
        #expect(larguraFechada(comAviso: false, comCota: true, comUso: true) == 340)
        #expect(larguraFechada(comAviso: false, comCota: false, comUso: true) == 300)
        #expect(larguraFechada(comAviso: false, comCota: true, comUso: false) == 300)
        #expect(
            larguraFechada(comAviso: false, comCota: true, comUso: true, caracteresDoTitulo: 0, notch: 0)
                >= 46 + 14 + 66 + MedidasDoUsoNaPilula.naFaixa)
        let comNotch = larguraFechada(
            comAviso: false, comCota: true, comUso: true, caracteresDoTitulo: 0, notch: 200)
        #expect((comNotch - 200) / 2 - 14 >= MedidasDoUsoNaPilula.largura + 66)
        #expect(larguraFechada(comAviso: false, comCota: true, caracteresDoTitulo: 0, notch: 200) == 300)
    }

    @Test func inicioDoTituloFechado() {
        #expect(InariNucleo.inicioDoTituloFechado(largura: 572, notch: 0) == 46)
        #expect(InariNucleo.inicioDoTituloFechado(largura: 572, notch: 200) == 394)
    }
}
