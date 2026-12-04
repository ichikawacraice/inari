import CommonCrypto
import Foundation
import Testing
@testable import InariNucleo

@Suite struct CofreTests {
    private func derivar(_ senha: String) -> [UInt8] {
        var saida = [UInt8](repeating: 0, count: 16)
        let sal = Array("saltysalt".utf8)
        _ = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), senha, senha.utf8.count, sal, sal.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), 1003, &saida, saida.count)
        return saida
    }

    private func cifrar(_ texto: String, chave: [UInt8], prefixo: String = "v10") -> String {
        let entrada = Array(texto.utf8)
        let iv = [UInt8](repeating: 0x20, count: 16)
        var saida = [UInt8](repeating: 0, count: entrada.count + 16)
        var tamanho = 0
        _ = CCCrypt(
            CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
            chave, chave.count, iv, entrada, entrada.count, &saida, saida.count, &tamanho)
        return Data(Array(prefixo.utf8) + saida.prefix(tamanho)).base64EncodedString()
    }

    @Test func chaveConhecida() throws {
        let cifrado = cifrar("{\"x\":1}", chave: derivar("peanuts"))
        let chave = ChaveDoApp(senha: "peanuts")
        #expect(try decifrar(cifrado, com: chave) == "{\"x\":1}")
    }

    @Test func prefixoErrado() {
        let cifrado = cifrar("{\"x\":1}", chave: derivar("peanuts"), prefixo: "v11")
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar(cifrado, com: ChaveDoApp(senha: "peanuts")) }
    }

    @Test func base64Invalido() {
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar("%%%não é base64%%%", com: ChaveDoApp(senha: "peanuts")) }
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar("", com: ChaveDoApp(senha: "peanuts")) }
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar("djEw", com: ChaveDoApp(senha: "peanuts")) }
    }

    @Test func chaveErrada() {
        let cifrado = cifrar("{\"x\":1}", chave: derivar("peanuts"))
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar(cifrado, com: ChaveDoApp(senha: "outra")) }
    }

    @Test func chaveDescartadaFicaVazia() {
        var chave = ChaveDoApp(senha: "peanuts")
        #expect(!chave.vazia)
        chave.descartar()
        #expect(chave.vazia)
        let cifrado = cifrar("x", chave: derivar("peanuts"))
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar(cifrado, com: chave) }
    }

    @Test func descricaoNaoMostraSegredo() {
        let chave = ChaveDoApp(senha: "peanuts")
        for texto in [String(describing: chave), String(reflecting: chave), "\(chave)"] {
            #expect(texto == "ChaveDoApp(…)")
            #expect(!texto.contains("peanuts"))
        }
    }

    // MARK: tokenDaConta

    private let agora = Date(timeIntervalSince1970: 1_000_000)
    private var ms: Double { agora.timeIntervalSince1970 * 1000 }

    private func json(_ cache: [String: Any]) -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: cache), as: UTF8.self)
    }

    private func entrada(_ token: String, _ expira: Double, extra: [String: Any] = [:]) -> [String: Any] {
        ["token": token, "expiresAt": expira].merging(extra) { a, _ in a }
    }

    @Test func tokenEscolheOMaiorNaoVencido() throws {
        let cache = json([
            "acct:A|org-1|user:profile": entrada("curto", ms + 1000),
            "acct:A|org-2|user:profile user:inference": entrada("longo", ms + 9000),
            "acct:A|org-3|user:profile": entrada("vencido", ms - 1),
            "acct:A|org-4|user:inference": entrada("sem-escopo", ms + 99_000),
            "acct:B|org-1|user:profile": entrada("de-outra-conta", ms + 99_000),
        ])
        #expect(try tokenDaConta(cache, conta: "A", agora: agora) == "longo")
        #expect(try tokenDaConta(cache, conta: "B", agora: agora) == "de-outra-conta")
        #expect(try tokenDaConta(cache, conta: "C", agora: agora) == nil)
        #expect(try tokenDaConta(cache, conta: "A", agora: agora.addingTimeInterval(10)) == nil)
    }

    @Test func tokenCasosLimite() throws {
        #expect(try tokenDaConta("{}", conta: "A", agora: agora) == nil)
        #expect(throws: ErroDoCofre.naoDecifrou) { try tokenDaConta("não é json", conta: "A", agora: agora) }
        #expect(throws: ErroDoCofre.naoDecifrou) { try tokenDaConta("[1,2]", conta: "A", agora: agora) }
        #expect(throws: ErroDoCofre.naoDecifrou) { try tokenDaConta("", conta: "A", agora: agora) }
        #expect(try tokenDaConta(json(["acct:A|x|user:profile": entrada("", ms + 1)]), conta: "A", agora: agora) == nil)
        #expect(try tokenDaConta(json(["acct:A|x|user:profile": entrada("t", ms)]), conta: "A", agora: agora) == nil)
        #expect(try tokenDaConta(json(["acct:A|x|user:profile": "texto"]), conta: "A", agora: agora) == nil)
    }

    @Test func tokenEscopoEmListaOuTexto() throws {
        let lista = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scopes": ["user:profile"]])])
        #expect(try tokenDaConta(lista, conta: "A", agora: agora) == "t")
        let texto = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scope": "a,user:profile b"])])
        #expect(try tokenDaConta(texto, conta: "A", agora: agora) == "t")
        let sem = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scope": "user:inference"])])
        #expect(try tokenDaConta(sem, conta: "A", agora: agora) == nil)
    }

    @Test func tokenEscopoComoNaReferencia() throws {
        let lista = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scope": ["user:profile"]])])
        #expect(try tokenDaConta(lista, conta: "A", agora: agora) == "t")
        let texto = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scopes": "a user:profile"])])
        #expect(try tokenDaConta(texto, conta: "A", agora: agora) == "t")
        let quebra = json(["acct:A|x|y": entrada("t", ms + 1, extra: ["scopes": "a\nuser:profile"])])
        #expect(try tokenDaConta(quebra, conta: "A", agora: agora) == "t")
    }

    @Test func tokenEmpateDesempataPeloMenorNomeDeChave() throws {
        let cache = json([
            "acct:A|b|user:profile": entrada("do-b", ms + 5),
            "acct:A|a|user:profile": entrada("do-a", ms + 5),
            "acct:A|c|user:profile": entrada("do-c", ms + 5),
        ])
        for _ in 0..<30 { #expect(try tokenDaConta(cache, conta: "A", agora: agora) == "do-a") }
    }

    // MARK: PKCS7 conferido à mão

    @Test(arguments: [
        "djEwi7KEGMi7ybwF/aUfUrXX6A==",  // último byte 65
        "djEwtsbjde8uqhaPljR/AgFS+w==",  // padding inconsistente
        "djEwlhJNncTOvtd5I/ZRVBCtoQ==",  // UTF-8 inválido com padding certo
    ])
    func paddingOuTextoInvalido(_ base64: String) {
        #expect(throws: ErroDoCofre.naoDecifrou) { try decifrar(base64, com: ChaveDoApp(senha: "peanuts")) }
    }

    @Test func tamanhoNaoMultiploDe16() {
        let dados = Data("v10".utf8) + Data(repeating: 1, count: 17)
        #expect(throws: ErroDoCofre.naoDecifrou) {
            try decifrar(dados.base64EncodedString(), com: ChaveDoApp(senha: "peanuts"))
        }
    }

    // MARK: vetor do Node

    @Test func vetorFixoDoNode() throws {
        let chave = ChaveDoApp(senha: "peanuts")
        let hex = chave.bytesParaTeste().map { String(format: "%02x", $0) }.joined()
        #expect(hex == "d9a09d499b4e1b7461f28e67972c6dbd")
        #expect(try decifrar("djEwRzoigLjH9WJw2/4XdBdrqg==", com: chave) == "{\"x\":1}")
    }

    // MARK: zeragem e espelho

    @Test func descartarEmUmaCopiaEsvaziaTodas() {
        var a = ChaveDoApp(senha: "peanuts")
        let b = a
        a.descartar()
        #expect(b.vazia)
        #expect(a.vazia)
    }

    @Test func espelhoNaoTemFilhosNemMostraBytes() {
        let chave = ChaveDoApp(senha: "peanuts")
        #expect(Mirror(reflecting: chave).children.isEmpty)
        var texto = ""
        dump(chave, to: &texto)
        let hex = chave.bytesParaTeste().map { String(format: "%02x", $0) }.joined()
        #expect(!texto.contains(hex))
        #expect(!texto.contains("peanuts"))
        #expect(!texto.contains("217"))  // 0xd9, primeiro byte, em decimal
    }
}

