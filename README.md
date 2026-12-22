# Bacia dos Sinos

Protótipo de Battle Royale 3D em terceira pessoa. Cliente Godot 4.4.1 com extensão C++20 e servidor autoritativo Rust. Duas equipes de cinco por padrão, com bots nas vagas livres.

## Jogar no Windows x64

1. Baixe o [BaciaLauncher.exe da última versão publicada](https://github.com/mateusdi/BaciaDosSinos/releases/latest/download/BaciaLauncher.exe) e execute para obter o jogo.
2. O cliente inicia no modo online. Para testar no próprio computador com bots, pressione **L** na seleção de classe.
3. Escolha uma classe com **1–5** e pressione **Enter**. Todos os clientes presentes precisam confirmar. Para jogar com alguém, entrem na seleção antes de confirmar.

A VPS recebe conexões DTLS em `186.202.102.242` na porta UDP 7001. O teste público funciona sem contas, sem fila de partidas e sem progresso permanente. O servidor aceita novos participantes na seleção de classe. Durante a partida, aguarde a próxima seleção ou use o modo local.

[Controles e build do cliente](game-client/README.md) · [Protocolo](shared/README.md) · [Arquitetura](docs/architecture.md) · [Plano completo](PROJECT.md)

## Executar o servidor

Com Rust estável e Cargo, execute na raiz do repositório.

```sh
cargo test --locked --workspace
cargo run --release --locked -p game-server
```

Por padrão, o processo escuta em `127.0.0.1` na porta UDP 7000. Encerre com Ctrl+C. A partida usa memória e dispensa PostgreSQL. O esquema de contas em database/migrations é para o [backend planejado](game-backend/README.md).

| Variável | Padrão | Uso |
|---|---|---|
| GAME_PORT | 7000 | Porta UDP local. Zero escolhe uma livre |
| GAME_PLAYERS | 10 | Total de jogadores e bots, de 2 a 100 |
| GAME_SECONDS | 900 | Tempo de fechamento da zona, de 10 a 3600 s |
| GAME_SEED | 42 | Semente inicial da partida |
| GAME_TICKS | 4294967295 | Limite de passos do processo |
| GAME_PROTOCOL | 2 | Use 1 apenas para regressão do protótipo plano |

A capacidade de 100 jogadores é experimental. Para medir apenas a simulação, rode `cargo test --release load -- --ignored --nocapture`. O teste `tools/check_server.py` usa o protocolo antigo.
