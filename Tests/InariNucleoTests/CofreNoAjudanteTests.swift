import Foundation
import Testing
@testable import InariNucleo

/// Scripts de shell no lugar do `inari-cofre`: nenhum teste toca o Keychain real.
private struct Pasta {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    init() { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
    func script(_ corpo: String) throws -> URL {
        let arquivo = url.appendingPathComponent("ajudante-\(UUID().uuidString).sh")
        try "#!/bin/sh\n\(corpo)\n".write(to: arquivo, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: arquivo.path)
        return arquivo
    }
    func ler(_ nome: String) -> String? { try? String(contentsOf: url.appendingPathComponent(nome), encoding: .utf8) }
    func escrever(_ nome: String, _ texto: String) throws {
        try texto.write(to: url.appendingPathComponent(nome), atomically: true, encoding: .utf8)
    }
    func apagar() { try? FileManager.default.removeItem(at: url) }
}

private let hexDe0a15 = "000102030405060708090a0b0c0d0e0f"

@Suite struct CofreNoAjudanteTests {
    @Test(.timeLimit(.minutes(1))) func lerDevolveOsDezesseisBytes() async throws {
        let p = Pasta(); defer { p.apagar() }
        let cofre = CofreNoAjudante(executavel: try p.script("[ \"$1\" = ler ] && echo \(hexDe0a15)"))
        let chave = try #require(await cofre.ler())
        #expect(chave.comBytes { Array($0) } == Array(0..<16))
    }

    @Test(.timeLimit(.minutes(1))) func lerSemChaveOuSaidaTortaEhNil() async throws {
        let p = Pasta(); defer { p.apagar() }
        for corpo in ["exit 1", "echo xyz", "echo \(hexDe0a15.dropLast(2))", "echo \(hexDe0a15)00", "echo \(hexDe0a15); exit 2"] {
            #expect(await CofreNoAjudante(executavel: try p.script(corpo)).ler() == nil, "\(corpo)")
        }
        #expect(await CofreNoAjudante(executavel: p.url.appendingPathComponent("nao-existe")).ler() == nil)
    }

    @Test(.timeLimit(.minutes(1))) func guardarMandaAChavePelaEntrada() async throws {
        let p = Pasta(); defer { p.apagar() }
        let cofre = CofreNoAjudante(executavel: try p.script("echo \"$1\" > '\(p.url.path)/recebido'; cat >> '\(p.url.path)/recebido'"))
        await cofre.guardar(ChaveDoApp(bytes: Array(0..<16)))
        #expect(p.ler("recebido") == "guardar\n\(hexDe0a15)\n")
    }

    @Test(.timeLimit(.minutes(1))) func guardarDevolveVerdadeiroSoComSaidaZero() async throws {
        let p = Pasta(); defer { p.apagar() }
        let chave = ChaveDoApp(bytes: Array(0..<16))
        #expect(await CofreNoAjudante(executavel: try p.script("cat >/dev/null; exit 0")).guardar(chave) == true)
        #expect(await CofreNoAjudante(executavel: try p.script("cat >/dev/null; exit 1")).guardar(chave) == false)
        #expect(await CofreNoAjudante(executavel: p.url.appendingPathComponent("nao-existe")).guardar(chave) == false)
    }

    @Test(.timeLimit(.minutes(1))) func apagarChamaOAjudante() async throws {
        let p = Pasta(); defer { p.apagar() }
        let cofre = CofreNoAjudante(executavel: try p.script("echo \"$1\" > '\(p.url.path)/recebido'"))
        await cofre.apagar()
        #expect(p.ler("recebido") == "apagar\n")
    }
}

@Suite struct InstalacaoDoAjudanteTests {
    private func origem(_ p: Pasta) throws -> URL {
        try p.escrever("origem", "NOVO")
        return p.url.appendingPathComponent("origem")
    }

    @Test func instalaQuandoFaltaNaPastaFechada() throws {
        let p = Pasta(); defer { p.apagar() }
        let pasta = p.url.appendingPathComponent("dados")
        let instalado = try #require(AjudanteDoCofre.instalar(origem: try origem(p), pasta: pasta, versao: 3) { _ in true })
        #expect(instalado.lastPathComponent == "inari-cofre-v3")
        #expect(try String(contentsOf: instalado, encoding: .utf8) == "NOVO")
        let pastaAttr = try FileManager.default.attributesOfItem(atPath: pasta.path)
        #expect((pastaAttr[.posixPermissions] as? Int) == 0o700)
        let attr = try FileManager.default.attributesOfItem(atPath: instalado.path)
        #expect((attr[.posixPermissions] as? Int) == 0o700)
    }

    @Test func naoRecopiaAInstaladaQueConfere() throws {
        let p = Pasta(); defer { p.apagar() }
        try p.escrever("inari-cofre-v3", "VELHO")
        let instalado = AjudanteDoCofre.instalar(origem: try origem(p), pasta: p.url, versao: 3) { _ in true }
        #expect(instalado.map { try? String(contentsOf: $0, encoding: .utf8) } == "VELHO")
    }

    @Test func recopiaAInstaladaQueNaoConfere() throws {
        let p = Pasta(); defer { p.apagar() }
        try p.escrever("inari-cofre-v3", "TROCADO")
        let instalado = AjudanteDoCofre.instalar(origem: try origem(p), pasta: p.url, versao: 3) {
            $0.lastPathComponent != "inari-cofre-v3" || (try? String(contentsOf: $0, encoding: .utf8)) == "NOVO"
        }
        #expect(instalado.map { try? String(contentsOf: $0, encoding: .utf8) } == "NOVO")
    }

    @Test func instalarMantemAsOutrasVersoes() throws {
        let p = Pasta(); defer { p.apagar() }
        try p.escrever("inari-cofre-v2", "ANTIGO")
        _ = AjudanteDoCofre.instalar(origem: try origem(p), pasta: p.url, versao: 3) { _ in true }
        #expect(p.ler("inari-cofre-v2") == "ANTIGO")
        #expect(p.ler("inari-cofre-v3") == "NOVO")
    }

    @Test func outrasListaDaMaiorParaAMenor() throws {
        let p = Pasta(); defer { p.apagar() }
        for nome in ["inari-cofre-v1", "inari-cofre-v4", "inari-cofre-v3", "inari-cofre-vX", "outro"] {
            try p.escrever(nome, "x")
        }
        let nomes = AjudanteDoCofre.outras(em: p.url, menos: 3).map(\.lastPathComponent)
        #expect(nomes == ["inari-cofre-v4", "inari-cofre-v1"])
    }

    @Test func apagarOutrasDeixaSoAAtual() throws {
        let p = Pasta(); defer { p.apagar() }
        for nome in ["inari-cofre-v1", "inari-cofre-v4", "inari-cofre-v3"] { try p.escrever(nome, "x") }
        AjudanteDoCofre.apagarOutras(em: p.url, menos: 3)
        #expect(p.ler("inari-cofre-v1") == nil)
        #expect(p.ler("inari-cofre-v4") == nil)
        #expect(p.ler("inari-cofre-v3") == "x")
    }

    @Test func origemQueNaoConfereNaoInstala() throws {
        let p = Pasta(); defer { p.apagar() }
        let o = try origem(p)
        #expect(AjudanteDoCofre.instalar(origem: o, pasta: p.url, versao: 3) { $0 != o } == nil)
        #expect(p.ler("inari-cofre-v3") == nil)
    }
}
