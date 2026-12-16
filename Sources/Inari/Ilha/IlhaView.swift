import AppKit
import InariNucleo
import SwiftUI

/// A forma da ilha: pílula fechada que cresce até o quadro. A janela só fornece o espaço (ADR).
struct IlhaView: View {
    @Bindable var modelo: ModeloDoApp
    let estado: EstadoDaIlha
    let aoAlternar: () -> Void
    @State private var arrastoDaRaposinha: CGSize = .zero
    /// Toque no anel ou no % da cota da pílula fechada: abre direto em Contas (INA-F33).
    let aoAbrirContas: () -> Void
    /// Toque no selo de perguntas da pílula fechada: abre direto em Perguntas (INA-F42).
    let aoAbrirPerguntas: () -> Void
    /// Toque no selo do sino da pílula fechada: abre direto em "Precisa de você" (INA-F46).
    let aoAbrirAlertas: () -> Void
    /// Toque na música da pílula fechada: abre direto em Música (INA-F53).
    let aoAbrirMusica: () -> Void
    /// Toque no CPU e memória da pílula fechada: abre direto em Uso (INA-F73).
    let aoAbrirUso: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @Namespace private var capsulaAtiva

    private var aberta: Bool { estado.aberta }
    private var modo: ModoDaIlha { modelo.ajustes.modo }
    private var medidas: MedidasDaIlha { .de(modo) }
    private var alturaDoQuadro: CGFloat { alturaAberta(conteudo: estado.alturaDaForma, modo: modo) }
    private var larguraAlvo: CGFloat { aberta ? medidas.largura : modelo.larguraDaPilula }
    private var alturaAlvo: CGFloat { aberta ? alturaDoQuadro : estado.alturaFechada }
    private var larguraDaColuna: CGFloat { medidas.largura - medidas.inicioDoConteudo - 22 }

    private var molaDaLargura: Animation? {
        reduzirMovimento ? nil : .spring(response: 0.38, dampingFraction: 0.78)
    }
    private var animacaoDaAltura: Animation? {
        if reduzirMovimento { return nil }
        return aberta ? .spring(response: 0.44, dampingFraction: 0.85).delay(0.06) : .easeInOut(duration: 0.3)
    }

