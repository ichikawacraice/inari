/// Um Inari por vez: o novo fecha os outros antes de abrir o canal. Com dois abertos, um segura o
/// `inari.sock` (e os avisos, com os ajustes lidos quando abriu) e o outro fica sem canal (INA-F9).
/// Devolve os processos do mesmo app que não são este.
public func outrasInstancias(_ pids: [Int32], atual: Int32) -> [Int32] {
    pids.filter { $0 != atual }
}
