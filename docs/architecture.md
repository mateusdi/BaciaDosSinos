# Primeira etapa

A especificação exige autoridade do servidor, cliente Windows leve, squads de cinco e servidor portátil. O protótipo v2 contém cliente 3D, simulação a 30 Hz, snapshots a 15 Hz, cinco classes, bots, zona, coleta, combate, loja, captura e retorno. O cliente prevê o movimento na extensão C++20 e reconcilia os comandos no GDScript. Os demais personagens usam suavização visual.

No modo online, o gateway Godot headless de infrastructure/gateway.gd recebe DTLS em UDP 7001 e encaminha cada sessão por um socket local ao Rust em UDP 7000. O cliente usa o certificado público bacia.crt. A chave privada permanece na VPS. O modo local conecta diretamente por UDP em loopback. A arena de teste ainda não integra autenticação, persistência de resultados nem grupos sociais. Os diagramas descrevem o destino proposto.

```mermaid
flowchart LR
  UI[Godot 4 Compatibility] --> Net[GDExtension C++20]
  Net -->|intenções| IO[Transporte Rust]
  IO --> Validate[Validar entrada]
  Validate --> Sim[Simulação 30 Hz]
  Sim --> View[Filtrar por interesse 15 Hz]
  View -->|snapshots| Net
  Sim -->|resultado com match_id| Backend[Backend Rust]
  Backend --> DB[(PostgreSQL)]
```

```mermaid
sequenceDiagram
  participant C as Cliente Windows
  participant B as Backend
  participant P as Provedor
  participant S as Partida Windows ou Linux
  C->>B: Solicitar login
  B->>P: Abrir autorização no navegador com PKCE
  P-->>B: Retorno de código
  B-->>C: Sessão própria
  C->>B: Lobby via WebSocket, squad pronto
  B->>S: Reservar vagas
  B-->>C: Ticket individual
  C->>S: Resgatar uma vez em canal seguro
  loop Partida
    C->>S: Comandos numerados
    S-->>C: Estado e ack
  end
```

## Regras a validar

```mermaid
stateDiagram-v2
  Vivo --> Derrubado: socorro habilitado
  Derrubado --> Vivo: socorro concluído
  Vivo --> Eliminado: letal sem socorro
  Derrubado --> Eliminado: prazo ou finalização
  Eliminado --> Capturado: efeito elegível
  Eliminado --> Aguardando: sem captura
  Capturado --> Aguardando: prazo de 60 s
  Aguardando --> Vivo: ritual válido
```

Fim de partida encerra todos os estados. A câmera de espectador é independente. Proposta de ordem no mesmo tick — encerrar se necessário, expirar vínculos, resolver dano simultâneo, aplicar eliminação e captura atomicamente, validar rituais e verificar vitória. Use prazo exclusivo em ticks (1800 a 30 Hz). Um captor mantém uma vítima. Desconexão do captor solta o visual e preserva o prazo. Testar pedidos em 1799, 1800 e 1801 e reconexão.

Loot proposto por semente e região. Pesos experimentais para comum, incomum, rara, épica e lendária.

| Região | Comum | Incomum | Rara | Épica | Lendária |
|---|---:|---:|---:|---:|---:|
| Aldeia | 55 | 30 | 12 | 3 | 0 |
| Bosque | 45 | 32 | 17 | 5 | 1 |
| Ponte | 35 | 35 | 20 | 8 | 2 |

Gerar instâncias em memória, comparar, validar distância e capacidade, transferir uma vez por ID, equipar ou descartar. Na eliminação transferir para a bolsa. Ritual não duplica itens saqueados. Testar disputa entre dois coletores, repetição de requisição e saque simultâneo ao retorno. Definir com playtest o equipamento de retorno e se haverá derrubada.

## Plano de validação

1. Medir processo ocioso com GAME_TICKS=1800 e repetir com bots. Registrar build, CPU, RAM, SO, semente, tráfego e tempo por tick P50/P95/P99. Meta inicial de P99 abaixo de 33,33 ms. Os logs incluem o contador late e P50, P95 e P99 do processamento por passo em microssegundos, sem o sono entre passos.
2. Abrir dois clientes Windows na mesma máquina e comparar trajetórias com os vetores v1. Testar perda, jitter, desconexão, câmera sobre o ombro e correções. Exigir convergência após soltar e nenhuma aceleração por excesso de comandos. Comparar 20, 30, 60 e 64 Hz recalibrando o deslocamento por passo.
3. Construir aldeia, bosque e ponte com torre de referência. Pedra cinza, musgo frio e âmbar nos pontos interativos, silhuetas legíveis, iluminação pré-calculada, texturas pequenas, passos por superfície e sino direcional. Comparar Ultra Low e referência no mesmo percurso com FPS médio, 1% low e VRAM.
4. Testar Atirador e Selvagem antes de abrir outras classes. Medir latência de disparo e guarda. Carregar células vizinhas por distância com colisores simples independentes do LOD. Prototipar limites visuais de 16 magias, 8 discos e 4 correntes próximas, reutilizando buffers. Reduzir partículas distantes preservando avisos de ataque. Reavaliar após medir CPU e GPU.
5. Antes de LAN, validar transporte autenticado, tickets, orçamento por conexão e filtragem espacial. Testar dez jogadores antes de extrapolar para cem. Medir memória junto ao PostgreSQL na VPS de 1 GB.
