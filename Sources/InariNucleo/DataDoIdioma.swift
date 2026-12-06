import Foundation
import Synchronization

/// Datas curtas na ordem do idioma vigente (INA-F90): `06/01` em português, `01/06` em inglês.
/// O mês e o dia vêm do formatador do locale, nunca de texto fixo: `06/01` em inglês leria como 1º de junho.
public func diaEMes(_ data: Date, fuso: TimeZone = .current, idioma: Idioma = IdiomaDoApp.vigente) -> String {
    formatarData(data, molde: "ddMM", fuso: fuso, idioma: idioma)
}

/// Dia da semana abreviado e dia/mês na ordem do idioma: `qua., 06/01` · `Wed, 01/06`.
public func diaDaSemanaEDiaEMes(_ data: Date, fuso: TimeZone = .current, idioma: Idioma = IdiomaDoApp.vigente) -> String {
    formatarData(data, molde: "EEEddMM", fuso: fuso, idioma: idioma)
}

private struct ChaveDeFormato: Hashable { let molde: String; let fuso: String; let idioma: Idioma }
private let formatosFeitos = Mutex<[ChaveDeFormato: DateFormatter]>([:])

/// Os formatadores se guardam por molde, fuso e idioma: a lista de entregues chama isto a cada redesenho.
private func formatarData(_ data: Date, molde: String, fuso: TimeZone, idioma: Idioma) -> String {
    let chave = ChaveDeFormato(molde: molde, fuso: fuso.identifier, idioma: idioma)
    return formatosFeitos.withLock { feitos in
        if let f = feitos[chave] { return f.string(from: data) }
        let f = DateFormatter()
        f.locale = idioma.locale
        f.timeZone = fuso
        f.setLocalizedDateFormatFromTemplate(molde)
        feitos[chave] = f
        return f.string(from: data)
    }
}
