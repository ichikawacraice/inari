import InariNucleo
import SwiftUI

/// Aba Lojinha da ilha (INA-F79): a pessoa veste a raposinha no provador, guarda roupas e, com duas ou mais, ela reveza.
struct LojinhaView: View {
    let modelo: ModeloDoApp
    let modo: ModoDaIlha

    private static let ladoDoBotao: CGFloat = 44
    private static let ladoDaRoupa: CGFloat = 52

    private var medidas: MedidasDaIlha { .de(modo == .compacto ? .normal : modo) }
    /// O provador é o look vestido.
    private var vestido: [Acessorio] { modelo.humor.look?.pecas ?? [] }
    private var colunas: [GridItem] { [GridItem(.adaptive(minimum: Self.ladoDoBotao), spacing: 6)] }

    private var data: DataComemorativa? {
        CalendarioDeDatas.ativa(
            em: modelo.diaDaLojinha, calendario: .current, disponiveis: RaposinhaView.acessoriosComArte)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let data { linhaDaData(data) }
            provador
            minhasRoupas
        }
    }

    // MARK: - Data

    private func linhaDaData(_ data: DataComemorativa) -> some View {
        var vistas = Set<Acessorio>()
        let pecas = (data.pecas + data.extras).filter { RaposinhaView.acessoriosComArte.contains($0) && vistas.insert($0).inserted }
        return VStack(alignment: .leading, spacing: 6) {
            titulo(tr("Tema da época: \(data.nomeLegivel)", "Seasonal theme: \(data.nomeLegivel)"))
            LazyVGrid(columns: colunas, alignment: .leading, spacing: 6) {
                ForEach(pecas, id: \.self) { botaoDaPeca($0) }
            }
        }
    }

    // MARK: - Provador

    private var provador: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                titulo(tr("Provador", "Fitting Room"))
                Spacer(minLength: 4)
                Button(tr("Sem nada", "Nothing")) { modelo.vestirNaLojinha([]) }
                    .buttonStyle(BotaoContorno(altura: medidas.botao))
                    .disabled(vestido.isEmpty)
            }
            ForEach(Encaixe.allCases, id: \.self) { encaixe in
                let pecas = Acessorio.allCases.filter {
                    $0.encaixe == encaixe && RaposinhaView.acessoriosComArte.contains($0)
                }
                if !pecas.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(nome(do: encaixe)).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                        LazyVGrid(columns: colunas, alignment: .leading, spacing: 6) {
                            ForEach(pecas, id: \.self) { botaoDaPeca($0) }
                        }
                    }
                }
            }
        }
    }

    private func botaoDaPeca(_ peca: Acessorio) -> some View {
        let veste = vestido.contains(peca)
        let cabe = Provador.cabe(peca, em: vestido)
        let maximo = RegrasDeEncaixe.maximoDePecas
        return Button { modelo.vestirNaLojinha(Provador.alternar(peca, em: vestido)) } label: {
            miniatura([peca], lado: Self.ladoDoBotao)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(veste ? Paleta.laranja : Paleta.trilho, lineWidth: veste ? 2 : 1))
        }
        .buttonStyle(.plain)
        .opacity(cabe ? 1 : 0.35)
        .disabled(!cabe)
        .help(cabe ? peca.nomeNaLojinha : tr("Até \(maximo) peças", "Up to \(maximo) pieces"))
        .accessibilityLabel(peca.nomeNaLojinha)
        .accessibilityAddTraits(veste ? .isSelected : [])
    }

    // MARK: - Minhas roupas

    private var minhasRoupas: some View {
        let roupas = modelo.armario.roupas
        let jaGuardada = roupas.contains(Roupa(pecas: vestido))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                titulo(tr("Minhas roupas", "My Outfits"))
                Spacer(minLength: 4)
                Button(tr("Guardar roupa", "Save outfit")) { modelo.guardarRoupa() }
                    .buttonStyle(BotaoCheio(altura: medidas.botao))
                    .disabled(vestido.isEmpty || jaGuardada)
            }
            if !roupas.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.ladoDaRoupa), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(roupas, id: \.self) { botaoDaRoupa($0) }
                }
            }
            Text(tr("Com duas ou mais roupas guardadas, a Inari alterna entre elas.", "Inari rotates between two or more saved outfits."))
                .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
        }
    }

    private func botaoDaRoupa(_ roupa: Roupa) -> some View {
        let veste = Roupa(pecas: vestido) == roupa
        let nomes = roupa.pecas.map(\.nomeNaLojinha).joined(separator: ", ")
        return Button { modelo.vestirNaLojinha(roupa.pecas) } label: {
            miniatura(roupa.pecas, lado: Self.ladoDaRoupa)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(veste ? Paleta.laranja : Paleta.trilho, lineWidth: veste ? 2 : 1))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button { modelo.tirarRoupa(roupa) } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Paleta.texto, Paleta.preto)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .offset(x: 10, y: -10)
            .accessibilityLabel(tr("Tirar da lista: \(nomes)", "Remove from list: \(nomes)"))
            .help(tr("Tirar da lista", "Remove from list"))
        }
        .help(nomes)
        .accessibilityLabel(roupa.pecas.map(\.nomeNaLojinha).joined(separator: ", "))
        .accessibilityAddTraits(veste ? .isSelected : [])
    }

    // MARK: - Peças

    private func miniatura(_ pecas: [Acessorio], lado: CGFloat) -> some View {
        Group {
            if let imagem = MiniaturaDaPeca.imagem(pecas) {
                Image(decorative: imagem, scale: 1).resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .frame(width: lado, height: lado)
        .background(Paleta.preto, in: RoundedRectangle(cornerRadius: 8))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func titulo(_ texto: String) -> some View {
        Text(texto).font(.system(size: 11, weight: .semibold)).foregroundStyle(Paleta.secundario)
    }

    private func nome(do encaixe: Encaixe) -> String {
        switch encaixe {
        case .pescoco: tr("Pescoço", "Neck")
        case .boca: tr("Boca", "Mouth")
        case .olhos: tr("Olhos", "Eyes")
        case .ouvidos: tr("Ouvidos", "Ears")
        case .topo: tr("Cabeça", "Head")
        case .orelha: tr("Orelha", "Ear")
        }
    }
}

private extension Acessorio {
    /// Nome legível da peça (o `switch` exaustivo obriga peça nova a ter nome).
    var nomeNaLojinha: String {
        switch self {
        case .fone: tr("Fone de ouvido", "Headphones")
        case .oculos: tr("Óculos de leitura", "Reading glasses")
        case .coroa: tr("Coroa", "Crown")
        case .gorro: tr("Gorro de dormir", "Nightcap")
        case .gorroDeNatal: tr("Gorro de Natal", "Santa hat")
        case .oculosEscuros: tr("Óculos escuros", "Sunglasses")
        case .laco: tr("Laço", "Bow")
        case .cachecol: tr("Cachecol", "Scarf")
        case .flor: tr("Flor", "Flower")
        case .bone: tr("Boné", "Cap")
        case .tiara: tr("Tiara de estrelas", "Star tiara")
        case .chapeuDeBruxa: tr("Chapéu de bruxa", "Witch hat")
        case .chapeuDeAniversario: tr("Chapéu de aniversário", "Party hat")
        case .foneDeGatinho: tr("Fone de gatinho", "Cat-ear headphones")
        case .oculosDeAnoNovo: tr("Óculos de Ano Novo", "New Year glasses")
        case .mascaraDeCarnaval: tr("Máscara de Carnaval", "Carnival mask")
        case .serpentina: tr("Serpentina", "Streamer")
        case .orelhasDeCoelho: tr("Orelhas de coelho", "Bunny ears")
        case .chapeuDePalha: tr("Chapéu de palha", "Straw hat")
        case .lencoXadrez: tr("Lenço xadrez", "Plaid bandana")
        case .oculosDeCoracao: tr("Óculos de coração", "Heart glasses")
        case .folhaDeKitsune: tr("Folha de kitsune", "Kitsune leaf")
        case .chapeuDeSapinho: tr("Chapéu de sapinho", "Frog hat")
        case .chapeuDeMorango: tr("Chapéu de morango", "Strawberry hat")
        case .boina: tr("Boina", "Beret")
        case .chapeuDeCozinheiro: tr("Chapéu de cozinheiro", "Chef hat")
        case .chapeuDeDetetive: tr("Chapéu de detetive", "Detective hat")
        case .cartolaDeMagico: tr("Cartola de mágico", "Magician hat")
        case .gorroDePompom: tr("Gorro de pompom", "Pom-pom beanie")
        case .chapeuDePescador: tr("Chapéu de pescador", "Bucket hat")
        case .aureola: tr("Auréola", "Halo")
        case .chifrinhosDeDiabinho: tr("Chifrinhos de diabinho", "Devil horns")
        case .capaceteDeObra: tr("Capacete de obra", "Hard hat")
        case .boneDeHelice: tr("Boné de hélice", "Propeller cap")
        case .capeloDeFormatura: tr("Capelo de formatura", "Graduation cap")
        case .coroaDeFlores: tr("Coroa de flores", "Flower crown")
        case .oculosDeDisfarce: tr("Óculos de disfarce", "Disguise glasses")
        case .oculos3d: tr("Óculos 3D", "3D glasses")
        case .oculosDeNatacao: tr("Óculos de natação", "Swim goggles")
        case .oculosGatinho: tr("Óculos gatinho", "Cat-eye glasses")
        case .monoculo: tr("Monóculo", "Monocle")
        case .mascaraDeDormir: tr("Máscara de dormir", "Sleep mask")
        case .tapaOlhoDePirata: tr("Tapa-olho de pirata", "Pirate eye patch")
        case .oculosDeRealidadeVirtual: tr("Óculos de realidade virtual", "VR headset")
        case .curativoNaBochecha: tr("Curativo na bochecha", "Cheek bandage")
        case .adesivosDeCoracao: tr("Adesivos de coração", "Heart stickers")
        case .pirulito: tr("Pirulito", "Lollipop")
        case .palitinhoDeChocolate: tr("Palitinho de chocolate", "Chocolate stick")
        case .linguaDeSogra: tr("Língua de sogra", "Party blower")
        case .bolhaDeChiclete: tr("Bolha de chiclete", "Bubble gum")
        case .bigodePostico: tr("Bigode postiço", "Fake mustache")
        case .rosaNaBoca: tr("Rosa na boca", "Rose in mouth")
        case .trevoNaBoca: tr("Trevo na boca", "Clover in mouth")
        case .dentinhosDeVampiro: tr("Dentinhos de vampiro", "Vampire fangs")
        case .protetorDeOrelha: tr("Protetor de orelha", "Earmuffs")
        case .headsetGamer: tr("Headset gamer", "Gaming headset")
        case .foneRetro: tr("Fone retrô", "Retro headphones")
        case .brincoDeArgola: tr("Brinco de argola", "Hoop earring")
        case .prendedorDeMorango: tr("Prendedor de morango", "Strawberry clip")
        case .prendedorDeEstrela: tr("Prendedor de estrela", "Star clip")
        case .penaNaOrelha: tr("Pena na orelha", "Ear feather")
        case .lapisAtrasDaOrelha: tr("Lápis atrás da orelha", "Pencil behind the ear")
        case .folhinhaDeOutono: tr("Folhinha de outono", "Autumn leaf")
        case .cerejasNaOrelha: tr("Cerejas na orelha", "Cherry earring")
        case .sininhoNaOrelha: tr("Sininho na orelha", "Ear bell")
        case .gravataBorboleta: tr("Gravata-borboleta", "Bow tie")
        case .bandana: tr("Bandana", "Bandana")
        case .colarHavaiano: tr("Colar havaiano", "Lei")
        case .babador: tr("Babador", "Bib")
        case .gravata: tr("Gravata", "Tie")
        case .medalhaDeOuro: tr("Medalha de ouro", "Gold medal")
        case .colarDePerolas: tr("Colar de pérolas", "Pearl necklace")
        case .capaDeHeroi: tr("Capa de herói", "Hero cape")
        case .cracha: tr("Crachá", "Badge")
        case .colarDeCoracao: tr("Colar de coração", "Heart necklace")
        case .chapeuPanama: tr("Chapéu-panamá", "Panama hat")
        case .cataVentoNaOrelha: tr("Cata-vento na orelha", "Pinwheel on the ear")
        case .lacoVerdeEAmarelo: tr("Laço verde e amarelo", "Green and yellow bow")
        case .gorroDeProgramador: tr("Gorro de programador", "Programmer beanie")
        case .gorrinhoDeSaci: tr("Gorrinho de saci", "Saci cap")
        case .narizDePalhaco: tr("Nariz de palhaço", "Clown nose")
        case .joaninhaNaOrelha: tr("Joaninha na orelha", "Ladybug on the ear")
        case .coleiraComPlaquinha: tr("Coleira com plaquinha", "Collar with tag")
        case .bandanaNaTesta: tr("Bandana na testa", "Bandana headband")
        case .pulseiraDaAmizade: tr("Pulseira da amizade", "Friendship bracelet")
        }
    }
}
