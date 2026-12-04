import Foundation
import InariNucleo
import Security

// O cofre da chave das cotas (INA-F31). Fica instalado fora do app e só muda quando `AjudanteDoCofre.versao`
// sobe, então o item do Keychain que ele grava continua legível sem aviso entre os rebuilds do Inari.
// Só atende um processo pai assinado como o Inari, com o mesmo certificado que assina este binário.
// Uso: `inari-cofre ler` (chave em hex na saída) · `inari-cofre guardar` (chave em hex na entrada) · `inari-cofre apagar`.

enum Saida: Int32 {
    case ok = 0, nada = 1, recusado = 2, uso = 64
}

func sair(_ s: Saida) -> Never { exit(s.rawValue) }

let servico = "dev.ichikawa.inari.chave-das-cotas"

// Nunca abrir aviso: o item que não se lê em silêncio é como se não existisse.
SecKeychainSetUserInteractionAllowed(false)

let argumentos = CommandLine.arguments
guard argumentos.count == 2 else { sair(.uso) }
guard let folha = Assinatura.folhaPropria(), let cdhash = Assinatura.cdhashProprio() else { sair(.recusado) }
let doInari = Assinatura.requisito(identificador: Assinatura.identificadorDoInari, folha: folha)
guard Assinatura.processo(getppid(), satisfaz: doInari) else { sair(.recusado) }

/// Uma conta por binário: o item de uma versão velha (que este não lê sem aviso) não impede gravar o novo.
let conta = "chave-\(cdhash)"
let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: servico]
var meu = base
meu[kSecAttrAccount as String] = conta

/// Apaga, sem aviso, os itens das outras versões que o Keychain deixar.
@MainActor func apagarOutras() {
    var busca = base
    busca[kSecReturnAttributes as String] = true
    busca[kSecMatchLimit as String] = kSecMatchLimitAll
    var resultado: CFTypeRef?
    guard SecItemCopyMatching(busca as CFDictionary, &resultado) == errSecSuccess,
          let itens = resultado as? [[String: Any]]
    else { return }
    for item in itens {
        guard let outra = item[kSecAttrAccount as String] as? String, outra != conta else { continue }
        var alvo = base
        alvo[kSecAttrAccount as String] = outra
        SecItemDelete(alvo as CFDictionary)
    }
}

switch argumentos[1] {
case "ler":
    var busca = meu
    busca[kSecReturnData as String] = true
    busca[kSecMatchLimit as String] = kSecMatchLimitOne
    var resultado: CFTypeRef?
    guard SecItemCopyMatching(busca as CFDictionary, &resultado) == errSecSuccess,
          var dados = resultado as? Data
    else { sair(.nada) }
    defer { dados.resetBytes(in: 0..<dados.count) }
    guard dados.count == FormatoDaChave.tamanho else { sair(.nada) }
    var texto = dados.withUnsafeBytes { FormatoDaChave.hex($0.bindMemory(to: UInt8.self)) }
    FileHandle.standardOutput.write(Data(texto))
    for i in texto.indices { texto[i] = 0 }
    sair(.ok)

case "guardar":
    var entrada = FileHandle.standardInput.readDataToEndOfFile()
    defer { entrada.resetBytes(in: 0..<entrada.count) }
    guard var bytes = FormatoDaChave.bytes(hex: [UInt8](entrada)) else { sair(.nada) }
    var dados = Data(bytes)
    for i in bytes.indices { bytes[i] = 0 }
    defer { dados.resetBytes(in: 0..<dados.count) }
    SecItemDelete(meu as CFDictionary)
    var novo = meu
    novo[kSecValueData as String] = dados
    novo[kSecAttrLabel as String] = "Inari: chave das cotas"
    let situacao = SecItemAdd(novo as CFDictionary, nil)
    apagarOutras()
    sair(situacao == errSecSuccess ? .ok : .nada)

case "apagar":
    SecItemDelete(meu as CFDictionary)
    apagarOutras()
    sair(.ok)

default:
    sair(.uso)
}
