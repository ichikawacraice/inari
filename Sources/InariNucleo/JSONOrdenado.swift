import Foundation

/// Erros de leitura. Sem trecho do texto: o JSON pode conter segredo.
public enum ErroDeJSON: Error, Equatable {
    case invalido
    case naoEObjeto
    case formatoDesconhecido
}

/// JSON que preserva a ordem das chaves e o texto original dos números,
/// para reescrever o `config.json` do app sem mudar mais nada.
public indirect enum JSONOrdenado: Sendable, Equatable {
    case nulo
    case booleano(Bool)
    /// Texto original do número.
    case numero(String)
    case texto(String)
    case lista([JSONOrdenado])
    case objeto([(String, JSONOrdenado)])

    public enum Recuo: Sendable, Equatable {
        case tabulacao
        case espacos(Int)
        case compacto
    }

    public static func == (a: JSONOrdenado, b: JSONOrdenado) -> Bool {
        switch (a, b) {
        case (.nulo, .nulo): return true
        case let (.booleano(x), .booleano(y)): return x == y
        case let (.numero(x), .numero(y)): return x == y
        case let (.texto(x), .texto(y)): return x == y
        case let (.lista(x), .lista(y)): return x == y
        case let (.objeto(x), .objeto(y)):
            return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        default: return false
        }
    }

    // MARK: Acesso

    public subscript(chave: String) -> JSONOrdenado? {
        guard case let .objeto(pares) = self else { return nil }
        return pares.first { $0.0 == chave }?.1
    }

    public mutating func definir(_ chave: String, _ valor: JSONOrdenado) {
        guard case var .objeto(pares) = self else { return }
        if let i = pares.firstIndex(where: { $0.0 == chave }) {
            pares[i].1 = valor
        } else {
            pares.append((chave, valor))
        }
        self = .objeto(pares)
    }

    public mutating func remover(_ chave: String) {
        guard case var .objeto(pares) = self else { return }
        pares.removeAll { $0.0 == chave }
        self = .objeto(pares)
    }

    public var comoTexto: String? {
        if case let .texto(t) = self { return t }
        return nil
    }

    public var comoNumero: Double? {
        if case let .numero(t) = self { return Double(t) }
        return nil
    }

    // MARK: Leitura

    public static func ler(_ texto: String) throws(ErroDeJSON) -> JSONOrdenado {
        var leitor = Leitor(bytes: Array(texto.utf8))
        leitor.pularEspacos()
        let valor = try leitor.lerValor(profundidade: 0)
        leitor.pularEspacos()
        guard leitor.fim else { throw .invalido }
        return valor
    }

    public static func lerConferido(_ texto: String, recuo: Recuo) throws(ErroDeJSON) -> [(String, JSONOrdenado)] {
        let valor = try ler(texto)
        guard case let .objeto(pares) = valor else { throw .naoEObjeto }
        guard valor.texto(recuo: recuo).utf8.elementsEqual(texto.utf8) else { throw .formatoDesconhecido }
        return pares
    }

    public static func detectarRecuo(_ texto: String) -> Recuo {
        guard let valor = try? ler(texto) else { return .tabulacao }
        for candidato in [Recuo.tabulacao, .espacos(2), .espacos(4), .compacto]
        where valor.texto(recuo: candidato).utf8.elementsEqual(texto.utf8) {
            return candidato
        }
        return .tabulacao
    }

    // MARK: Escrita (igual a JSON.stringify(v, null, recuo))

    public func texto(recuo: Recuo) -> String {
        var saida = ""
        escrever(em: &saida, recuo: recuo, nivel: 0)
        return saida
    }

    private func escrever(em saida: inout String, recuo: Recuo, nivel: Int) {
        switch self {
        case .nulo: saida += "null"
        case let .booleano(b): saida += b ? "true" : "false"
        case let .numero(n): saida += n
        case let .texto(t): Self.escaparTexto(t, em: &saida)
        case let .lista(itens):
            if itens.isEmpty { saida += "[]"; return }
            saida += "["
            for (i, item) in itens.enumerated() {
                if i > 0 { saida += "," }
                Self.quebra(&saida, recuo, nivel + 1)
                item.escrever(em: &saida, recuo: recuo, nivel: nivel + 1)
            }
            Self.quebra(&saida, recuo, nivel)
            saida += "]"
        case let .objeto(pares):
            if pares.isEmpty { saida += "{}"; return }
            saida += "{"
            for (i, par) in pares.enumerated() {
                if i > 0 { saida += "," }
                Self.quebra(&saida, recuo, nivel + 1)
                Self.escaparTexto(par.0, em: &saida)
                if case .compacto = recuo { saida += ":" } else { saida += ": " }
                par.1.escrever(em: &saida, recuo: recuo, nivel: nivel + 1)
            }
            Self.quebra(&saida, recuo, nivel)
            saida += "}"
        }
    }

    private static func quebra(_ saida: inout String, _ recuo: Recuo, _ nivel: Int) {
        switch recuo {
        case .compacto: break
        case .tabulacao: saida += "\n" + String(repeating: "\t", count: nivel)
        case let .espacos(n): saida += "\n" + String(repeating: " ", count: max(0, min(n, 10)) * nivel)
        }
    }

    private static func escaparTexto(_ t: String, em saida: inout String) {
        saida += "\""
        for u in t.unicodeScalars {
            switch u {
            case "\"": saida += "\\\""
            case "\\": saida += "\\\\"
            case "\u{08}": saida += "\\b"
            case "\u{0C}": saida += "\\f"
            case "\n": saida += "\\n"
            case "\r": saida += "\\r"
            case "\t": saida += "\\t"
            default:
                if u.value < 0x20 {
                    let hex = String(u.value, radix: 16)
                    saida += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                } else {
                    saida.unicodeScalars.append(u)
                }
            }
        }
        saida += "\""
    }

    // MARK: Parser

    private struct Leitor {
        let bytes: [UInt8]
        var i = 0
        init(bytes: [UInt8]) { self.bytes = bytes }

        var fim: Bool { i >= bytes.count }
        var atual: UInt8? { i < bytes.count ? bytes[i] : nil }

        mutating func pularEspacos() {
            while let b = atual, b == 0x20 || b == 0x09 || b == 0x0A || b == 0x0D { i += 1 }
        }

        mutating func consumir(_ literal: String) throws(ErroDeJSON) {
            for b in literal.utf8 {
                guard atual == b else { throw .invalido }
                i += 1
            }
        }

        mutating func lerValor(profundidade: Int) throws(ErroDeJSON) -> JSONOrdenado {
            guard profundidade < 512, let b = atual else { throw .invalido }
            switch b {
            case UInt8(ascii: "n"): try consumir("null"); return .nulo
            case UInt8(ascii: "t"): try consumir("true"); return .booleano(true)
            case UInt8(ascii: "f"): try consumir("false"); return .booleano(false)
            case UInt8(ascii: "\""): return .texto(try lerTexto())
            case UInt8(ascii: "["): return try lerLista(profundidade)
            case UInt8(ascii: "{"): return try lerObjeto(profundidade)
            default: return try lerNumero()
            }
        }

        mutating func lerLista(_ profundidade: Int) throws(ErroDeJSON) -> JSONOrdenado {
            i += 1
            var itens: [JSONOrdenado] = []
            pularEspacos()
            if atual == UInt8(ascii: "]") { i += 1; return .lista(itens) }
            while true {
                pularEspacos()
                itens.append(try lerValor(profundidade: profundidade + 1))
                pularEspacos()
                switch atual {
                case UInt8(ascii: ","): i += 1
                case UInt8(ascii: "]"): i += 1; return .lista(itens)
                default: throw .invalido
                }
            }
        }

        mutating func lerObjeto(_ profundidade: Int) throws(ErroDeJSON) -> JSONOrdenado {
            i += 1
            var pares: [(String, JSONOrdenado)] = []
            pularEspacos()
            if atual == UInt8(ascii: "}") { i += 1; return .objeto(pares) }
            while true {
                pularEspacos()
                guard atual == UInt8(ascii: "\"") else { throw .invalido }
                let chave = try lerTexto()
                pularEspacos()
                guard atual == UInt8(ascii: ":") else { throw .invalido }
                i += 1
                pularEspacos()
                pares.append((chave, try lerValor(profundidade: profundidade + 1)))
                pularEspacos()
                switch atual {
                case UInt8(ascii: ","): i += 1
                case UInt8(ascii: "}"): i += 1; return .objeto(pares)
                default: throw .invalido
                }
            }
        }

        mutating func lerHex4() throws(ErroDeJSON) -> UInt32 {
            guard i + 4 <= bytes.count else { throw .invalido }
            var v: UInt32 = 0
            for _ in 0..<4 {
                let b = bytes[i]
                let d: UInt32
                switch b {
                case 0x30...0x39: d = UInt32(b - 0x30)
                case 0x41...0x46: d = UInt32(b - 0x41 + 10)
                case 0x61...0x66: d = UInt32(b - 0x61 + 10)
                default: throw .invalido
                }
                v = v * 16 + d
                i += 1
            }
            return v
        }

        mutating func lerTexto() throws(ErroDeJSON) -> String {
            i += 1 // aspas de abertura
            var buffer: [UInt8] = []
            while true {
                guard let b = atual else { throw .invalido }
                i += 1
                switch b {
                case UInt8(ascii: "\""):
                    return String(decoding: buffer, as: UTF8.self)
                case UInt8(ascii: "\\"):
                    guard let e = atual else { throw .invalido }
                    i += 1
                    switch e {
                    case UInt8(ascii: "\""): buffer.append(0x22)
                    case UInt8(ascii: "\\"): buffer.append(0x5C)
                    case UInt8(ascii: "/"): buffer.append(0x2F)
                    case UInt8(ascii: "b"): buffer.append(0x08)
                    case UInt8(ascii: "f"): buffer.append(0x0C)
                    case UInt8(ascii: "n"): buffer.append(0x0A)
                    case UInt8(ascii: "r"): buffer.append(0x0D)
                    case UInt8(ascii: "t"): buffer.append(0x09)
                    case UInt8(ascii: "u"):
                        var codigo = try lerHex4()
                        if (0xD800...0xDBFF).contains(codigo) {
                            guard atual == UInt8(ascii: "\\"), i + 1 < bytes.count,
                                  bytes[i + 1] == UInt8(ascii: "u") else { throw .invalido }
                            i += 2
                            let baixo = try lerHex4()
                            guard (0xDC00...0xDFFF).contains(baixo) else { throw .invalido }
                            codigo = 0x10000 + ((codigo - 0xD800) << 10) + (baixo - 0xDC00)
                        } else if (0xDC00...0xDFFF).contains(codigo) {
                            throw .invalido
                        }
                        guard let escalar = Unicode.Scalar(codigo) else { throw .invalido }
                        buffer.append(contentsOf: Array(String(Character(escalar)).utf8))
                    default: throw .invalido
                    }
                case 0..<0x20:
                    throw .invalido
                default:
                    buffer.append(b)
                }
            }
        }

        mutating func lerNumero() throws(ErroDeJSON) -> JSONOrdenado {
            let inicio = i
            if atual == UInt8(ascii: "-") { i += 1 }
            guard let primeiro = atual, (0x30...0x39).contains(primeiro) else { throw .invalido }
            if primeiro == 0x30 {
                i += 1
            } else {
                while let b = atual, (0x30...0x39).contains(b) { i += 1 }
            }
            if atual == UInt8(ascii: ".") {
                i += 1
                try digitos()
            }
            if atual == UInt8(ascii: "e") || atual == UInt8(ascii: "E") {
                i += 1
                if atual == UInt8(ascii: "+") || atual == UInt8(ascii: "-") { i += 1 }
                try digitos()
            }
            return .numero(String(decoding: bytes[inicio..<i], as: UTF8.self))
        }

        mutating func digitos() throws(ErroDeJSON) {
            guard let b = atual, (0x30...0x39).contains(b) else { throw .invalido }
            while let b = atual, (0x30...0x39).contains(b) { i += 1 }
        }
    }
}
