import Foundation
import Testing
@testable import InariNucleo

private let contaA = "aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa"
private let contaB = "bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb"
private let org = "org-0001"

private struct Ambiente {
    let base: URL
    var sessoes: URL { base.appendingPathComponent("claude-code-sessions") }
    var projetos: URL { base.appendingPathComponent("projects") }
    var dados: URL { base.appendingPathComponent("dados") }
    var reserva: URL { dados.appendingPathComponent("lista-reserva") }
    var lista: ListaDeConversas { ListaDeConversas(raiz: sessoes, projetos: projetos, dados: dados) }

    init() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: projetos, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dados, withIntermediateDirectories: true)
    }
    func apagar() { try? FileManager.default.removeItem(at: base) }

    func caminho(_ conta: String, em o: String = org, _ nome: String) -> URL {
        sessoes.appendingPathComponent(conta).appendingPathComponent(o).appendingPathComponent(nome)
    }

    @discardableResult
    func entrada(_ conta: String, em o: String = org, _ id: String, extra: [(String, JSONOrdenado)] = [],
                 atividade: Int = 1000, cli: String? = nil, mtime: Int? = nil) throws -> URL {
        var pares: [(String, JSONOrdenado)] = [
            ("sessionId", .texto("local_\(id)")),
            ("cliSessionId", .texto(cli ?? "cli-\(id)")),
            ("lastActivityAt", .numero(String(atividade))),
            ("title", .texto("conversa \(id)")),
        ]
        pares += extra
        let url = caminho(conta, em: o, "local_\(id).json")
        try escrever(JSONOrdenado.objeto(pares).texto(recuo: .espacos(2)), em: url)
        if let mtime { try definirMtime(url, mtime) }
        return url
    }

    func escrever(_ texto: String, em url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try texto.write(to: url, atomically: true, encoding: .utf8)
    }
    func definirMtime(_ url: URL, _ segundos: Int) throws {
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(segundos))], ofItemAtPath: url.path)
    }
    func mtime(_ url: URL) -> Int {
        let d = (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate]) as? Date
        return Int((d ?? .distantPast).timeIntervalSince1970)
    }
    func existe(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
    func ler(_ url: URL) throws -> JSONOrdenado { try JSONOrdenado.ler(String(contentsOf: url, encoding: .utf8)) }
    func texto(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }
    func nomes(_ conta: String, _ o: String = org) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: sessoes.appendingPathComponent(conta).appendingPathComponent(o).path)) ?? []).sorted()
    }
}

@Suite struct ListaDeConversasTests {
    // MARK: sincronizar

