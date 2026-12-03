import Testing
@testable import InariNucleo

@Suite struct JSONOrdenadoTests {
    static let original = "{\n\t\"zeta\": 1.5,\n\t\"alfa\": {\n\t\t\"texto\": \"a\\tb\",\n\t\t\"acento\": \"ç✓/\",\n\t\t\"ctrl\": \"\\u0001\\u001f\"\n\t},\n\t\"meio\": [\n\t\t-0,\n\t\t1e+21,\n\t\ttrue,\n\t\tnull,\n\t\t[],\n\t\t{}\n\t],\n\t\"barra\": \"\\\"\\\\\\b\\f\\n\\r\",\n\t\"b\": false\n}"

    @Test func idaEVoltaIdentica() throws {
        let valor = try JSONOrdenado.ler(Self.original)
        #expect(valor.texto(recuo: .tabulacao) == Self.original)
        let conferido = try JSONOrdenado.lerConferido(Self.original, recuo: .tabulacao)
        #expect(conferido.map(\.0) == ["zeta", "alfa", "meio", "barra", "b"])
    }

    @Test func definirTrocaNoLugarEAcrescentaAoFim() throws {
        var valor = try JSONOrdenado.ler("{\"b\":1,\"a\":2}")
        valor.definir("b", .texto("x"))
        valor.definir("c", .nulo)
        #expect(valor.texto(recuo: .compacto) == "{\"b\":\"x\",\"a\":2,\"c\":null}")
        #expect(valor["b"]?.comoTexto == "x")
        #expect(valor["zz"] == nil)
    }

    @Test func remover() throws {
        var valor = try JSONOrdenado.ler("{\"b\":1,\"a\":2}")
        valor.remover("b")
        #expect(valor.texto(recuo: .compacto) == "{\"a\":2}")
        #expect(valor["a"]?.comoNumero == 2)
    }

    @Test func recusaDoisEspacosQuandoPedeTabulacao() {
        #expect(throws: ErroDeJSON.formatoDesconhecido) {
            try JSONOrdenado.lerConferido("{\n  \"a\": 1\n}", recuo: .tabulacao)
        }
    }

    @Test func recusaNovaLinhaFinal() {
        #expect(throws: ErroDeJSON.formatoDesconhecido) {
            try JSONOrdenado.lerConferido("{\n\t\"a\": 1\n}\n", recuo: .tabulacao)
        }
    }

    @Test func recusaJSONInvalido() {
        for ruim in ["{\"a\":}", "{\"a\":1,}", "{\"a\":1} lixo", "", "{\"a\":01}", "{\"a\":\"\\ud800\"}", "{\"a\":1.}", "{'a':1}"] {
            #expect(throws: ErroDeJSON.invalido) { try JSONOrdenado.ler(ruim) }
        }
    }

    @Test func recusaLista() {
        #expect(throws: ErroDeJSON.naoEObjeto) {
            try JSONOrdenado.lerConferido("[1]", recuo: .compacto)
        }
    }

    @Test func paresSubstitutosEEscapeUnicode() throws {
        let valor = try JSONOrdenado.ler("{\"a\":\"\\ud83d\\ude00\\u00e7\"}")
        #expect(valor["a"]?.comoTexto == "😀ç")
        #expect(valor.texto(recuo: .compacto) == "{\"a\":\"😀ç\"}")
    }

    @Test func detectarRecuoParaOsTresFormatos() {
        #expect(JSONOrdenado.detectarRecuo("{\n\t\"a\": 1\n}") == .tabulacao)
        #expect(JSONOrdenado.detectarRecuo("{\n  \"a\": 1\n}") == .espacos(2))
        #expect(JSONOrdenado.detectarRecuo("{\n    \"a\": 1\n}") == .espacos(4))
        #expect(JSONOrdenado.detectarRecuo("{\"a\":1}") == .compacto)
        #expect(JSONOrdenado.detectarRecuo("{\n   \"a\": 1\n}") == .tabulacao)
    }

    @Test func escapeBarraNaEntradaNaoEReproduzido() {
        #expect(throws: ErroDeJSON.formatoDesconhecido) {
            try JSONOrdenado.lerConferido("{\"a\":\"\\/\"}", recuo: .compacto)
        }
    }
}
