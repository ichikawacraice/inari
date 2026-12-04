/// Quando o Inari precisa que o operador clique em "Permitir leitura": há contas, a chave guardada já foi tentada
/// na abertura e não voltou (sem chave, ou o macOS negou).
public enum PedidoDePermissao {
    public static func precisa(estado: EstadoDaChave, temContas: Bool, retomadaTentada: Bool) -> Bool {
        guard retomadaTentada, temContas else { return false }
        switch estado {
        case .negada(.semSecurity): return false // clicar não resolve: vale a mensagem própria
        case .sem, .negada: return true
        case .lendo, .pronta: return false
        }
    }
}
