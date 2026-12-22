# Contrato UDP local v1

Um datagrama por mensagem. Inteiros little-endian, sem padding. Em C++20 leia cada campo por offset. Em Godot use PackedByteArray com decode_u32 e decode_s32. Descarte mensagens de versão, tipo ou tamanho inesperado.

| Offset | Campo | Tipo |
|---|---|---|
| 0 | magic BS | 42 53 em hexadecimal |
| 2 | version | u8 igual a 1 |
| 3 | kind | u8, input 1 ou snapshot 2 |
| 4 | sequence do input ou tick do snapshot | u32 |

**Input** tem 10 bytes. Os offsets 8 e 9 contêm X e Z como i8, cada um em {-1, 0, 1}. Frente usa Z negativo. Envie inclusive em repouso, a 30 Hz, com sequence crescente desde 1. Um input válido abre uma vaga pelo endereço e porta de origem. Envie zero nos dois eixos ao soltar. O último comando vale até seis passos. Após cinco segundos sem sequência nova a vaga expira. Reinicie a conexão com outra porta antes de esgotar u32.

**Snapshot** tem 10 + 13 × N bytes a 15 Hz. Offset 8 contém o ID local u8 e offset 9 contém N u8. Cada registro tem ID u8, última sequência aplicada u32, X i32 e Z i32 em milímetros. IDs são temporários e podem ser reutilizados. Ignore ticks antigos na mesma sessão. Remova entidades ausentes no próximo snapshot aceito. Para reconciliar, descarte comandos até o ack inclusive e reaplique os passos ainda pendentes. Converta milímetros em metros para o Godot.

Os vetores binários input.bin e snapshot.bin representam sequência 1 em diagonal (+1,-1) e a resposta após dois passos com um único jogador de ID 1 em (282,-282). São consumidos pelos testes Rust. Mudanças incompatíveis exigem nova versão e vetores.
