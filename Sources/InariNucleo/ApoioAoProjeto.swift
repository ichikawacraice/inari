import Foundation

/// Para onde vai o apoio ao projeto (INA-F58). Trocar link ou chave é só aqui.
public enum ApoioAoProjeto {
    public static let sponsors = URL(string: "https://github.com/sponsors/ichikawacraice")!
    /// Chave aleatória, só de recebimento: é feita para ser mostrada.
    public static let chavePix = "958e7deb-7a3b-4ebe-a67d-814492f398b7"
    /// O banco mostra o titular real da chave; isto é só o rótulo do código.
    static let nomeDoRecebedor = "INARI"
    static let cidadeDoRecebedor = "SAO PAULO"

    public static let pixCopiaECola = PixCopiaECola.montar(
        chave: chavePix, nome: nomeDoRecebedor, cidade: cidadeDoRecebedor)
}

/// BR Code estático (padrão EMV do Banco Central), sem valor: quem paga escolhe.
public enum PixCopiaECola {
    private static let polinomio: UInt16 = 0x1021
    private static let inicioDoCRC: UInt16 = 0xFFFF
    /// Id e tamanho do campo do CRC; entram na conta do próprio CRC.
    private static let prefixoDoCRC = "6304"

    public static func montar(chave: String, nome: String, cidade: String) -> String {
        let conta = campo("00", "br.gov.bcb.pix") + campo("01", chave)
        let corpo = [
            campo("00", "01"),
            campo("26", conta),
            campo("52", "0000"),
            campo("53", "986"),
            campo("58", "BR"),
            campo("59", nome),
            campo("60", cidade),
            campo("62", campo("05", "***")),
            prefixoDoCRC,
        ].joined()
        return corpo + String(format: "%04X", crc16(corpo))
    }

    /// CRC16-CCITT (inicial 0xFFFF, sem reflexão).
    public static func crc16(_ texto: String) -> UInt16 {
        texto.utf8.reduce(inicioDoCRC) { acumulado, byte in
            (0..<8).reduce(acumulado ^ (UInt16(byte) << 8)) { crc, _ in
                crc & 0x8000 != 0 ? (crc << 1) ^ polinomio : crc << 1
            }
        }
    }

    private static func campo(_ id: String, _ valor: String) -> String {
        id + String(format: "%02d", valor.utf8.count) + valor
    }
}

/// O lembrete raro da aba Ajustes: no máximo um a cada 30 dias, o primeiro 30 dias depois de começar a contar.
public enum LembreteDeApoio {
    public static let intervalo: TimeInterval = 30 * 86_400

    public enum Decisao: Equatable, Sendable {
        case mostrar, comecarAContar, nada
    }

    public static func decidir(ligado: Bool, ultimo: Date?, agora: Date, emReuniao: Bool) -> Decisao {
        guard ligado, !emReuniao else { return .nada }
        guard let ultimo else { return .comecarAContar }
        return agora.timeIntervalSince(ultimo) >= intervalo ? .mostrar : .nada
    }
}