    var body: some View {
        let raio: CGFloat = aberta ? 28 : 14
        let forma = UnevenRoundedRectangle(bottomLeadingRadius: raio, bottomTrailingRadius: raio)
        forma
            .fill(Paleta.preto)
            // Fechada, a pílula é colada na borda como o notch: sem sombra. A sombra só existe aberta
            // e anima junto com a largura/altura, porque `aberta` muda no mesmo passo.
            .shadow(
                color: .black.opacity(aberta ? SombraDaIlha.opacidade : 0), radius: aberta ? SombraDaIlha.raio : 0,
                x: 0, y: aberta ? SombraDaIlha.y : 0)
            .overlay(alignment: .topLeading) {
                conteudoDaForma.clipShape(forma)
            }
            .frame(width: larguraAlvo)
            .animation(molaDaLargura, value: larguraAlvo)
            .frame(height: alturaAlvo)
            .animation(animacaoDaAltura, value: alturaAlvo)
            .contentShape(Rectangle())
            .onTapGesture { if !aberta { aoAlternar() } }
            .onChange(of: aberta) { _, agora in
                if agora { modelo.relerPermissaoDeAcessibilidade() } else { estado.revelarNaReuniao = false }
            }
            // Fixada, a ilha não fecha: um compartilhamento novo cobre os avisos de novo (INA-F70).
            .onChange(of: modelo.reuniao != nil) { _, emReuniao in
                if emReuniao { estado.revelarNaReuniao = false }
            }
            // A raposinha toca a cena da aba (INA-F71); aviso aberto e modo reunião vencem a cena.
            .onChange(of: estado.aba) { _, aba in
                guard aberta, modelo.reuniao == nil else { return }
                modelo.humor.abaMudou(para: Self.cena(da: aba))
            }
            // Sem `perguntas/` a aba some; se era a aberta, volta para "Precisa de você".
            .onChange(of: modelo.perguntas.disponivel) { _, disponivel in
                if !disponivel && estado.aba == .perguntas { estado.aba = .precisaDeVoce }
            }
            // Sem `itens/` a aba Sessões some, como a de Perguntas.
            .onChange(of: modelo.sessoes.disponivel) { _, disponivel in
                if !disponivel && estado.aba == .sessoes { estado.aba = .precisaDeVoce }
            }
            // As coletas do uso só rodam com algo que as mostre: `ps` na aba Uso aberta, Mach na pílula (INA-F73).
            .onChange(of: ColetasDoUso(aba: aberta && estado.aba == .uso, barra: !aberta && modelo.ajustes.usoNaBarra), initial: true) { _, c in
                modelo.uso.ajustar(aba: c.aba, barra: c.barra)
            }
            // A faixa sumiu com a aba Música aberta: volta para "Precisa de você".
            .onChange(of: modelo.musica.situacao.faixa == nil) { _, sumiu in
                if sumiu && estado.aba == .musica { estado.aba = .precisaDeVoce }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .preferredColorScheme(.dark)
    }

    private var conteudoDaForma: some View {
        ZStack(alignment: .topLeading) {
            direitaDaPilula
            // Solta, a raposinha mora na janela dela: uma vista por vez, para o humor não andar em dobro (INA-F80).
            if !modelo.ajustes.raposinhaSolta {
                discoDoPalco
                raposinha
            } else {
                // Na pílula fica só o ícone parado, para marcar que a barra é dela (INA-F84); aberta, nada.
                iconeDaRaposinha
            }
            topo
            palco
            colunaDoConteudo
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Fechada

    /// Recolhida: o título do cartão do topo, o ponto com o número e a cota. Com notch, o título fica à direita dele.
    @ViewBuilder private var direitaDaPilula: some View {
        let avisos = modelo.avisosNaTela
        let cota = modelo.cotaNaBarra
        let avisoDePerguntas = modelo.perguntas.textoDoAviso
        let selo = modelo.seloDePerguntas
        let musica = modelo.musicaNaPilula
        let uso = modelo.cargaNaBarra
        let titulo = modelo.tituloVisivelNaPilula
        if avisos > 0 || cota != nil || avisoDePerguntas != nil || selo != nil || musica != nil || uso != nil || titulo != nil {
            DireitaDaPilula(
                titulo: titulo, tituloApagado: modelo.reuniao == .foco, avisos: avisos,
                perguntas: selo, musica: musica, cota: cota, uso: uso,
                largura: modelo.larguraDaPilula, notch: modelo.larguraDoNotch,
                gatilho: modelo.pedidosDeAbrir + modelo.pulsosDaReuniao, reduzirMovimento: reduzirMovimento,
                aoTocarNaCota: aoAbrirContas, aoTocarNasPerguntas: aoAbrirPerguntas, aoTocarNosAlertas: aoAbrirAlertas,
                aoTocarNaMusica: aoAbrirMusica, aoTocarNoUso: aoAbrirUso)
            .frame(height: estado.alturaFechada)
            .opacity(aberta ? 0 : 1)
            .animation(.easeOut(duration: aberta ? 0.12 : 0.2), value: aberta)
            .allowsHitTesting(!aberta)
        }
    }

    // MARK: - Raposinha

    /// Lado e lugar da raposinha na pílula fechada, viva ou só o ícone (INA-F84).
    private static let ladoDaRaposinhaNaPilula: CGFloat = 28
    private static let posicaoDaRaposinhaNaPilula = CGSize(width: 10, height: 2)

    /// Arrastada para fora da ilha aberta mais que isto, a raposinha vira a solta na tela.
    private static let arrastoParaSoltar: CGFloat = 40

    private var raposinha: some View {
        let lado: CGFloat = aberta ? medidas.raposinha : Self.ladoDaRaposinhaNaPilula
        return RaposinhaView(humor: $modelo.humor, quieta: modelo.reuniao != nil)
            .allowsHitTesting(false)
            .frame(width: lado, height: lado)
            .contentShape(Rectangle())
            .onTapGesture { if aberta { modelo.humor.clique(em: Date()) } else { aoAlternar() } }
            .offset(arrastoDaRaposinha)
            .gesture(DragGesture(minimumDistance: 4).onChanged { valor in
                guard aberta else { return }
                if arrastoDaRaposinha == .zero { modelo.humor.arrastoComecou(em: Date()) }
                arrastoDaRaposinha = valor.translation
            }.onEnded { valor in
                guard aberta else { return }
                arrastoDaRaposinha = .zero
                modelo.humor.arrastoTerminou(em: Date())
                if hypot(valor.translation.width, valor.translation.height) >= Self.arrastoParaSoltar { soltarRaposinha() }
            })
            .offset(x: aberta ? 22 : Self.posicaoDaRaposinhaNaPilula.width,
                    y: aberta ? 46 : Self.posicaoDaRaposinhaNaPilula.height)
            .animation(reduzirMovimento ? nil : .spring(response: 0.42, dampingFraction: 0.82), value: aberta)
            .accessibilityLabel(aberta ? tr("Raposinha", "Little fox") : tr("Abrir a ilha", "Open the island"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if aberta { modelo.humor.clique(em: Date()) } else { aoAlternar() } }
    }

    /// Põe a raposinha solta onde o ponteiro soltou, dentro da área visível da tela dele (o "Solta na tela" dos ajustes).
    private func soltarRaposinha() {
        let ponteiro = NSEvent.mouseLocation
        let tamanho = JanelaDaRaposinha.tamanho
        var x = ponteiro.x - tamanho.width / 2, y = ponteiro.y - tamanho.height / 2
        if let tela = (NSScreen.screens.first { $0.frame.contains(ponteiro) } ?? NSScreen.main)?.visibleFrame {
            x = min(max(x, tela.minX), tela.maxX - tamanho.width)
            y = min(max(y, tela.minY), tela.maxY - tamanho.height)
        }
        modelo.ajustes.posicaoDaRaposinha = PontoNaTela(x: x, y: y)
        modelo.ajustes.raposinhaSolta = true
    }

    /// Mesmo lado e lugar da raposinha da pílula; some ao abrir, como o resto da pílula.
    private var iconeDaRaposinha: some View {
        IconeDaRaposinhaView(aoTocar: aoAlternar)
            .frame(width: Self.ladoDaRaposinhaNaPilula, height: Self.ladoDaRaposinhaNaPilula)
            .offset(x: Self.posicaoDaRaposinhaNaPilula.width, y: Self.posicaoDaRaposinhaNaPilula.height)
            .opacity(aberta ? 0 : 1)
            .animation(.easeOut(duration: aberta ? 0.12 : 0.2), value: aberta)
            .allowsHitTesting(!aberta)
            .accessibilityHidden(aberta)
    }

    // MARK: - Aberta

    private var topo: some View {
        HStack(spacing: 4) {
            // O número de alertas no sino, como o de perguntas (INA-F46).
            iconeDaAba("bell", .precisaDeVoce, tr("Avisos", "Alerts"), curto: tr("Avisos", "Alerts"), numero: modelo.avisosNaTela, sufixo: tr("esperando", "waiting"))
            if modelo.perguntas.disponivel {
                iconeDaAba("questionmark.bubble", .perguntas, tr("Perguntas", "Questions"), curto: tr("Perguntas", "Questions"), numero: modelo.perguntas.abertas,
                    sufixo: modelo.perguntas.abertas == 1 ? tr("aberta", "open") : tr("abertas", "open"))
            }
            if modelo.sessoes.disponivel { iconeDaAba("list.bullet.rectangle", .sessoes, tr("Sessões", "Sessions"), curto: tr("Sessões", "Sessions")) }
            iconeDaAba("gauge.with.dots.needle.33percent", .uso, tr("Uso do computador", "Computer usage"), curto: tr("Uso", "Usage"))
            if modelo.musica.situacao.faixa != nil { iconeDaAba("music.note", .musica, tr("Música", "Music"), curto: tr("Música", "Music")) }
            iconeDaAba("person", .contas, tr("Contas", "Accounts"), curto: tr("Contas", "Accounts"))
            iconeDaAba("calendar.badge.clock", .agenda, tr("Agendados", "Scheduled"), curto: tr("Agenda", "Schedule"))
            iconeDaAba("tshirt", .lojinha, tr("Lojinha", "Shop"), curto: tr("Lojinha", "Shop"))
            Spacer(minLength: 0)
            let rotuloDoFoco = modelo.minutosDoFoco == nil
                ? tr("Foco por \(modelo.ajustes.duracaoDoFoco) min", "Focus for \(modelo.ajustes.duracaoDoFoco) min")
                : tr("Encerrar o foco", "End focus")
            Button { modelo.alternarFoco() } label: { icone("timer", ativo: modelo.minutosDoFoco != nil) }
                .buttonStyle(.plain)
                .accessibilityLabel(rotuloDoFoco)
                .help(rotuloDoFoco)
            Button { modelo.alternarReuniaoManual() } label: { icone("video.slash", ativo: modelo.reuniao != nil && modelo.reuniao != .foco) }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Modo reunião por 1 hora", "Meeting mode for 1 hour"))
                .help(modelo.reuniao.flatMap { $0 == .foco ? nil : $0.texto } ?? tr("Modo reunião por 1 hora", "Meeting mode for 1 hour"))
            iconeDaAba("gearshape", .ajustes, tr("Ajustes", "Settings"), curto: tr("Ajustes", "Settings"))
            alfinete
            Button(action: aoAlternar) { icone("chevron.up", ativo: false) }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Recolher", "Collapse"))
        }
        .padding(.leading, medidas.inicioDoConteudo - 8)
        .padding(.trailing, 14)
        .frame(width: medidas.largura, height: MedidasDaIlha.topo, alignment: .leading)
        .entrada(0, aberta: aberta, reduzir: reduzirMovimento)
    }

    /// Fixa a ilha aberta: só o Recolher e o atalho a fecham (INA-F70).
    private var alfinete: some View {
        let fixada = modelo.ajustes.fixarAberta
        let rotulo = fixada ? tr("Soltar a ilha", "Unpin the island") : tr("Fixar a ilha aberta", "Keep the island open")
        return Button { modelo.ajustes.fixarAberta.toggle() } label: { icone(fixada ? "pin.fill" : "pin", ativo: fixada) }
            .buttonStyle(.plain)
            .accessibilityLabel(rotulo)
            .help(rotulo)
    }

    private func icone(_ nome: String, ativo: Bool) -> some View {
        Image(systemName: nome)
            .font(.system(size: 15))
            .foregroundStyle(ativo ? Paleta.texto : Paleta.secundario)
            .frame(width: Self.larguraDoIcone, height: 30)
            .background(ativo ? Paleta.capsulaDaAba : .clear, in: Capsule())
            .contentShape(Capsule())
    }

    /// Ícone do topo: 34 pt (era 44) para a aba ativa caber com o nome (INA-F71).
    private static let larguraDoIcone: CGFloat = 34

    /// A aba ativa mostra ícone + nome curto na cápsula; as outras, só o ícone com o número laranja.
    private func iconeDaAba(
        _ nome: String, _ aba: Aba, _ rotulo: String, curto: String, numero: Int = 0,
        sufixo: String = tr("abertas", "open")
    ) -> some View {
        let ativa = estado.aba == aba
        return Button {
            if reduzirMovimento {
                estado.aba = aba
            } else {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) { estado.aba = aba }
            }
        } label: {
            Group {
                if ativa {
                    HStack(spacing: 6) {
                        Image(systemName: nome).font(.system(size: 14))
                        Text(curto).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(Paleta.texto)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background {
                        Capsule().fill(Paleta.capsulaDaAba).matchedGeometryEffect(id: "aba", in: capsulaAtiva)
                    }
                    .contentShape(Capsule())
                } else {
                    icone(nome, ativo: false)
                        .overlay(alignment: .topTrailing) {
                            if numero > 0 {
                                Text("\(numero)").font(.system(size: 10, weight: .bold)).foregroundStyle(Paleta.laranja)
                                    .offset(x: -1, y: 1)
                            }
                        }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(numero > 0 ? "\(rotulo), \(numero) \(sufixo)" : rotulo)
        .accessibilityAddTraits(ativa ? .isSelected : [])
    }

    // MARK: - Palco (INA-F71)

    /// O que o palco mostra embaixo da raposinha: o número que resume a aba, o rótulo e uma linha.
    private struct ResumoDoPalco {
        var numero: String?
        var rotulo: String
        var linha: String?
        var atencao = false
    }

    /// A cena que a raposinha toca ao abrir a aba; `nil` deixa como está.
    private static func cena(da aba: Aba) -> Reacao? {
        switch aba {
        case .precisaDeVoce: .cenaOuvindo
        case .perguntas: .pensar
        case .sessoes: .cenaDigitando
        case .agenda: .cenaAmpulheta
        case .contas: .lendoNotinha
        case .uso, .musica, .lojinha, .ajustes: nil
        }
    }

    /// Disco escuro atrás da raposinha, só aberta.
    private var discoDoPalco: some View {
        let lado = medidas.raposinha + 8
        return Circle()
            .fill(Paleta.discoDoPalco)
            .frame(width: lado, height: lado)
            .offset(x: 22 - 4, y: 46 - 4)
            .opacity(aberta ? 1 : 0)
            .animation(reduzirMovimento ? nil : .easeOut(duration: 0.2), value: aberta)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var palco: some View {
        let r = resumoDoPalco
        let normal = modo == .normal
        return VStack(alignment: .leading, spacing: 2) {
            if let numero = r.numero {
                Text(numero)
                    .font(.system(size: normal ? 30 : 24, weight: .heavy))
                    .foregroundStyle(r.atencao ? Paleta.laranja : Paleta.texto)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
            }
            Text(r.rotulo).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(2)
            if normal, let linha = r.linha {
                Text(linha).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(2)
                    .padding(.top, 2)
            }
        }
        .frame(width: medidas.inicioDoConteudo - 30, alignment: .leading)
        .offset(x: 22, y: modelo.ajustes.raposinhaSolta ? 46 : 46 + medidas.raposinha + 8)
        .animation(reduzirMovimento ? nil : .easeOut(duration: 0.2), value: r.numero)
        .entrada(1, aberta: aberta, reduzir: reduzirMovimento)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([r.numero.map { "\($0) \(r.rotulo)" } ?? r.rotulo, r.linha].compactMap { $0 }.joined(separator: ", "))
    }

    private var resumoDoPalco: ResumoDoPalco {
        switch estado.aba {
        case .precisaDeVoce:
            if modelo.reuniao == .foco, let m = modelo.minutosDoFoco {
                return ResumoDoPalco(numero: "\(m)", rotulo: tr("min de foco", "min of focus"))
            }
            if modelo.reuniao != nil { return ResumoDoPalco(rotulo: tr("modo reunião", "meeting mode")) }
            let n = modelo.avisosNaTela
            return n > 0
                ? ResumoDoPalco(numero: "\(n)", rotulo: n == 1 ? tr("aviso", "alert") : tr("avisos", "alerts"), atencao: true)
                : ResumoDoPalco(rotulo: tr("tudo seguindo", "all good"))
        case .perguntas:
            let n = modelo.perguntas.abertas
            return ResumoDoPalco(numero: "\(n)", rotulo: n == 1 ? tr("aberta", "open") : tr("abertas", "open"), atencao: n > 0)
        case .sessoes:
            let painel = modelo.sessoes.painel
            let linha: String
            if painel.ausente?.ligado == true {
                linha = tr("ausente ligado", "away mode on")
            } else {
                var sp = Calendar(identifier: .gregorian)
                sp.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .current
                let hoje = entreguesHoje(painel.entregues, agora: Date(), calendario: sp)
                linha = hoje == 1 ? tr("1 entregue hoje", "1 delivered today") : tr("\(hoje) entregues hoje", "\(hoje) delivered today")
            }
            return ResumoDoPalco(numero: "\(SessoesView.emAndamento(modelo.sessoes, modelo.orca))", rotulo: tr("em andamento", "running"), linha: linha)
        case .uso:
            guard let u = modelo.uso.amostra, u.erro == nil else { return ResumoDoPalco(rotulo: tr("medindo…", "measuring…")) }
            let usada = textoDeBytes(u.memoria), total = textoDeBytes(u.memoriaTotal)
            return ResumoDoPalco(
                numero: textoDePorcento(u.cpu), rotulo: tr("de CPU", "CPU"),
                linha: tr("memória \(usada) de \(total)", "memory \(usada) of \(total)"))
        case .musica:
            return ResumoDoPalco(rotulo: modelo.musica.situacao.tocando ? tr("tocando", "playing") : tr("pausada", "paused"))
        case .contas:
            if let texto = modelo.cotaNaBarra?.texto {
                return ResumoDoPalco(numero: texto, rotulo: tr("da conta em uso", "of the account in use"))
            }
            let n = modelo.contas.linhas.count
            return ResumoDoPalco(numero: "\(n)", rotulo: n == 1 ? tr("conta", "account") : tr("contas", "accounts"))
        case .agenda:
            // Pedidos e lembretes rápidos pendentes (os já na tela são cartão, não agendados).
            let horas = modelo.agenda.pedidos.map(\.quando) + modelo.agenda.lembretes.filter { !$0.naTela }.map { QuandoDoPedido.hora($0.hora) }
            let n = horas.count
            return ResumoDoPalco(
                numero: "\(n)",
                rotulo: n == 1 ? tr("agendado", "scheduled") : tr("agendados", "scheduled"),
                linha: horas.min { $0.alvo < $1.alvo }.map { tr("próximo \(textoDaHoraDoPedido($0))", "next \(textoDaHoraDoPedido($0))") })
        case .lojinha:
            let n = modelo.armario.roupas.count
            guard n > 0 else { return ResumoDoPalco(rotulo: tr("lojinha", "shop")) }
            return ResumoDoPalco(
                numero: "\(n)", rotulo: n == 1 ? tr("roupa", "outfit") : tr("roupas", "outfits"),
                linha: modelo.armario.reveza ? tr("alternando roupas", "rotating outfits") : nil)
        case .ajustes:
            return ResumoDoPalco(rotulo: tr("ajustes", "settings"))
        }
    }

    private static let esperaParaRolarAteEntregues: Duration = .milliseconds(400)

    private var colunaDoConteudo: some View {
        ScrollViewReader { rolagem in
            ScrollView {
                VStack(alignment: .leading, spacing: medidas.espacoEntreAvisos) { blocos }
                    .frame(width: larguraDaColuna, alignment: .topLeading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { estado.alturaDoConteudo = $0 }
            }
            // Clique numa notificação de entrega (INA-F91): rola até Entregues depois que a ilha troca de aba
            // e a seção se abre (as duas animam; sem a espera o id ainda não está na rolagem).
            .onChange(of: modelo.sessoes.pedidosDeEntregues) {
                Task { @MainActor in
                    try? await Task.sleep(for: Self.esperaParaRolarAteEntregues)
                    withAnimation(reduzirMovimento ? nil : .default) { rolagem.scrollTo(SessoesView.idDasEntregues, anchor: .top) }
                }
            }
        }
        // A rolagem segue o conteúdo medido, não a forma (que anima atrasada): sem barra de rolagem
        // no meio da troca de aba, a tabela de Contas não desliza 7 pt (INA-F37).
        .frame(width: larguraDaColuna, height: alturaDaRolagem(conteudo: estado.alturaDoConteudo, modo: modo))
        .offset(x: medidas.inicioDoConteudo, y: MedidasDaIlha.margemDoConteudo)
        .allowsHitTesting(aberta)
        .accessibilityHidden(!aberta)
    }

    @ViewBuilder private var blocos: some View {
        switch estado.aba {
        case .precisaDeVoce:
            if let motivo = modelo.reuniao, motivo != .foco, !estado.revelarNaReuniao {
                veu(motivo, avisos: modelo.avisosNaTela)
            } else {
                avisos
            }
        case .perguntas:
            if let motivo = modelo.reuniao, motivo != .foco, !estado.revelarNaReuniao {
                veu(motivo, avisos: modelo.perguntas.abertas)
            } else {
                PerguntasView(modelo: modelo.perguntas, modo: modo, aoPedirTeclado: { modelo.pedirTeclado() })
                    .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
            }
        case .sessoes:
            if let motivo = modelo.reuniao, motivo != .foco, !estado.revelarNaReuniao {
                veu(motivo, avisos: SessoesView.emAndamento(modelo.sessoes, modelo.orca))
            } else {
                SessoesView(
                    modelo: modelo.sessoes, orca: modelo.orca, aoLimparAppClaude: { modelo.ajustes.sessoesDoAppClaude = false },
                    modo: modo, aberta: aberta)
                    .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
            }
        case .uso:
            UsoDoComputadorView(modelo: modelo.uso)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        case .musica:
            if let faixa = modelo.musica.situacao.faixa {
                AbaDaMusica(
                    faixa: faixa, capa: modelo.musica.capa, icone: modelo.musica.app?.icon,
                    nomeDoApp: modelo.musica.app?.localizedName,
                    aoAnterior: { modelo.musica.anterior() }, aoTocarPausar: { modelo.musica.tocarPausar() },
                    aoProxima: { modelo.musica.proxima() }
                )
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
            } else {
                EmptyView()
            }
        case .contas:
            ContasView(modelo: modelo.contas, modo: modo)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        case .agenda:
            AgendaView(
                modelo: modelo.agenda, renovacaoDaCota: modelo.agenda.renovacaoDaCota, modo: modo,
                orca: destinosDoOrca(modelo.orca.agentes), comAppClaude: modelo.ajustes.sessoesDoAppClaude,
                aoPedirTeclado: { modelo.pedirTeclado() }
            )
            .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        case .lojinha:
            LojinhaView(modelo: modelo, modo: modo)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        case .ajustes:
            AjustesView(modelo: modelo, modo: modo)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
    }

    private func veu(_ motivo: MotivoDaReuniao, avisos: Int) -> some View {
        VeuDaReuniao(motivo: motivo, avisos: avisos, aoMostrar: { estado.revelarNaReuniao = true })
            .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
    }

    /// Retomada, agenda e reuniões do calendário, depois a troca sugerida, depois lembretes, depois a caixa por arquivo, depois os cartões de hook, por último os do GitHub. A trava de 500 ms (`ultimaMudanca`) segue valendo na lista.
    /// Cada bloco do "Bom dia" leva à aba dele; reuniões e PRs abrem fora (Calendário e GitHub).
    private func irDoResumo(para destino: DestinoDoResumo) {
        switch destino {
        case .calendario:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app"))
        case .github:
            if let url = URL(string: "https://github.com/pulls/review-requested") { NSWorkspace.shared.open(url) }
        case .sessoes:
            // Sem o kit não há aba Sessões; as perguntas do Orca já estão nesta lista.
            if modelo.sessoes.disponivel { estado.aba = .sessoes }
        case .entregas:
            estado.aba = .sessoes
            modelo.sessoes.mostrarEntregues()
        case .contas:
            estado.aba = .contas
        }
    }

    @ViewBuilder private var avisos: some View {
        let sugestao = modelo.contas.sugestao
        let comRetomada = modelo.temCartaoDeRetomada
        let daAgenda = modelo.agenda.avisos
        let reunioes = modelo.reunioes.avisos
        let antes = (sugestao == nil ? 0 : 1) + (comRetomada ? 1 : 0) + daAgenda.count + reunioes.count
        let rapidos = modelo.agenda.lembretes.filter(\.naTela)
        let lembretes = modelo.lembretes
        let itens = modelo.caixa.itens
        if let erro = modelo.erroDaCaixa {
            Text(erro).font(.system(size: 13)).foregroundStyle(Paleta.laranja)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        if let erro = modelo.erroDeCanal {
            Text(erro).font(.system(size: 13)).foregroundStyle(Paleta.laranja)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        let daCaixa = modelo.cartoesDaCaixa
        if let fim = modelo.fimDoFoco {
            CartaoDoFimDoFocoView(
                resumo: fim, modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoVerPerguntas: modelo.perguntas.disponivel && modelo.perguntas.abertas > 0
                    ? { modelo.dispensarFimDoFoco(); estado.aba = .perguntas } : nil,
                aoDispensar: { modelo.dispensarFimDoFoco() })
            .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        let resumo = modelo.resumoDaManha
        if let resumo {
            CartaoDoResumoView(
                resumo: resumo, mudouEm: modelo.ultimaMudancaNaLista,
                aoIr: { irDoResumo(para: $0) }, aoDispensar: { modelo.dispensarResumo() }
            )
            .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        if resumo == nil && modelo.fimDoFoco == nil && sugestao == nil && !comRetomada && daAgenda.isEmpty && reunioes.isEmpty && rapidos.isEmpty && lembretes.isEmpty && modelo.semCartoes && modelo.github.avisos.isEmpty {
            Text(tr("Tudo seguindo", "All good")).font(.system(size: 13)).foregroundStyle(Paleta.secundario)
                .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        if comRetomada {
            CartaoDeRetomadaView(
                contagem: modelo.retomada.contagem, resultado: modelo.retomada.resultado, modo: modo,
                mudouEm: modelo.ultimaMudancaNaLista, aoCancelar: { modelo.retomada.cancelar() }
            )
            .entrada(2, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(daAgenda.enumerated()), id: \.element.id) { i, aviso in
            CartaoDaAgendaView(
                aviso: aviso, modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoDispensar: { modelo.agenda.dispensar(aviso.id) }
            )
            .entrada(2 + (comRetomada ? 1 : 0) + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(reunioes.enumerated()), id: \.element.id) { i, aviso in
            CartaoDeReuniaoView(
                aviso: aviso, modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoEntrar: { modelo.reunioes.entrar(aviso) }, aoDispensar: { modelo.reunioes.dispensar(aviso) }
            )
            .entrada(2 + (comRetomada ? 1 : 0) + daAgenda.count + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        if let sugestao {
            CartaoDeTrocaView(
                sugestao: sugestao, modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoTrocar: {
                    estado.aba = .contas
                    modelo.contas.aceitarSugestao()
                },
                aoDispensar: { modelo.contas.dispensarSugestao() }
            )
            .entrada(2 + (comRetomada ? 1 : 0) + daAgenda.count + reunioes.count, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(lembretes.enumerated()), id: \.element) { i, tipo in
            CartaoDeLembreteView(
                titulo: tipo.titulo, resumo: tipo.resumo(minutos: modelo.ajustes.lembretes.minutos(tipo)),
                confirmar: tipo.confirmar, modo: modo,
                mudouEm: modelo.ultimaMudancaNaLista, aoConfirmar: { modelo.confirmarLembrete(tipo) }, aoAdiar: { modelo.adiarLembrete(tipo) }
            )
            .entrada(2 + antes + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(rapidos.enumerated()), id: \.element.id) { i, l in
            CartaoDeLembreteView(
                titulo: l.texto, resumo: textoDaHoraDoPedido(.hora(l.hora)),
                confirmar: tr("Feito", "Done"), modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoConfirmar: { modelo.agenda.concluirLembrete(l.id) }, aoAdiar: { modelo.agenda.adiarLembrete(l.id) }
            )
            .entrada(2 + antes + lembretes.count + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(daCaixa.enumerated()), id: \.element.id) { i, c in
            CartaoDaCaixaView(
                cartao: c, desfecho: modelo.respondidosDaCaixa[c.id], modo: modo,
                aoAceitarRecomendacao: { modelo.aceitarRecomendacao(c.id, mudouEm: modelo.ultimaMudancaNaLista) },
                aoResponder: { modelo.responderCartao(c.id, com: $0, mudouEm: modelo.ultimaMudancaNaLista) },
                aoPedirTeclado: { modelo.pedirTeclado() },
                aoDispensar: c.origem == origemDoOrca ? { modelo.dispensarCartaoDoOrca(c.id) } : nil
            )
            .entrada(2 + antes + lembretes.count + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(itens.enumerated()), id: \.element.id) { i, item in
            CartaoView(
                pendencia: item.pendencia, desfecho: item.desfecho, modo: modo,
                apertaNoClaude: modelo.apertaNoClaude, falhaDoEnvio: modelo.falhasDoEnvio[item.id],
                aoResponder: { texto in
                    modelo.responderNaSessao(item.pendencia, texto: texto, mudouEm: modelo.ultimaMudancaNaLista)
                },
                aoPedirTeclado: { modelo.pedirTeclado() }
            ) {
                acao, escolhas in
                modelo.agir(acao, em: item.pendencia, escolhas: escolhas, mudouEm: modelo.ultimaMudancaNaLista)
            }
            .entrada(2 + antes + lembretes.count + daCaixa.count + i, aberta: aberta, reduzir: reduzirMovimento)
        }
        ForEach(Array(modelo.github.avisos.enumerated()), id: \.element.id) { i, aviso in
            CartaoDoGitHubView(
                aviso: aviso, modo: modo, mudouEm: modelo.ultimaMudancaNaLista,
                aoAbrir: { modelo.github.abrir(aviso) }, aoDispensar: { modelo.github.dispensar(aviso) }
            )
            .entrada(2 + antes + lembretes.count + daCaixa.count + itens.count + i, aberta: aberta, reduzir: reduzirMovimento)
        }
    }
}

/// A faixa da direita da pílula fechada: título, selo do sino, selo de perguntas, CPU e memória e o anel de cota.
struct DireitaDaPilula: View {
    let titulo: String?
    /// Título em cinza (a contagem do Foco, discreta).
    var tituloApagado = false
    let avisos: Int
    /// Perguntas abertas do kit (`seloDePerguntas`); `nil` esconde o selo.
    var perguntas: Int? = nil
    /// A música tocando; `nil` esconde. Sem `titulo`, ocupa o lugar dele; com `soBarrinhas`, só as barras.
    var musica: MusicaNaPilula? = nil
    let cota: CotaDaBarra?
    /// CPU e memória do sistema (INA-F73); `nil` esconde. Largura fixa, para o texto não empurrar a cota.
    var uso: CargaDoSistema? = nil
    /// Largura da pílula: a faixa se alinha à direita dela.
    let largura: CGFloat
    let notch: CGFloat
    let gatilho: Int
    let reduzirMovimento: Bool
    var aoTocarNaCota: () -> Void = {}
    var aoTocarNasPerguntas: () -> Void = {}
    var aoTocarNosAlertas: () -> Void = {}
    var aoTocarNaMusica: () -> Void = {}
    var aoTocarNoUso: () -> Void = {}

    /// O letreiro da música (fora do modo reunião, que mostra só as barrinhas).
    private var letreiro: MusicaNaPilula? {
        guard let musica, !musica.soBarrinhas else { return nil }
        return musica
    }

    var body: some View {
        HStack(spacing: 10) {
            if let titulo {
                Text(titulo)
                    .font(.system(size: 12, weight: tituloApagado ? .regular : .semibold).monospacedDigit())
                    .foregroundStyle(tituloApagado ? Paleta.secundario : Paleta.texto)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: notch > 0 ? .trailing : .leading)
            }
            if let musica = letreiro {
                LetreiroDeMusica(musica: musica, reduzirMovimento: reduzirMovimento, aoTocar: aoTocarNaMusica)
            } else if let musica {
                BarrinhasDeMusica(texto: musica.texto, reduzirMovimento: reduzirMovimento, aoTocar: aoTocarNaMusica)
            }
            if avisos > 0 {
                // Os cartões da aba do sino; o toque vence o da pílula e abre em "Precisa de você" (INA-F46).
                SeloDeAlertas(quantidade: avisos, gatilho: gatilho, reduzirMovimento: reduzirMovimento)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: aoTocarNosAlertas)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAction { aoTocarNosAlertas() }
                    .accessibilityLabel(titulo.map { tr("\(avisos) esperando: \($0)", "\(avisos) waiting: \($0)") } ?? tr("\(avisos) esperando", "\(avisos) waiting"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(tr("Abre a aba Avisos", "Opens the Alerts tab"))
            }
            if let perguntas {
                // Fica enquanto houver pergunta aberta; o toque vence o da pílula e abre em Perguntas.
                SeloDePerguntas(quantidade: perguntas)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: aoTocarNasPerguntas)
                    .accessibilityAction { aoTocarNasPerguntas() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(tr("Abre a aba Perguntas", "Opens the Questions tab"))
            }
            if let uso {
                // Informativo, não alerta: cinza. O toque vence o da pílula e abre em Uso (INA-F73).
                let texto = textoDaCargaNaBarra(uso)
                Text(texto)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Paleta.secundario)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: MedidasDoUsoNaPilula.largura, alignment: .trailing)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: aoTocarNoUso)
                    .accessibilityAction { aoTocarNoUso() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(tr("Uso do computador: \(texto)", "Computer usage: \(texto)"))
                    .accessibilityHint(tr("Abre a aba Uso", "Opens the Usage tab"))
            }
            if let cota {
                // O toque aqui vence o da pílula (que abre na última aba): a cota abre em Contas.
                AnelDeCota(cota: cota)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: aoTocarNaCota)
                    .accessibilityAction { aoTocarNaCota() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(tr("Abre a aba Contas", "Opens the Accounts tab"))
            }
        }
        .padding(.leading, titulo == nil && letreiro == nil ? 0 : inicioDoTituloFechado(largura: largura, notch: notch))
        .padding(.trailing, 14)
        // A largura da pílula, não `.infinity`: o `ZStack` da forma segue largo como a ilha aberta e
        // jogava o anel para fora da parte visível (INA-F26).
        .frame(width: largura, alignment: .trailing)
    }
}

/// Balão laranja com o número de perguntas abertas do kit (INA-F42).
private struct SeloDePerguntas: View {
    let quantidade: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "questionmark.bubble.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Paleta.laranja)
            Text("\(quantidade)").font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
        }
        .help(textoDoAvisoDePerguntas(quantidade))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(quantidade == 1 ? tr("1 pergunta aberta", "1 open question") : tr("\(quantidade) perguntas abertas", "\(quantidade) open questions"))
    }
}

/// Sino laranja com o número de cartões em "Precisa de você" (INA-F46), na cor do balão das perguntas
/// (pedido do operador, 04/12). O sino cresce e volta (0,35 s) a cada aviso novo; parado com "Reduzir movimento".
private struct SeloDeAlertas: View {
    let quantidade: Int
    let gatilho: Int
    let reduzirMovimento: Bool

    private static let escalaDoPulso: CGFloat = 1.4

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "bell.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Paleta.laranja)
                .keyframeAnimator(initialValue: CGFloat(1), trigger: gatilho) { sino, escala in
                    sino.scaleEffect(reduzirMovimento ? 1 : escala)
                } keyframes: { _ in
                    CubicKeyframe(Self.escalaDoPulso, duration: 0.15)
                    CubicKeyframe(1, duration: 0.2)
                }
            Text("\(quantidade)").font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
        }
        .help(quantidade == 1 ? tr("1 aviso em Avisos", "1 alert in Alerts") : tr("\(quantidade) avisos em Avisos", "\(quantidade) alerts in Alerts"))
    }
}

/// Anel de 14 pt com o % da maior janela (5 h ou semana) da conta em uso, vermelho a partir de 90%; sem leitura, só o trilho cinza; leitura parada, em cinza.
private struct AnelDeCota: View {
    let cota: CotaDaBarra

    private var cor: Color {
        if cota.parada { return Paleta.secundario }
        return cota.noLimite ? Paleta.vermelho : Paleta.laranja
    }

    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                Circle().stroke(Paleta.contorno, lineWidth: 2.5)
                if let uso = cota.uso {
                    Circle()
                        .trim(from: 0, to: min(max(uso, 0), 100) / 100)
                        .stroke(cor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 14, height: 14)
            if let texto = cota.texto {
                Text(texto).font(.system(size: 12, weight: .semibold)).foregroundStyle(cor)
            }
        }
        .help(cota.dica)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Cota da conta em uso: \(cota.texto ?? "sem leitura")\(cota.parada ? ", leitura parada" : "")\(cota.noLimite && !cota.parada ? ", no limite" : "")", "Quota of the account in use: \(cota.texto ?? "no reading")\(cota.parada ? ", reading stopped" : "")\(cota.noLimite && !cota.parada ? ", at the limit" : "")"))
    }
}

/// Entrada de um bloco: opacidade e 6 pt de cima, 260 ms depois de abrir, 60 ms entre um e outro.
/// "Reduzir movimento": só opacidade em 0,18 s.
private struct Entrada: ViewModifier {
    let indice: Int
    let aberta: Bool
    let reduzir: Bool

    func body(content: Content) -> some View {
        content
            .opacity(aberta ? 1 : 0)
            .offset(y: aberta || reduzir ? 0 : -6)
            .animation(animacao, value: aberta)
    }

    private var animacao: Animation {
        if reduzir { return .easeOut(duration: 0.18) }
        return aberta ? .easeOut(duration: 0.26).delay(0.26 + 0.06 * Double(indice)) : .easeOut(duration: 0.15)
    }
}

extension View {
    fileprivate func entrada(_ indice: Int, aberta: Bool, reduzir: Bool) -> some View {
        modifier(Entrada(indice: indice, aberta: aberta, reduzir: reduzir))
    }
}

/// Quais coletas do uso devem rodar; a `IlhaView` observa e liga ou desliga (INA-F73).
private struct ColetasDoUso: Equatable {
    var aba: Bool
    var barra: Bool
}
