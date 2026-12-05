// Roda dentro de /usr/bin/perl (o MediaRemote só responde a binário da Apple).
// Lê o "tocando agora" a cada 1 s e escreve uma linha JSON no stdout a cada mudança.
// Não guarda nada em disco.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <unistd.h>
#include <errno.h>
#include <pthread.h>
#include "InariMidia.h"

typedef void (*FnInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*FnTocando)(dispatch_queue_t, void (^)(Boolean));
typedef void (*FnPID)(dispatch_queue_t, void (^)(int));

static const NSTimeInterval kEsperaPorResposta = 2.0;
static const NSUInteger kCapaMaxima = 1000000;
static const NSTimeInterval kToleranciaDoProgresso = 2.0;
/// Sem mudança, repete a última linha (sem capa) a cada tanto: o app sabe que o leitor está vivo.
static const NSTimeInterval kSinalDeVida = 15.0;

/// Espera a resposta de uma chamada assíncrona por no máximo `kEsperaPorResposta`; `nil` se estourar.
static id esperar(void (^iniciar)(void (^entregar)(id))) {
    __block id resultado = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    iniciar(^(id valor) {
        resultado = valor;
        dispatch_semaphore_signal(sem);
    });
    if (dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kEsperaPorResposta * NSEC_PER_SEC))) != 0) {
        return nil;
    }
    return resultado;
}

static NSString *texto(id v) {
    return [v isKindOfClass:[NSString class]] ? v : @"";
}

static void *ler_stdin(void *arg) {
    char buffer[256];
    ssize_t n;
    while ((n = read(STDIN_FILENO, buffer, sizeof buffer)) > 0 || (n < 0 && errno == EINTR)) {}
    // EOF: o app fechou (ou parou o processo).
    _exit(0);
    return NULL;
}

/// Posição estimada da faixa no instante `t`.
static double posicao(NSDictionary *estado, NSTimeInterval t) {
    double decorrido = [estado[@"decorrido"] doubleValue];
    if ([estado[@"tocando"] boolValue] && estado[@"instante"]) {
        decorrido += t - [estado[@"instante"] doubleValue];
    }
    return decorrido;
}

/// `YES` se só o tempo andou, sem salto (seek).
static BOOL igualAteOTempo(NSDictionary *a, NSDictionary *b) {
    for (NSString *chave in @[@"titulo", @"artista", @"album", @"tocando", @"pid", @"id", @"duracao"]) {
        id x = a[chave], y = b[chave];
        if (x != y && ![x isEqual:y]) return NO;
    }
    if ((a[@"decorrido"] == nil) != (b[@"decorrido"] == nil)) return NO;
    if (a[@"decorrido"] == nil) return YES;
    NSTimeInterval agora = [[NSDate date] timeIntervalSince1970];
    return fabs(posicao(a, agora) - posicao(b, agora)) <= kToleranciaDoProgresso;
}

static void escrever(NSDictionary *objeto) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:objeto options:0 error:nil];
    if (json == nil) return;
    fwrite(json.bytes, 1, json.length, stdout);
    fputc('\n', stdout);
    fflush(stdout);
}

static void numero(NSMutableDictionary *d, NSString *chave, id v) {
    if (![v isKindOfClass:[NSNumber class]]) return;
    double x = [v doubleValue];
    if (isnan(x) || isinf(x) || x < 0) return;
    d[chave] = v;
}

void inari_midia_rodar(void *perl, void *cv) {
    (void)perl; (void)cv;
    pthread_t leitor;
    pthread_create(&leitor, NULL, ler_stdin, NULL);
    pthread_detach(leitor);

    void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    FnInfo getInfo = h ? (FnInfo)dlsym(h, "MRMediaRemoteGetNowPlayingInfo") : NULL;
    FnTocando getTocando = h ? (FnTocando)dlsym(h, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") : NULL;
    FnPID getPID = h ? (FnPID)dlsym(h, "MRMediaRemoteGetNowPlayingApplicationPID") : NULL;

    NSDictionary *ultimo = nil;
    NSDate *ultimaEscrita = [NSDate distantPast];
    NSString *capaEnviadaPara = @"";
    dispatch_queue_t fila = dispatch_get_global_queue(QOS_CLASS_UTILITY, 0);

    for (;;) {
        @autoreleasepool {
            NSDictionary *info = nil;
            NSNumber *tocando = nil;
            NSNumber *pid = nil;
            if (getInfo) {
                info = esperar(^(void (^entregar)(id)) {
                    getInfo(fila, ^(CFDictionaryRef d) { entregar(d ? (__bridge NSDictionary *)d : @{}); });
                });
            }
            if (getTocando) {
                tocando = esperar(^(void (^entregar)(id)) {
                    getTocando(fila, ^(Boolean t) { entregar([NSNumber numberWithBool:t != 0]); });
                });
            }
            if (getPID) {
                pid = esperar(^(void (^entregar)(id)) {
                    getPID(fila, ^(int p) { entregar(@(p)); });
                });
            }

            NSMutableDictionary *estado = [NSMutableDictionary dictionary];
            NSData *capa = nil;
            NSString *titulo = texto(info[@"kMRMediaRemoteNowPlayingInfoTitle"]);
            NSString *artista = texto(info[@"kMRMediaRemoteNowPlayingInfoArtist"]);
            if (titulo.length > 0 || artista.length > 0) {
                NSString *album = texto(info[@"kMRMediaRemoteNowPlayingInfoAlbum"]);
                NSString *id_ = texto(info[@"kMRMediaRemoteNowPlayingInfoContentItemIdentifier"]);
                // Sem identificador do tocador, a faixa se identifica por título, artista e álbum.
                if (id_.length == 0) id_ = [NSString stringWithFormat:@"%@|%@|%@", titulo, artista, album];
                estado[@"titulo"] = titulo;
                estado[@"artista"] = artista;
                estado[@"album"] = album;
                estado[@"tocando"] = tocando ?: @NO;
                estado[@"pid"] = pid ?: @0;
                estado[@"id"] = id_;
                numero(estado, @"duracao", info[@"kMRMediaRemoteNowPlayingInfoDuration"]);
                numero(estado, @"decorrido", info[@"kMRMediaRemoteNowPlayingInfoElapsedTime"]);
                id data = info[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
                if ([data isKindOfClass:[NSDate class]]) {
                    estado[@"instante"] = @([(NSDate *)data timeIntervalSince1970]);
                }
                id arte = info[@"kMRMediaRemoteNowPlayingInfoArtworkData"];
                if ([arte isKindOfClass:[NSData class]] && ![id_ isEqualToString:capaEnviadaPara]) {
                    capa = arte;
                }
            }

            // Só escreve se mudou; capa nova (chega depois da faixa) também conta.
            BOOL capaNova = capa != nil && capa.length <= kCapaMaxima;
            if (ultimo == nil || !igualAteOTempo(ultimo, estado) || capaNova) {
                NSMutableDictionary *linha = [estado mutableCopy];
                if (capa != nil) {
                    if (capaNova) linha[@"capa"] = [capa base64EncodedStringWithOptions:0];
                    capaEnviadaPara = estado[@"id"];  // grande demais também: não tenta de novo
                }
                escrever(linha);
                ultimo = estado;
                ultimaEscrita = [NSDate date];
            } else if (-[ultimaEscrita timeIntervalSinceNow] >= kSinalDeVida) {
                escrever(ultimo);
                ultimaEscrita = [NSDate date];
            }
        }
        sleep(1);
    }
}
