import CryptoKit
import Foundation
import Security

/// Assinatura de código do Inari e do `inari-cofre` (INA-F21, INA-F31). Sem a identidade local (ad hoc), não há
/// folha de certificado e o cofre fica desligado.
public enum Assinatura {
    public static let identificadorDoInari = "dev.ichikawa.inari"
    public static let identificadorDoCofre = "dev.ichikawa.inari.cofre"

    /// `identifier "<id>" and certificate leaf = H"<folha>"`: o requisito estável entre builds com a mesma identidade.
    public static func requisito(identificador: String, folha: String) -> String {
        "identifier \"\(identificador)\" and certificate leaf = H\"\(folha)\""
    }

    /// SHA-1 (hex minúsculo) do certificado folha que assina este processo; `nil` se ad hoc ou sem assinatura.
    public static func folhaPropria() -> String? {
        guard let info = informacaoPropria(),
              let certificados = info[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let folha = certificados.first
        else { return nil }
        let dados = SecCertificateCopyData(folha) as Data
        return Insecure.SHA1.hash(data: dados).map { String(format: "%02x", $0) }.joined()
    }

    /// O cdhash deste processo (hex minúsculo).
    public static func cdhashProprio() -> String? {
        guard let dados = informacaoPropria()?[kSecCodeInfoUnique as String] as? Data else { return nil }
        return dados.map { String(format: "%02x", $0) }.joined()
    }

    /// O processo vivo `pid` tem assinatura válida que satisfaz `requisito`.
    public static func processo(_ pid: pid_t, satisfaz requisito: String) -> Bool {
        guard let req = compilar(requisito) else { return false }
        var codigo: SecCode?
        let atributos = [kSecGuestAttributePid: NSNumber(value: pid)] as CFDictionary
        guard SecCodeCopyGuestWithAttributes(nil, atributos, [], &codigo) == errSecSuccess, let codigo else { return false }
        return SecCodeCheckValidity(codigo, [], req) == errSecSuccess
    }

    /// O arquivo em `url` tem assinatura válida (estrita) que satisfaz `requisito`.
    public static func arquivo(_ url: URL, satisfaz requisito: String) -> Bool {
        guard let req = compilar(requisito) else { return false }
        var estatico: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &estatico) == errSecSuccess, let estatico else { return false }
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
        return SecStaticCodeCheckValidity(estatico, flags, req) == errSecSuccess
    }

    private static func compilar(_ texto: String) -> SecRequirement? {
        var req: SecRequirement?
        guard SecRequirementCreateWithString(texto as CFString, [], &req) == errSecSuccess else { return nil }
        return req
    }

    private static func informacaoPropria() -> [String: Any]? {
        var codigo: SecCode?
        guard SecCodeCopySelf([], &codigo) == errSecSuccess, let codigo else { return nil }
        var estatico: SecStaticCode?
        guard SecCodeCopyStaticCode(codigo, [], &estatico) == errSecSuccess, let estatico else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(estatico, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
        else { return nil }
        return info as? [String: Any]
    }
}
