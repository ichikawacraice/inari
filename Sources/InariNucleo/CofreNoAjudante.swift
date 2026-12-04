import Foundation

/// A chave em texto para o ajudante: 32 dígitos hex minúsculos e `\n`. Só bytes ASCII, que quem chama zera.
public enum FormatoDaChave {
    private static let digitos = Array("0123456789abcdef".utf8)
    public static let tamanho = 16

    public static func hex(_ bytes: UnsafeBufferPointer<UInt8>) -> [UInt8] {
        var saida: [UInt8] = []
        saida.reserveCapacity(bytes.count * 2 + 1)
        for b in bytes {
            saida.append(digitos[Int(b >> 4)])
            saida.append(digitos[Int(b & 0x0f)])
        }
        saida.append(UInt8(ascii: "\n"))
        return saida
    }

    /// Exatamente 32 dígitos hex (maiúsculos ou minúsculos), com ou sem um `\n` no fim; o resto é `nil`.
    public static func bytes(hex texto: [UInt8]) -> [UInt8]? {
        var corpo = texto[...]
        if corpo.last == UInt8(ascii: "\n") { corpo = corpo.dropLast() }
        guard corpo.count == tamanho * 2 else { return nil }
        var saida = [UInt8](repeating: 0, count: tamanho)
        var i = corpo.startIndex
        for n in 0..<tamanho {
            guard let alto = valor(corpo[i]), let baixo = valor(corpo[i + 1]) else {
                for j in saida.indices { saida[j] = 0 }
                return nil
            }
            saida[n] = alto << 4 | baixo
            i += 2
        }
        return saida
    }

    private static func valor(_ c: UInt8) -> UInt8? {
        switch c {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): c - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): c - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): c - UInt8(ascii: "A") + 10
        default: nil
        }
    }
}

/// O cofre real (INA-F31): fala com o ajudante fixo `inari-cofre`, o único que toca o item no Keychain.
/// A chave vai pela entrada e volta pela saída do processo, nunca por argumento. Qualquer falha = sem chave.
public struct CofreNoAjudante: CofreDaChave {
    let executavel: URL
    let prazo: Duration

    public init(executavel: URL, prazo: Duration = .seconds(10)) {
        self.executavel = executavel
        self.prazo = prazo
    }

    public func ler() async -> ChaveDoApp? {
        guard case .terminou(0, var saida) = await executarComPrazo(executavel, ["ler"], prazo: prazo) else { return nil }
        defer { saida.resetBytes(in: 0..<saida.count) }
        var texto = [UInt8](saida)
        defer { for i in texto.indices { texto[i] = 0 } }
        guard var bytes = FormatoDaChave.bytes(hex: texto) else { return nil }
        defer { for i in bytes.indices { bytes[i] = 0 } }
        return ChaveDoApp(bytes: bytes)
    }

    @discardableResult public func guardar(_ chave: ChaveDoApp) async -> Bool {
        var texto = chave.comBytes { FormatoDaChave.hex($0) }
        guard texto.count == FormatoDaChave.tamanho * 2 + 1 else { return false }
        var entrada = Data(texto)
        for i in texto.indices { texto[i] = 0 }
        defer { entrada.resetBytes(in: 0..<entrada.count) }
        guard case .terminou(0, _) = await executarComPrazo(executavel, ["guardar"], entrada: entrada, prazo: prazo) else {
            return false
        }
        return true
    }

    public func apagar() async {
        _ = await executarComPrazo(executavel, ["apagar"], prazo: prazo)
    }
}

/// Instala o `inari-cofre` fora do app, para ele não mudar a cada rebuild (o Keychain prende o item ao binário).
public enum AjudanteDoCofre {
    /// Suba quando o código do `inari-cofre` mudar: o novo é instalado ao lado do velho e o `CofreComMigracao`
    /// passa a chave do velho ao novo sem aviso; só depois o velho some (INA-F39).
    public static let versao = 1
    static let prefixo = "inari-cofre-v"

    /// `pasta/inari-cofre-v<versao>`: instala `origem` se faltar ou se `confere` recusar a cópia instalada,
    /// e mantém as outras versões (quem migra a chave delas é o `CofreComMigracao`). `nil` se a origem não confere ou a cópia falhou.
    public static func instalar(origem: URL, pasta: URL, versao: Int = versao, confere: (URL) -> Bool) -> URL? {
        let gestor = FileManager.default
        let destino = pasta.appending(path: "\(prefixo)\(versao)", directoryHint: .notDirectory)
        if gestor.fileExists(atPath: destino.path), confere(destino) { return destino }
        guard confere(origem),
              (try? gestor.createDirectory(
                  at: pasta, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])) != nil
        else { return nil }
        let temporario = pasta.appending(path: ".\(UUID().uuidString).tmp", directoryHint: .notDirectory)
        do {
            try gestor.copyItem(at: origem, to: temporario)
            try gestor.setAttributes([.posixPermissions: 0o700], ofItemAtPath: temporario.path)
        } catch {
            try? gestor.removeItem(at: temporario)
            return nil
        }
        guard rename(temporario.path, destino.path) == 0 else {
            try? gestor.removeItem(at: temporario)
            return nil
        }
        return confere(destino) ? destino : nil
    }

    /// Os `inari-cofre-v<N>` com N inteiro diferente de `versao`, do N maior para o menor (nome sem inteiro fica fora).
    public static func outras(em pasta: URL, menos versao: Int = versao) -> [URL] {
        let nomes = (try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? []
        return nomes
            .compactMap { nome -> (Int, String)? in
                guard nome.hasPrefix(prefixo), let n = Int(nome.dropFirst(prefixo.count)), n != versao else { return nil }
                return (n, nome)
            }
            .sorted { $0.0 > $1.0 }
            .map { pasta.appending(path: $0.1, directoryHint: .notDirectory) }
    }

    public static func apagarOutras(em pasta: URL, menos versao: Int = versao) {
        for url in outras(em: pasta, menos: versao) { try? FileManager.default.removeItem(at: url) }
    }
}
