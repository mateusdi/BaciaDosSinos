# Contrato de partida v2

Cada mensagem ocupa um datagrama UDP local ou registro DTLS online. Inteiros little-endian sem preenchimento. Todo cabeçalho começa com os bytes hexadecimais `42 53 02` e um byte de tipo. O servidor usa Y para altura e frente em −Z quando yaw vale zero.

## Entrada do cliente

Tipo 1, exatamente 22 bytes, enviada a 30 Hz. IDs de classe de 1 a 5 seguem a ordem Selvagem, Curandeira, Atirador, Assassino e Mago.

| Offset | Campo |
|---|---|
| 4 | Sequência u32 crescente, iniciada em 1 |
| 8–9 | X e Z locais, i8 em −1, 0 ou 1 |
| 10, 12 | Yaw e pitch i16 em radianos × 10000. Pitch absoluto até 14500 |
| 14 | Botões u16 |
| 16, 17 | Classe e ID do alvo do ritual, u8 |
| 18 | ID do item u32 ou opção da loja (0 elo, 1 cura, 2 melhoria) |

Bits 0 a 12 em ordem crescente representam salto, ataque, guarda, especial, troca de arma, coleta, compra, ritual, equipamento, descarte, corrida, pronto e alternância de espectador. Os demais bits devem ser zero. O servidor ignora sequências antigas e aplica a intenção mais recente a cada passo.

## Snapshot do servidor

Tipo 2, a 15 Hz. Campos u8 salvo indicação. Tamanho exato de 32 + 28N + 12D + 8E bytes. Ignore versões desconhecidas e pacotes truncados.

| Offset | Campo |
|---|---|
| 4 | Tick u32 da arena |
| 8–11 | ID local, N personagens, D itens e E efeitos |
| 12–15 | Fase (0 seleção, 1 partida, 2 fim), equipe vencedora (0 empate no fim), ID observado e estoque |
| 16, 18 | Raio da zona em cm e moedas, ambos u16 |
| 20–23 | Nível da arma, classe e nível do item guardado, carga de captura |
| 24–27 | Passos de ritual, tensão do arco, abates e acerto recente |
| 28 | Passos de captura restantes u16 |
| 30–31 | Lentidão e guarda rompida |

Após o cabeçalho, leia os grupos nesta ordem. Cada vetor XYZ contém três i16 em centímetros ou centímetros por segundo.

1. Até 16 personagens, começando pelo destinatário. Offsets 0–3 contêm ID, equipe, classe e vida (0 vivo, 1 capturado, 2 aguardando). Offset 4 guarda a sequência confirmada u32. Posição e velocidade começam em 8 e 14. Yaw e pitch em 20 e 22 usam o formato da entrada. Em 24–27 ficam saúde, vigor, mana e flags. Bits 0–5 indicam guarda, arma alternativa, bot, dano recente, pronto e recarga.
2. Até 18 itens. ID u32, posição, classe (zero para moedas) e nível ou quantidade.
3. Até 34 efeitos. Posição, tipo e equipe. Tipos 8 e 9 representam aviso e campo de gelo ativo.

O cliente descarta comandos até a sequência confirmada, restaura posição e velocidade recebidas e reaplica os comandos pendentes a 30 Hz. O tick reinicia na próxima arena. Os vetores binários abaixo pertencem exclusivamente à v1.

## Contrato UDP local v1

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

### Extensão de modos e comunicação

No campo de botões v2 o bit 13 habilita proximidade. Os bits 14 e 15 codificam Squad (0), Solo (1) e Duo (2). O primeiro cliente define o modo na seleção. No snapshot, o byte 15 guarda o estoque nos seis bits inferiores e o modo nos dois superiores.

Mensagens adicionais têm prefixo BS, versão 2, tipo, canal e ID de origem preenchido pelo servidor. O tipo 3 carrega de 1 a 160 bytes UTF-8 no canal de equipe (0). O tipo 4 carrega 320 amostras PCM mono sem sinal de 8 bits a 8 kHz, no canal de equipe ou de proximidade (1). O raio usa posições do servidor. O gateway encaminha esses datagramas na mesma sessão DTLS, com orçamento compartilhado.
