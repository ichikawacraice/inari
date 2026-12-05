#ifndef INARI_MIDIA_H
#define INARI_MIDIA_H

/// Assinatura de XSUB do perl (os argumentos são ignorados).
/// Roda o laço do "tocando agora": uma linha JSON no stdout por mudança; sai (exit 0) no EOF do stdin.
void inari_midia_rodar(void *perl, void *cv);

#endif
