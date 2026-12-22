# Bacia dos Sinos

Monorepo do battle royale TPS. O primeiro executável simula movimento no plano XZ e replica posições entre clientes locais. Ainda não há autenticação, combate, mapa ou cliente gráfico. Use apenas para desenvolvimento local.

## Rodar

Com Rust estável e Cargo, na raiz do repositório, em PowerShell ou Bash, execute

```sh
cargo test --locked
cargo run --locked --release -p game-server
```

Encerre com Ctrl+C. O servidor escuta em 127.0.0.1 UDP. Ajuste GAME_PORT (7000, zero escolhe uma porta livre), GAME_PLAYERS (1–10, padrão 10) e GAME_TICKS (quantidade de passos até sair). Se a porta estiver ocupada, escolha outra. O processo imprime o endereço e contadores a cada minuto e ao completar o limite.

## Teste com dois clientes sintéticos

Com Python 3, execute a partir da raiz. O teste inicia seu próprio processo em porta livre por 45 ticks.

```powershell
cargo build --release --locked
python tools/check_server.py target/release/game-server.exe
```

No Linux, use `python3 tools/check_server.py target/release/game-server` após compilar. O workflow Dedicated server executa os dois caminhos. Os artefatos são destinados a testes locais.

## Integração

- [Contrato do cliente](shared/README.md) e [pasta Godot](game-client/README.md)
- [Arquitetura e validação](docs/architecture.md) e [decisões](docs/adr/001-foundation.md)
- [Escopo completo](PROJECT.md) e [backend previsto](game-backend/README.md)

O servidor não requer PostgreSQL. A primeira migração em database/migrations trata de contas. O script infrastructure/postgres.sh é para provisionamento administrativo em Ubuntu e pode reiniciar o cluster PostgreSQL 16 local. Não o execute para testar o jogo.
