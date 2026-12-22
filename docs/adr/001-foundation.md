# 001 — Fundação do protótipo

- Rust com biblioteca padrão e uma thread de simulação. Custo inicial baixo e sem dependências Cargo externas. Avaliar Tokio e ECS somente após perfilar. Separar entrada, passo e codificação permite substituir o transporte sem reescrever o movimento.
- UDP restrito ao loopback enquanto não houver autenticação. A alternativa para rede real é QUIC com datagramas. A mudança requer integração de bibliotecas nos dois lados e testes de sessão.
- Compartilhar bytes de referência no monorepo evita acoplar Godot ao Cargo. O custo é conferir duas implementações em CI. Godot e godot-cpp usam MIT, Rust usa MIT ou Apache-2.0 e PostgreSQL usa PostgreSQL License. Revisar licenças ao incorporar dependências.
- Manter partidas em memória. Gravar resultados no backend com chave única por partida e repetição idempotente. Isso evita bloquear ticks por I/O e exige planejar recuperação de falhas antes da produção.