    @Test func copiaOQueFalta() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1"); try a.entrada(contaA, "2")
        try a.entrada(contaB, "2")
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.gravadas == 1 && r.removidas == 0)
        #expect(a.nomes(contaB) == ["local_1.json", "local_2.json"])
        let attrs: [FileAttributeKey: Any] = try FileManager.default.attributesOfItem(atPath: a.caminho(contaB, "local_1.json").path)
        #expect((attrs[.posixPermissions] as? Int) == 0o600)
    }

    @Test func naoCopiaAApagadaPeloIdENemPeloCliSessionId() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1")
        try a.entrada(contaA, "2", cli: "cli-comum")
        try a.entrada(contaA, "3", cli: "cli-comum")
        try a.escrever("5000", em: a.caminho(contaB, "deleted_1"))
        try a.escrever("5000", em: a.caminho(contaB, "deleted_3"))
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.gravadas == 0)
        #expect(a.nomes(contaB) == ["deleted_1", "deleted_3"])
    }

    @Test func maisNovaPorMtimeSubstituiEAVoltaNaoReescreve() throws {
        let a = try Ambiente(); defer { a.apagar() }
        let origem = try a.entrada(contaA, "1", extra: [("arquivada", .booleano(true))], mtime: 2000)
        let destino = try a.entrada(contaB, "1", mtime: 1000)
        #expect(a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva).gravadas == 1)
        #expect(try a.texto(destino) == a.texto(origem))
        #expect(a.mtime(destino) == 2000)
        #expect(a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva).gravadas == 0)
        #expect(a.lista.sincronizar(conta: contaA, org: org, reserva: a.reserva).gravadas == 0)
    }

    @Test func mesmaConversaComOutroNomeGravaNoNomeDoDestinoComSeuSessionId() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "x", extra: [("arquivada", .booleano(true))], cli: "cli-comum", mtime: 2000)
        try a.entrada(contaB, "y", cli: "cli-comum", mtime: 1000)
        #expect(a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva).gravadas == 1)
        #expect(a.nomes(contaB) == ["local_y.json"])
        let obj = try a.ler(a.caminho(contaB, "local_y.json"))
        #expect(obj["sessionId"]?.comoTexto == "local_y")
        #expect(obj["arquivada"] == .booleano(true))
        #expect(a.mtime(a.caminho(contaB, "local_y.json")) == 2000)
    }

    @Test func origemMaisVelhaPeloArquivoNaoSobrescreveMesmoComAtividadeMaior() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1", extra: [("title", .texto("da A"))], atividade: 900, mtime: 1000)
        let destino = try a.entrada(contaB, "1", atividade: 10, mtime: 2000)
        let antes = try a.texto(destino)
        #expect(a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva).gravadas == 0)
        #expect(try a.texto(destino) == antes)
    }

    @Test func apagadaPeloCliSessionIdSaiEMarcaLevaOIdDoDestino() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "apagadaA", cli: "cli-z")
        try a.escrever("5000", em: a.caminho(contaA, "deleted_apagadaA"))
        let destino = try a.entrada(contaB, "aliasB", atividade: 10, cli: "cli-z")
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.removidas == 1)
        #expect(!a.existe(destino))
        #expect(a.existe(a.reserva.appendingPathComponent("\(contaB)/\(org)/local_aliasB.json")))
        #expect(try a.texto(a.caminho(contaB, "deleted_aliasB")) == "5000")
    }

    @Test func apagadaEmOutraContaVaiParaAReservaEODestinoGanhaAMarca() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaB, "1", atividade: 1000)
        try a.escrever("5000", em: a.caminho(contaA, "deleted_1"))
        try a.entrada(contaA, "9")
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.removidas == 1)
        #expect(!a.existe(a.caminho(contaB, "local_1.json")))
        #expect(try a.texto(a.caminho(contaB, "deleted_1")) == "5000")
        #expect(a.existe(a.reserva.appendingPathComponent("\(contaB)/\(org)/local_1.json")))
        // nome repetido ganha .1
        try a.entrada(contaB, "1", atividade: 1000)
        try FileManager.default.removeItem(at: a.caminho(contaB, "deleted_1"))
        _ = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(a.existe(a.reserva.appendingPathComponent("\(contaB)/\(org)/local_1.1.json")))
    }

    @Test func usadaDepoisDeApagadaFica() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaB, "1", atividade: 9000)
        try a.escrever("5000", em: a.caminho(contaA, "deleted_1"))
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.removidas == 0)
        #expect(a.existe(a.caminho(contaB, "local_1.json")))
    }

    @Test func semReservaNadaSai() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaB, "1", atividade: 1000)
        try a.escrever("5000", em: a.caminho(contaA, "deleted_1"))
        _ = a.lista.sincronizar(conta: contaB, org: org, reserva: nil)
        #expect(a.existe(a.caminho(contaB, "local_1.json")))
    }

    @Test func entradaIlegivelNoDestinoEProtegida() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1", extra: [("arquivada", .booleano(true))], mtime: 2000)
        let destino = a.caminho(contaB, "local_1.json")
        try a.escrever("{torto", em: destino)
        try a.definirMtime(destino, 1000)
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.gravadas == 0)
        #expect(try a.texto(destino) == "{torto")
    }

    @Test func entradaGravadaMantemORecuoDe2Espacos() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "x", extra: [("arquivada", .booleano(true))], cli: "cli-comum", mtime: 2000)
        let destino = try a.entrada(contaB, "y", cli: "cli-comum", mtime: 1000)
        _ = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        let texto = try a.texto(destino)
        #expect(texto.contains("\n  \"sessionId\": \"local_y\""))
        #expect(!texto.contains("\t"))
    }

    @Test func pastaDeDestinoIlegivelNaoGrava() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1")
        let pasta = a.sessoes.appendingPathComponent(contaB).appendingPathComponent(org)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        // 0o300: grava mas não lista; sem a guarda, a cópia teria sucesso.
        try FileManager.default.setAttributes([.posixPermissions: 0o300], ofItemAtPath: pasta.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: pasta.path) }
        let r = a.lista.sincronizar(conta: contaB, org: org, reserva: a.reserva)
        #expect(r.gravadas == 0 && r.removidas == 0)
        #expect(!a.existe(pasta.appendingPathComponent("local_1.json")))
    }

    // MARK: faltam, resíduo, copiar

    @Test func faltamPelaPastaMaisIncompleta() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1"); try a.entrada(contaA, "2"); try a.entrada(contaA, "3")
        try a.escrever("5000", em: a.caminho(contaA, "deleted_3"))
        try a.entrada(contaB, em: "org-1", "1")
        try FileManager.default.createDirectory(at: a.sessoes.appendingPathComponent(contaB).appendingPathComponent("org-2"), withIntermediateDirectories: true)
        #expect(a.lista.faltamPeloNome(conta: contaB) == 2)
        #expect(a.lista.faltamPeloNome(conta: "sem-pasta") == 2)
    }

    @Test func gravarResiduoPreservaAsOutrasContas() throws {
        let a = try Ambiente(); defer { a.apagar() }
        let arq = a.dados.appendingPathComponent("lista.json")
        try a.escrever(#"{"outra":{"residuo":4,"em":"x"}}"#, em: arq)
        try a.lista.gravarResiduo(conta: contaA, residuo: 3, agora: Date(timeIntervalSince1970: 0))
        let obj = try a.ler(arq)
        #expect(obj["outra"]?["residuo"] == .numero("4"))
        #expect(obj[contaA]?["residuo"] == .numero("3"))
        #expect(obj[contaA]?["em"]?.comoTexto == "1970-01-01T00:00:00.000Z")
        #expect(try a.texto(arq).contains("\n  \"outra\""))
    }

    @Test func copiarUsaOrgsAlternativasSemPastaPropria() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1")
        let r = a.lista.copiar(para: contaB, orgsAlternativas: [org])
        #expect(r.copiadas == 1)
        #expect(a.nomes(contaB) == ["local_1.json"])
    }

    // MARK: turno e andamento

    private func linha(_ tipo: String, parou: String? = nil, conteudo: String = "oi") -> String {
        let p = parou.map { "\"\($0)\"" } ?? "null"
        return tipo == "assistant"
            ? #"{"type":"assistant","message":{"stop_reason":\#(p)}}"#
            : #"{"type":"user","message":{"content":"\#(conteudo)"}}"#
    }

    @Test func turnoAbertoSegueAsRegras() {
        #expect(ListaDeConversas.turnoAberto(linha("assistant")))
        #expect(ListaDeConversas.turnoAberto(linha("assistant", parou: "tool_use")))
        #expect(!ListaDeConversas.turnoAberto(linha("assistant", parou: "end_turn")))
        #expect(ListaDeConversas.turnoAberto(linha("user")))
        #expect(!ListaDeConversas.turnoAberto(linha("user", conteudo: "[Request interrupted by user]")))
        #expect(!ListaDeConversas.turnoAberto(""))
        #expect(!ListaDeConversas.turnoAberto(linha("assistant", parou: "end_turn") + "\n" + #"{"type":"user","isSidechain":true}"#))
    }

    @Test func emAndamentoIgnoraTranscritoDe31Min() throws {
        let a = try Ambiente(); defer { a.apagar() }
        let agora = Date(timeIntervalSince1970: 1_000_000)
        let pasta = a.projetos.appendingPathComponent("-proj")
        let recente = pasta.appendingPathComponent("recente.jsonl")
        let velho = pasta.appendingPathComponent("velho.jsonl")
        try a.escrever(linha("assistant"), em: recente)
        try a.escrever(linha("assistant"), em: velho)
        try FileManager.default.setAttributes([.modificationDate: agora.addingTimeInterval(-29 * 60)], ofItemAtPath: recente.path)
        try FileManager.default.setAttributes([.modificationDate: agora.addingTimeInterval(-31 * 60)], ofItemAtPath: velho.path)
        #expect(a.lista.emAndamento(agora: agora) == ["recente"])
    }

    // MARK: marcarRetomada

    @Test func marcaDoAppVaiParaACopiaDeDestinoELimpaAOrigem() throws {
        let a = try Ambiente(); defer { a.apagar() }
        let origem = try a.entrada(contaA, "1", extra: [
            ("interruptedByQuitAt", .numero("5000")), ("interruptedUnseenResume", .booleano(true)),
            ("interruptedAwaitingPerson", .booleano(false)),
        ])
        let destino = try a.entrada(contaB, "1")
        let cortadas = a.lista.marcarRetomada(conta: contaB, orgs: [org], desde: Date(timeIntervalSince1970: 4), andamento: [])
        #expect(cortadas == [ConversaCortada(caminho: destino, titulo: "conversa 1", pasta: "")])
        let d = try a.ler(destino)
        #expect(d["interruptedByQuitAt"] == .numero("5000"))
        #expect(d["interruptedUnseenResume"] == .booleano(true))
        let o = try a.ler(origem)
        for k in ListaDeConversas.chavesDeCorte { #expect(o[k] == nil) }
    }

    @Test func semMarcaDoAppConversaEmAndamentoGanhaDesde() throws {
        let a = try Ambiente(); defer { a.apagar() }
        let destino = try a.entrada(contaB, "1", extra: [("originCwd", .texto("/Users/x/meu-projeto/"))], cli: "cli-1")
        let cortadas = a.lista.marcarRetomada(conta: contaB, orgs: [org], desde: Date(timeIntervalSince1970: 1234.5), andamento: ["cli-1", "cli-fora"])
        #expect(cortadas.count == 1 && cortadas[0].pasta == "meu-projeto")
        let d = try a.ler(destino)
        #expect(d["interruptedByQuitAt"] == .numero("1234500"))
        #expect(d["interruptedAwaitingPerson"] == .booleano(false))
        #expect(try a.texto(destino).contains("\n  \"interruptedByQuitAt\""))
    }

    @Test func marcaMaisAntigaQueDesdeEIgnorada() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaA, "1", extra: [("interruptedByQuitAt", .numero("1000"))])
        let destino = try a.entrada(contaB, "1")
        let cortadas = a.lista.marcarRetomada(conta: contaB, orgs: [org], desde: Date(timeIntervalSince1970: 5), andamento: [])
        #expect(cortadas.isEmpty)
        #expect(try a.ler(destino)["interruptedByQuitAt"] == nil)
    }

    @Test func titulosDaContaSemRepetirOrdenados() throws {
        let a = try Ambiente(); defer { a.apagar() }
        try a.entrada(contaB, "1"); try a.entrada(contaB, "2")
        try a.entrada(contaB, em: "org-2", "1")
        try a.entrada(contaB, "4")
        let t = a.lista.titulos(conta: contaB, cli: ["cli-1", "cli-2", "cli-3"])
        #expect(t == ["conversa 1", "conversa 2"])
    }

    @Test func duasConversasComOMesmoTituloDaPastaSaoDuasEntradas() throws {
        let a = try Ambiente(); defer { a.apagar() }
        for id in ["1", "2"] {
            try a.escrever(#"{"sessionId":"local_\#(id)","cliSessionId":"cli-\#(id)","originCwd":"/x/proj"}"#,
                           em: a.caminho(contaB, "local_\(id).json"))
        }
        #expect(a.lista.titulos(conta: contaB, cli: ["cli-1", "cli-2"]) == ["proj", "proj"])
        #expect(a.lista.titulos(conta: contaB, cli: []) == [])
    }
}