// MARK: SenhaPorSecurity (só executáveis do sistema, nunca o `security`)

private final class PidObservado: @unchecked Sendable {
    private let trava = NSLock()
    private var valor: Int32 = 0
    func guardar(_ pid: Int32) { trava.lock(); valor = pid; trava.unlock() }
    var pid: Int32 { trava.lock(); defer { trava.unlock() }; return valor }

    /// Espera até 3 s o processo sumir (kill 0 devolve ESRCH).
    func morreu() async -> Bool {
        let p = pid
        guard p > 0 else { return false }
        for _ in 0..<60 {
            if kill(p, 0) != 0 && errno == ESRCH { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }
}

@Suite struct SenhaPorSecurityTests {
    private func fonte(_ exe: String, _ args: [String], prazo: Duration = .seconds(60), pid: PidObservado? = nil) -> SenhaPorSecurity {
        var f = SenhaPorSecurity(executavel: URL(fileURLWithPath: exe), argumentos: args, prazo: prazo)
        if let pid { f.aoIniciar = { pid.guardar($0) } }
        return f
    }

    @Test(.timeLimit(.minutes(1))) func prazoVenceMataOProcesso() async {
        let pid = PidObservado()
        let f = fonte("/bin/sleep", ["30"], prazo: .seconds(1), pid: pid)
        await #expect(throws: ErroDoCofre.semResposta) { try await f.lerSenha() }
        #expect(await pid.morreu())
    }

    @Test(.timeLimit(.minutes(1))) func cancelamentoMataOProcesso() async {
        let pid = PidObservado()
        let f = fonte("/bin/sleep", ["30"], pid: pid)
        let tarefa = Task<String, any Error> { try await f.lerSenha() }
        try? await Task.sleep(for: .milliseconds(300))
        tarefa.cancel()
        let resultado = await tarefa.result
        if case .failure(let erro) = resultado {
            #expect(erro as? ErroDoCofre == .semResposta)
        } else {
            Issue.record("devia ter falhado")
        }
        #expect(await pid.morreu())
    }

    @Test(.timeLimit(.minutes(1))) func saidaNormalSemNovaLinha() async throws {
        #expect(try await fonte("/bin/echo", ["abc"]).lerSenha() == "abc")
    }

    @Test(.timeLimit(.minutes(1))) func saidaGrandeNaoTravaOProcesso() async throws {
        // 1 MB passa do buffer do pipe (64 KB): sem leitura em paralelo o processo nunca terminaria.
        let texto = try await fonte("/usr/bin/head", ["-c", "1000000", "/dev/zero"], prazo: .seconds(20)).lerSenha()
        #expect(texto.utf8.count == 1_000_000)
    }

    @Test(.timeLimit(.minutes(1))) func statusDiferenteDeZeroNega() async {
        await #expect(throws: ErroDoCofre.negou) { try await fonte("/usr/bin/false", []).lerSenha() }
    }

    @Test(.timeLimit(.minutes(1))) func executavelInexistente() async {
        await #expect(throws: ErroDoCofre.semSecurity) {
            try await fonte("/nao/existe/security", []).lerSenha()
        }
    }
}
