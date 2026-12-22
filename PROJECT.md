# Prompt mestre — Battle Royale TPS para PC

Atue como arquiteto de software e desenvolvedor sênior de jogos multiplayer em Godot 4, C++20 e Rust. Projete um Battle Royale original, competitivo, com combate em terceira pessoa, squads de cinco e servidor dedicado. Responda em português brasileiro. Use inglês para nomes de tipos, métodos, variáveis, módulos e contratos.

Comece pela arquitetura e pelo plano de validação da seção 15. Antes de propor mudanças, examine o repositório e preserve o que já funciona. Se o projeto estiver vazio, indique a estrutura inicial. Diferencie requisitos, hipóteses de design e resultados medidos. Quando houver uma decisão em aberto, proponha uma opção reversível e explique o impacto na jogabilidade e no desempenho.

## 1. Direção do jogo

- O cliente deve rodar no Windows, com prioridade para computadores de baixo custo e GPUs integradas. Busque FPS alto e estável, resposta rápida aos comandos e boa leitura do combate.
- O servidor dedicado deve rodar no Windows desde os primeiros testes, inclusive na mesma máquina do cliente, e permanecer portável para Linux em produção. O jogador deve conseguir iniciar uma partida local sem WSL, Docker ou uma máquina Linux.
- O servidor controla as regras e o resultado. O cliente captura comandos, prevê movimentos, interpola estados e apresenta o mundo.
- Cada squad comporta cinco jogadores. Haverá lobby para montar a equipe antes da fila, escolha de classe, equipamentos por classe, escudos para todos, roupas, skins de armas, lojas no mapa, retorno de aliados mortos e modo espectador.
- Direção artística definida — fantasia sombria de ação e aventura com estética de PlayStation 2. Arcos, lâminas, correntes, magia e arquitetura ancestral. O ambiente deve transmitir peso, mistério e perigo mesmo no modo gráfico mínimo. Evite armas modernas.
- Use Godot 4 estável com o renderizador Compatibility no cliente. Concentre o desenvolvimento em jogabilidade, conteúdo e otimização. Não construa uma engine própria. O servidor Rust executa a simulação independentemente do Godot.
- Hipótese de escala — 100 jogadores, 20 squads, 15 a 25 minutos, zona segura que encolhe, coleta de recursos e vitória do último squad com sobreviventes. Parametrize esses valores. Comece com poucos jogadores e bots.

### Direção de arte e som

Imagine o jogador atravessando uma casa de pedra ao entardecer. Ao sair, ele vê um templo recortado contra um céu de cobre, bandeiras rasgadas sobre uma ponte e uma faixa de selva quase azul. Um sino grave soa ao longe. A luz do altar ainda é visível entre os arcos. O jogador reconhece a rota de fuga, um inimigo de guarda e o limite de uma magia no chão de uma só vez.

Use as referências como vocabulário visual. Crie personagens, símbolos, construções, texturas, trilha e geografia próprios.

| Referência | Qualidade a aproveitar | Aplicação original |
| --- | --- | --- |
| Prince of Persia da era PS2 | Ruínas verticais, luz quente e passagens em diferentes alturas | Aquedutos quebrados, pátios de arenito, escadas e varandas conectando rotas |
| God of War da era PS2 | Escala monumental, ameaça e contraste | Grandes estátuas sem rosto, correntes de pedra e portões entalhados no penhasco |
| Yu-Gi-Oh! The Duelists of the Roses | Clima medieval ocultista e solenidade ritual | Brasões de casas rivais, mosaicos de altar, vitrais opacos e círculos gravados no solo |
| Free Fire | Ritmo de exploração e combate em pontos de interesse | Núcleos de saque separados por travessias, coberturas intermediárias e caminhos alternativos |

- Modele volumes simples com proporções expressivas. Pinte o desgaste, os sulcos e a sombra de contato nas texturas e nas cores dos vértices. Use materiais foscos e detalhes grandes que continuem legíveis a 720p. Evite o aspecto de formas geométricas lisas sem acabamento.
- Use arenito ocre, bronze oxidado e vinho nas áreas iluminadas. Reserve azul-petróleo e violeta apagado para as sombras. Destaque saídas por contraste de luminosidade. Use cor, contorno e movimento em conjunto para distinguir magia hostil, cura e interação. Evite pretos que escondam jogadores.
- Faça o Selvagem reconhecível pelo escudo largo, a Curandeira pelos discos, o Assassino pelas lâminas, o Atirador pelo arco e o Mago pelo cajado. Roupas alternativas devem preservar essas formas.
- Construa a tensão com vento em corredores, metal rangendo, tambores espaçados e silêncio antes dos eventos de zona. Limite fontes simultâneas por prioridade e distância. Passos próximos, bloqueios e avisos de ataque precisam continuar audíveis.

## 2. Classes e identidade de combate

Implemente cinco posições no squad. Mantenha a regra sobre repetir classes configurável. A quinta classe é o Mago.

| Classe | Função | Armas e dinâmica |
| --- | --- | --- |
| Selvagem | Tanker e proteção | Proposta de machado ou porrete e escudo grande. Pode avançar sob fogo frontal e cobrir aliados. |
| Curandeira | Cura e dano crítico | Discos cortantes que voam ao redor dela e atacam inimigos em alta velocidade, com alto dano crítico. Também cura e recupera companheiros. |
| Atirador | Precisão à distância | Proposta de arco e flechas como arma principal e besta pesada como alternativa de impacto. |
| Assassino | Flanco e combate próximo | Dois conjuntos alternáveis, uma espada presa a uma corrente e um par de adagas de corte rápido. |
| Mago | Controle de área e dano mágico | Proposta de cajado elemental, projéteis de fogo e zonas de gelo. |

### Selvagem e escudos universais

Toda classe pode equipar, erguer e guardar um escudo, inclusive a Curandeira e o Assassino. O servidor verifica orientação, ângulo, momento do bloqueio, vigor disponível e estado da arma. Ofereça indicação clara de defesa rompida.

Prototipe escudos leves para todos e uma variante pesada exclusiva do Selvagem. O escudo pesado cobre uma área frontal maior e pode interceptar projéteis destinados aos aliados atrás dele. Faça o bloqueio consumir vigor. Ao esgotá-lo, a guarda se rompe por um intervalo curto. Flancos, costas e ataques coordenados são respostas táticas. Evite permitir que um único disparo frontal comum elimine um Tanker saudável com a guarda ativa. Meça quantos ataques cada escudo suporta.

Defina como funciona a troca entre defesa e armas de duas mãos. Como ponto de partida, erguer o escudo interrompe a mira do arco, a recarga da besta, os golpes com duas adagas e o lançamento ofensivo dos discos. A órbita visual pode continuar. Teste se o tempo de transição é legível e responsivo.

### Atirador e sensação de disparo

Preserve o prazer de acertar um tiro sem depender de fuzis modernos. O arco permite variar a tensão e a cadência. A besta pesada oferece gatilho imediato quando carregada, estalo mecânico, recuo curto, projétil rápido, impacto sonoro por material e recarga perceptível. Compare as duas em um teste de combate. Use confirmação de dano validada pelo servidor. Permita reduzir tremor de câmera.

### Assassino

A espada acorrentada permite golpes em arco, alcance intermediário e recolhimento. As duas adagas favorecem aproximação, sequências rápidas e dano de curta distância. Defina alcance, janela de acerto, recuperação, custo de vigor e tempo de troca por conjunto. Evite dano duplicado no mesmo golpe. A corrente da arma e a corrente de captura após a morte são sistemas independentes.

### Curandeira

Os discos orbitam continuamente e podem ser lançados em sequência contra o alvo, atingir e retornar. Prototipe três discos, com quantidade configurável. Dê aos críticos alto impacto e limite a frequência de acertos por alvo. Teste uma escolha tática entre gastar discos no ataque ou mantê-los disponíveis para cura. Preserve a capacidade de suporte.

O servidor controla discos disponíveis, lançamentos, trajetórias relevantes para dano, colisões, críticos e retorno. O cliente reconstrói a órbita decorativa usando fase, velocidade e tempo sincronizado. Não envie transformações de cada disco ocioso por frame. Use varredura de trajetória para projéteis rápidos. Garanta legibilidade em lutas com várias Curandeiras.

### Mago

Proposta para o protótipo — o Mago usa um cajado para lançar bolas de fogo e criar zonas de gelo que reduzem a velocidade dos inimigos. O gelo pode fechar uma passagem enquanto o squad revive um aliado. Sinalize a área antes do impacto para permitir esquiva. Escudos podem bloquear projéteis frontais. Teste o custo de mana, o tempo de conjuração e a duração da lentidão sem permitir que efeitos sobrepostos imobilizem o alvo.

O servidor valida alcance, mana, recarga e alvos atingidos. O cliente desenha as partículas com limite por distância e mantém visível o contorno da área mesmo na qualidade mínima.

## 3. Armas, roupas, skins e inventário

- Modele permissões por dados de classe, categoria e item. O Mago não equipa nem usa a arma exclusiva do Atirador e vice-versa. Escudos universais são uma exceção explícita às restrições.
- Valide no servidor compras, equipamento, troca rápida, coleta, uso e tentativas de contornar restrições. Mostre na interface a classe exigida. Decida separadamente se é permitido transportar um item incompatível para um aliado.
- Permita trocar roupas e skins de armas no lobby, visualizar a combinação no personagem e guardar preferências por classe. Separe aparência, propriedade permanente e equipamento temporário da partida.
- Mantenha os cosméticos sem bônus de dano, mudança de colisão ou vantagem de visibilidade. Preserve a silhueta de cada classe e a leitura das armas.
- Transmita identificadores de cosméticos. Compartilhe malhas, esqueletos e materiais quando possível. Carregue texturas sob demanda com uma aparência provisória leve. Evite travamentos ao encontrar um squad com cinco combinações inéditas.

### Loot pelo mapa e nos inimigos eliminados

O jogador precisa conseguir uma arma melhor explorando o cenário ou vencendo um combate. Implemente o ciclo de encontrar, comparar, coletar, equipar, trocar, descartar e saquear. Os detalhes de raridade, distribuição e retorno abaixo são propostas iniciais de balanceamento.

**Exploração e distribuição**

- Distribua armas de classe, escudos, flechas, consumíveis de vida e mana, recursos para lojas e itens de captura em casas, ruínas, altares abandonados, trilhas, acampamentos e baús. Use pontos de aparecimento válidos no chão, sem objetos dentro de paredes ou sob o terreno.
- O servidor sorteia o conteúdo por partida usando tabelas de pesos por região e recipiente. Use sementes reproduzíveis em testes. Misture locais acessíveis com equipamento comum e locais disputados com maior chance de itens raros. Mantenha rotas alternativas de progressão.
- Prototipe uma arma básica por classe na entrada para evitar que o jogador fique indefeso por azar. Distribua melhorias compatíveis entre as regiões. Monitore o tempo até a primeira melhoria por classe e a frequência de pontos sem itens úteis.
- Na Bacia dos Sinos, espalhe suprimentos nas casas da aldeia, equipamentos intermediários em acampamentos no bosque e baús mais valiosos perto da torre. Teste se a torre concentra excessivamente os squads.

**Qualidade e escolha de armas**

| Raridade proposta | Exemplo de progressão para o Atirador |
| --- | --- |
| Comum | Arco de caça com atributos básicos |
| Incomum | Arco reforçado com preparação mais rápida |
| Rara | Arco recurvo com melhor alcance útil |
| Épica | Arco de guerra com maior impacto e tensão mais demorada |
| Lendária | Arco do Eclipse com disparo especial de recarga limitada |

Defina progressões equivalentes para machados, discos, adagas, espadas acorrentadas, cajados e escudos. Limite a diferença de poder entre níveis. Preserve oportunidades de defesa e contra-ataque. Não altere hitboxes por raridade. Identifique raridade por nome, símbolo e cor, sem exigir efeitos luminosos permanentes.

Ao olhar para um item, mostrar arma, classe, raridade e comparação com o equipamento atual. Exibir diferenças relevantes como dano, velocidade, alcance, gasto de vigor ou mana e tempo de recarga. Permitir equipar, guardar se houver espaço, trocar pelo item atual, marcar para o squad ou descartar. Não substituir uma arma automaticamente só porque outra tem raridade superior. Permitir levar uma arma incompatível a um aliado sem poder usá-la. Respeitar os espaços de equipamento do Assassino e o escudo universal.

**Saque após eliminação e relação com a corrente**

1. Ao derrubar um adversário, preserve o inventário até a eliminação confirmada. Na eliminação, transfira os itens temporários saqueáveis uma única vez para uma bolsa no último ponto acessível do abate. Não remova da conta roupas, skins, moedas permanentes ou desbloqueios.
2. A bolsa fica no chão enquanto a vítima é arrastada por 60 segundos. A corrente não move a bolsa. O efeito de captura consumido não pode voltar como loot. Permita saquear a bolsa imediatamente, independentemente do prazo de ressurreição.
3. Exiba a lista da bolsa em um painel rápido com comparação e coleta individual. Cada item retirado desaparece para todos. Se dois jogadores tentarem pegar a mesma arma, apenas uma operação pode vencer. Revalide distância, acesso físico, estado de vida e capacidade no servidor.
4. Na ressurreição, forneça o conjunto básico aprovado para o retorno, sem duplicar o inventário perdido. O jogador pode recuperar itens que ainda estejam na bolsa. Remova bolsas vazias e defina regras previsíveis de expiração para as restantes.
5. Ao equipar uma arma saqueada, aplique apenas aparências autorizadas para a conta de quem a equipou. A coleta não transfere propriedade de cosméticos.

**Desempenho e integridade**

Mantenha identificadores únicos para itens e bolsas, versão do conteúdo e operações idempotentes para coleta, troca e descarte. Represente cada bolsa por um único objeto visual. Não simule cada item com física contínua. Agrupe atualizações por área de interesse e envie a lista detalhada só ao abrir uma bolsa próxima. Use detecção de proximidade compartilhada, instanciamento por célula e ícones limitados por distância. Teste perda de pacotes, bolsa fechada durante uma troca, reconexão e muitas eliminações simultâneas na zona final.

## 4. Morte, corrente de captura e retorno ao jogo

Implemente uma mecânica original de captura temporária após a eliminação. O atacante que tiver o efeito habilitado poderá prender o adversário eliminado em uma corrente e arrastá-lo pelo mapa durante exatamente 60 segundos de simulação do servidor. O capturado acompanha o próprio personagem. Durante a captura não pode agir, causar dano nem ser revivido. Ao fim do minuto, fica disponível para ser revivido pelos companheiros. O fim da corrente não o ressuscita automaticamente.

A ativação ou compra ocorre antes da eliminação. Proposta inicial para teste — item chamado Elo do Cativeiro, adquirido em loja com recursos da partida ou ativado a partir do inventário. Uma compra pode armar uma carga automaticamente. A próxima eliminação válida consome uma carga. Não presuma venda por dinheiro real. Teste o efeito sobre o tempo de espera e a vantagem de quem já está vencendo.

### Estados e transições

| Estado | Evento | Próximo estado |
| --- | --- | --- |
| Vivo | Dano letal | Derrubado, se habilitado, ou eliminado |
| Derrubado | Aliado conclui socorro | Vivo |
| Derrubado | Finalização ou fim do prazo | Eliminado |
| Eliminado | Abate elegível com efeito ativo | Capturado |
| Eliminado | Sem captura | Aguardando retorno |
| Capturado | Fim dos 60 segundos | Aguardando retorno |
| Aguardando retorno | Aliado conclui ritual válido | Vivo |
| Qualquer estado | Fim da partida | Encerrado |

Diferencie o socorro de quem está derrubado da ressurreição de quem já morreu. Resolva eliminação e início da captura na mesma operação do servidor para impedir uma ressurreição concorrente. O modo espectador é uma condição de câmera independente do estado de vida.

### Regras propostas para casos extremos

- Uma vítima por captor de cada vez. Uma nova eliminação não reinicia o relógio nem consome carga se o captor já estiver ocupado. Evite capturas encadeadas e créditos duplicados.
- Se o captor morrer, cair em área inacessível ou abandonar a partida, solte o vínculo visual em local seguro e preserve o prazo original para o retorno. Se a vítima reconectar, restaure o estado e o tempo restante.
- Se o squad inteiro ficar sem jogadores capazes de reviver alguém, encerre sua participação conforme a regra de vitória. Corpos capturados não contam como sobreviventes.
- Teste abates simultâneos, desconexão no último segundo, troca de área do mapa, partida encerrada durante a captura e pedidos de retorno exatamente no instante de liberação.

### Ressurreição

Prototipe um altar junto a algumas lojas. Depois da liberação, um aliado vivo pode selecionar o companheiro morto e canalizar um ritual interrompível. Verifique no servidor equipe, alcance, disponibilidade, segurança do ponto de retorno e eventual custo. Uma tentativa concluída deve cobrar uma única vez e gerar um único personagem. Informe no HUD quem pode retornar, o tempo restante e onde estão os altares disponíveis. Mantenha custos, duração, equipamento de retorno e limites ajustáveis.

### Corrente sem sobrecarga

- Represente a captura no servidor com identificadores de captor, vítima e vínculo, instante inicial, fim, estado e referência de posição segura. Use o relógio da simulação. O cliente só apresenta a contagem.
- O corpo arrastado é visual, sem colisão ofensiva, capacidade de bloquear passagem ou física completa por elo. Use uma amostra curta do caminho recente do captor, animação de arrasto e ajuste simples ao terreno. Limite consultas de chão, suavize curvas e corrija posições inválidas.
- Perto da câmera, desenhe uma curva com poucos segmentos e elos instanciados. A média distância use uma faixa simplificada. Longe ou fora da visão, suspenda os efeitos decorativos. Preserve a visualização da própria captura com um orçamento dedicado.
- Replicar início e fim com entrega confiável, deduplicação e recuperação por snapshot. Reutilizar a movimentação já enviada do captor. Evitar transmitir elos, ossos, ragdolls e cronômetros a cada tick.
- Testar portas, escadas, curvas, água, selva, desníveis, teleporte corretivo e passagem entre células. Medir custo incremental com 0, 1, 10 e 25 capturas simultâneas, em locais dispersos e concentrados.

## 5. Câmera TPS e espectador

- Câmera sobre o ombro com troca de lado, prevenção de atravessamento de paredes, mira aproximada, campo de visão e sensibilidades configuráveis. Avaliar visão em primeira pessoa para miras especiais.
- Resolver a diferença entre a linha de visão da câmera e a saída do projétil para impedir disparos através de obstáculos.
- Após a morte comum, permitir alternar entre aliados vivos e acompanhá-los até a ressurreição. Durante o arrasto, priorizar câmera externa acompanhando o próprio corpo, com temporizador, movimento suave e opção de reduzir oscilação. Ao soltar a corrente, voltar à observação do squad.
- Não conceder câmera livre, visão através de paredes, dados ocultos ou acesso ao inventário do inimigo. Restringir no servidor quais entidades e informações o espectador recebe. Avaliar o risco de a câmera da captura revelar posições inimigas e limitar seu enquadramento e marcadores.
- Ao reviver, restaurar câmera, controles e HUD sem criar outra sessão. Lidar com aliado observado que morre ou desconecta.

### Assistência de mira configurável

Inclua assistência de mira no cliente TPS. O jogador escolhe a direção e o momento de atacar. Como proposta inicial, reduza gradualmente a sensibilidade quando a mira se aproximar do tronco visível de um adversário. Ao afastar a mira, restaure a sensibilidade suavemente. Não mova a câmera sem comando, não trave em alvos e não automatize disparos, tiros na cabeça ou compensação da trajetória.

- Ofereça as opções Desligada, Leve e Moderada nas configurações, com preferências independentes para controle e mouse. Comece com Leve no controle e Desligada no mouse. Salve por perfil, respeite os limites do modo de jogo e teste esses padrões antes de fixá-los.
- Ative apenas durante a mira manual de ataques direcionais, como arco, besta, lançamento de discos e projéteis do Mago. Ajuste intensidade, cone angular e alcance por arma e zoom. Preserve a necessidade de antecipar o movimento e calcular a queda das flechas. Não interfira em golpes corpo a corpo, cura, magia de área, defesa, captura ou espectador.
- Considere somente inimigos vivos, visíveis e dentro do alcance. Verifique a visão desde a câmera e a linha de saída do projétil. Ignore aliados, alvos ocultos por cobertura ou efeitos que bloqueiam a visão e pontos protegidos por escudo. Cancele a assistência ao perder visibilidade, sem indicar a presença de inimigos atrás de objetos.
- Quando dois alvos se cruzarem, priorize a proximidade angular ao centro da mira e evite alternância brusca entre candidatos válidos. Nenhuma troca deve puxar a câmera. Permita ao jogador afastar a mira a qualquer momento.
- Reutilize as entidades já disponíveis no cliente. Filtre por distância e ângulo antes de testar visibilidade de poucos candidatos. Sem visibilidade confirmada, suspenda o auxílio. Não solicite dados extras de adversários ao servidor. O servidor continua validando direção, disparo, colisão, escudo e dano.
- No campo de treino, permita comparar os níveis contra alvos parados e móveis. Meça precisão, tempo para adquirir o alvo e custo de CPU por dispositivo e arma, mantendo a mesma sensibilidade de base.

## 6. Mapa, selva e lojas

Crie um mapa original contínuo com casas exploráveis, aldeias, selva densa, clareiras, trilhas, desníveis e pontos de interesse. Distribua cobertura para aproximação do Selvagem e do Assassino, linhas de tiro para o Atirador e rotas de flanco. Planeje saídas alternativas para casas e lojas. Garanta que a câmera TPS funcione dentro de construções.

Espalhe lojas físicas pelo mapa. Prototipe compras de consumíveis, escudos, armas da classe e cargas de captura usando recursos coletados na partida. Exiba preço, saldo, compatibilidade e confirmação. O servidor verifica proximidade, estado do jogador, saldo, estoque e elegibilidade. Processe débito e entrega de forma atômica e idempotente. Compras repetidas por retransmissão de rede não podem duplicar itens. Separe essas lojas do inventário cosmético permanente.

### Proposta de mapa original — A Bacia dos Sinos

Um aqueduto rompido divide uma bacia cercada de montanhas. Uma torre partida marca o centro e permanece visível de quase toda a área aberta. Use seu perfil para orientar o jogador mesmo à distância.

| Região | Decisão de jogo | Identidade visual |
| --- | --- | --- |
| Torre do Sino | Disputar saque central ou contornar pelo canal seco | Arcos altos e um sino de bronze suspenso |
| Aldeia das Cinzas | Buscar equipamento em casas com duas saídas e comércio no pátio | Telhados queimados e faixas de tecido vinho |
| Bosque dos Votos | Flanquear a estrada por trilhas com cobertura | Árvores retorcidas e pedras votivas claras |
| Cisternas | Cruzar sob a ponte protegido de flechas ou subir para vigiar o vale | Água rasa, pilares escuros e paredes úmidas |
| Santuário do Poente | Arriscar o ritual de retorno ou seguir até outro altar | Escadaria quebrada, vitral âmbar e dois acessos laterais |

Crie primeiro um trecho ligando aldeia, bosque e ponte, com a torre ao fundo. Posicione uma loja, um altar e rotas de aproximação com riscos distintos. Para o mapa completo, distribua altares e lojas por mais de uma região. Teste os tempos de travessia, linhas de tiro e círculos finais para evitar que uma única passagem ou terreno elevado decida a partida. Não reproduza a planta de um mapa existente.

## 7. Renderização de mundo aberto com prioridade para FPS

Use a sensação de profundidade de mundos abertos clássicos como GTA San Andreas apenas como referência técnica. Preserve o horizonte e a orientação espacial enquanto reduz custo com a distância. Projete cenários próprios.

| Faixa visual | Tratamento inicial |
| --- | --- |
| Próxima | Geometria completa, texturas adequadas à tela, animações detalhadas e sombras próximas |
| Intermediária | LOD simplificado, mipmaps menores, menos sombras e atualizações de animação reduzidas |
| Distante | HLOD por grupo de casas, árvores em impostores, relevo simplificado e materiais baratos |
| Horizonte | Silhuetas de terreno e pontos de referência com névoa atmosférica para suavizar transições |
| Fora da visão ou oculto | Descartar trabalho de desenho invisível e reduzir atualizações puramente cosméticas |

- Divida o mapa em células. Carregue e descarregue conteúdo de forma assíncrona por proximidade, velocidade e direção de deslocamento. Mantenha uma margem em torno do jogador e antecipe mudanças de câmera de espectador. Limite uploads para a GPU por frame.
- Selecione LOD por tamanho projetado na tela, distância, FOV e orçamento. Use histerese para evitar troca repetitiva de modelo nos limites. Ao mirar, preserve a nitidez necessária para reconhecer alvos.
- Combine frustum culling, descarte por oclusão quando compensar, instanciamento de árvores e casas, mipmaps, texturas comprimidas, iluminação pré-calculada, lotes de desenho e controle de transparências na selva.
- Separe reduzir detalhe de objetos distantes de reduzir a resolução da tela inteira. Use resolução dinâmica opcional quando a GPU for o gargalo. Em gargalo de CPU, reduza trabalho de animação decorativa, chamadas de desenho e atualizações secundárias.
- Preserve a cobertura competitiva. Uma parede, pedra ou moita relevante não pode desaparecer no preset mínimo e revelar um adversário. Mantenha silhuetas simplificadas, colisões e coerência entre o que se vê e o que bloqueia um disparo. O descarte gráfico não altera a simulação autoritativa.
- Ofereça Ultra Low, Low, Medium, High e Ultra. Ajuste sombras, partículas, vegetação decorativa, reflexos, distância de detalhes e efeitos separadamente. Use limites de memória, substitutos leves e liberação gradual de recursos.
- Meta exploratória de 720p e 60 FPS, com orçamento de 16,67 ms por frame. Avalie também 30 FPS estáveis em equipamento extremo. Referência de teste — Core i3 de terceira geração, 4 GB de RAM e Intel HD 4000. Verifique compatibilidade de drivers e do sistema. Não prometa FPS antes de medir.

### Como preservar a atmosfera no modo Ultra Low

- Comece a produção pela qualidade mínima. Use céu panorâmico pintado, luz fixa, sombras pintadas ou pré-calculadas, névoa simples por distância e silhuetas distantes. Simule fachos de luz pontuais com geometria econômica. Dispense névoa volumétrica, reflexos em tempo real, iluminação global dinâmica e pós-processamento pesado.
- Prototipe texturas de 256 ou 512 pixels para objetos comuns e atlas de até 1024 pixels para conjuntos de cenário. Ajuste após avaliar nitidez e memória. Reutilize módulos de parede, telhado, escada e arco com variação por cor e orientação. Preserve a qualidade do HUD e das miras.
- Use LOD de malhas e faixas de visibilidade do Godot. Agrupe vegetação repetida com MultiMesh por célula, evitando um único lote para a selva inteira. Compare a oclusão ativada e desativada em interiores e áreas abertas. Meça o custo de transparências sobrepostas nas copas.
- Use sombra simples de contato sob jogadores na configuração mínima. Concentre efeitos de magia em formas animadas, faixas e texturas pequenas. Desligar partículas extras nunca pode remover o aviso de uma área de dano. Preserve a mesma distância de identificação de ameaças entre presets.
- Mantenha um inventário de custos por cenário com chamadas de desenho, triângulos visíveis, memória de texturas, tempo de CPU e GPU. Defina limites a partir do protótipo no PC de referência. Não reduza automaticamente a qualidade gráfica por causa de atrasos de rede.

## 8. Login, progressão e lobby

Ofereça Entrar com Google, Entrar com Facebook e Jogar como visitante. O visitante recebe uma conta persistente, UUID, apelido provisório, inventário, nível, experiência e estatísticas. Guarde uma credencial revogável no armazenamento protegido do Windows. UUID sozinho não autentica. Avise sobre o risco de perder acesso e permita vincular Google ou Facebook posteriormente, mantendo o progresso.

Use navegador externo, OAuth 2.0 e OpenID Connect quando suportado, fluxo de código, PKCE quando aplicável, state e nonce conforme o protocolo. Valide a identidade no backend. Não inclua segredos de provedores no cliente. Exija comprovação das contas ao vincular. Não una contas por coincidência de e-mail. Use sessões próprias, acesso curto, renovação rotativa, revogação, limitação de requisições e tickets de partida temporários de uso único.

### Lobby de formação de squads

- Mostrar os cinco espaços, personagens com as roupas e armas escolhidas, apelidos, classe, líder, conectividade e estado Pronto.
- Permitir criar squad, convidar e aceitar amigos, entrar por código, sair, remover integrante pelo líder e transferir liderança. Tratar reconexões e saída do líder.
- Permitir escolher classe, escudo, conjunto de armas e aparência. Mostrar incompatibilidades antes da fila. Se alguém alterar a composição após confirmar, revalidar a prontidão.
- Oferecer preenchimento de vagas por matchmaking como opção inicial. Impedir duplicação de jogador em squads, excesso de vagas e entrada em duas filas ao mesmo tempo.
- O backend controla a composição, reserva o servidor, emite tickets individuais e envia o grupo à mesma partida. Ao final, retornar ao lobby mantendo o squad quando possível.

### Chat de voz do squad e por proximidade

- **Squad** — permitir conversa por voz no lobby e durante a partida. Somente integrantes do mesmo squad podem ouvir, independentemente da distância no mapa.
- **Proximidade** — oferecer durante a partida um segundo canal opcional. Aliados e adversários próximos podem ouvir a fala com áudio direcional e volume que diminui com a distância. O servidor determina os ouvintes pela posição dos personagens na mesma partida. Proposta inicial para teste — raio configurável de 20 metros.
- **Controles** — manter o squad como canal padrão. Propor V para falar com o squad e B para falar por proximidade, com teclas remapeáveis. A proximidade exige pressionar para falar e tem prioridade enquanto a tecla estiver pressionada. Enviar a voz a um único canal por vez, sem retransmitir a conversa do squad para adversários. Permitir ouvir os dois canais ao mesmo tempo.
- **Interface e privacidade** — mostrar quem está falando e destacar o canal de transmissão. Ao transmitir por proximidade, exibir “Inimigos próximos podem ouvir”. Permitir ajustar volume por canal, silenciar jogadores, desligar o microfone e desativar a proximidade por completo. Exigir ativação explícita do microfone e da proximidade. Não gravar conversas.
- **Captura e espectador** — durante os 60 segundos de arrasto, o capturado mantém a voz do squad e pode falar e ouvir por proximidade, inclusive com quem o arrasta. Usar a posição do corpo arrastado e respeitar o raio, o silenciamento e as preferências de cada jogador. Ao terminar o arrasto, manter apenas o canal do squad durante a espera pelo retorno. Desativar a proximidade para espectadores e demais eliminados sem vínculo ativo. Nunca usar a posição da câmera para determinar quem ouve. Restaurar as preferências após a ressurreição.
- **Rede** — validar a participação no squad e na partida antes de encaminhar o áudio. Separar o tráfego de voz dos comandos de combate. Se a voz falhar, manter a partida ativa.

## 9. Arquitetura e tecnologias

| Componente | Direção |
| --- | --- |
| Cliente | Godot 4 estável, Compatibility, cenas e recursos nativos. GDScript tipado para interface e composição de cenas. C++20 via GDExtension e godot-cpp para integração de rede e trechos críticos medidos |
| Partidas | Rust headless, executável independente para Windows e Linux. Avaliar Tokio para I/O, workers dedicados ou Rayon para CPU, Bevy ECS e Rapier |
| Backend | Rust, monólito modular com arquitetura hexagonal. Avaliar Axum, Tokio, SQLx e PostgreSQL. Adicionar Redis se houver necessidade medida |
| Comunicação | HTTPS para autenticação e APIs, WebSocket para lobby, transporte seguro sobre UDP para partidas. Avaliar bibliotecas maduras e QUIC com datagramas |
| Contratos | Esquemas binários versionados, exemplos de pacotes e testes de compatibilidade C++ e Rust |

Mantenha um monorepo com game-client, game-server, game-backend, shared, database/migrations, infrastructure, tools, benchmarks e docs. Respeite a organização nativa do Godot e do Cargo. Restrinja CMake à extensão C++ quando aplicável. Compartilhe contratos, constantes e casos de teste sem criar dependência do renderizador no servidor.

No backend, divida autenticação, sessões, jogadores, cosméticos, inventário, lobby, squads, matchmaking, progressão, ranking, amigos e resultados em módulos. Separe domínio, aplicação, infraestrutura e apresentação quando isso tornar o código mais claro. Use adaptadores para provedores de login. Extraia serviços independentes conforme medições e necessidades operacionais.

No cliente, mantenha project.godot, cenas, recursos, materiais, scripts, extensão nativa, testes e perfis de exportação em game-client. Fixe versões compatíveis do editor, templates de exportação e godot-cpp. Use Blender e glTF para a produção de modelos. Documente a importação, os níveis de detalhe, as colisões simples e os materiais compartilhados. Use os sistemas de câmera, animação, som, entrada e física local do Godot. Não mantenha um segundo renderizador ou uma segunda estrutura de cenas.

No servidor Rust, use simulação em passo fixo e ECS quando útil. Para a previsão local, comece com regras de movimento explícitas, colisores simplificados e os mesmos casos de teste em C++ e Rust. Meça divergências em escadas, rampas, portas e esquinas. O servidor corrige a posição final. Não dependa de determinismo entre motores. Envie comandos e snapshots em lotes entre a extensão e as cenas e evite uma chamada nativa por objeto decorativo a cada frame.

### Ambiente inicial no Windows

Documente como abrir o projeto no editor e como exportar o cliente Windows em Release por linha de comando, sem exigir MCP. Forneça instruções reproduzíveis em PowerShell para preparar dependências, compilar, aplicar migrations, iniciar backend, iniciar servidor headless, abrir dois clientes e executar bots. Parametrize endereços, portas, sementes e limites de jogadores. Suporte localhost e testes LAN configuráveis. Inclua configuração de desenvolvimento sem segredos, logs por processo, encerramento limpo e diagnóstico de portas ocupadas. Mantenha compilação e testes no Windows e no Linux. Isole otimizações específicas de cada sistema operacional.

## 10. Rede, paralelismo e autoridade

- O cliente envia intenções. O servidor valida movimento, posição, alcance, colisões, munição, vigor, escudos, habilidades, críticos, compras, capturas, retorno, zona, eliminações e vitória.
- Use previsão local, reconciliação, interpolação, compensação de latência limitada e histórico suficiente para validar ataques. Teste a interação entre disparo, guarda e latência. Defina a ordem de resolução no mesmo tick.
- Use snapshots incrementais, quantização adequada, números de sequência, agrupamento de pacotes, canais com confiabilidade seletiva, controle de congestionamento, proteção contra repetição e recuperação após perdas. Não use JSON no caminho crítico. Use bibliotecas consolidadas de transporte e criptografia.
- Aplique particionamento espacial e áreas de interesse por jogador ou câmera autorizada. Limite tráfego por conexão. Nunca envie o mapa inteiro em cada tick. Separe relevância de rede e visibilidade gráfica.
- Teste 30 Hz primeiro. Compare 20, 60 e 64 Hz e avalie 128 Hz se houver justificativa. A 30 Hz, cada tick dispõe de 33,33 ms. Separe frequências de simulação, comandos, snapshots e renderização.
- Separe I/O de simulação pesada. Use filas limitadas, threads persistentes e distribuição de tarefas por dependência. Evite uma thread por jogador e pools competindo pelos mesmos núcleos. Avalie processos independentes por partida, inclusive em CPUs de dois e quatro núcleos.
- Use SoA, SIMD, arenas, pools de memória, double buffering e estruturas sem bloqueio onde o profiler justificar. Mantenha alternativas compatíveis com hardware antigo. Evite alocações repetidas em loops críticos.
- Mantenha estado da partida em memória. Não consulte o banco por tick. Persista resultados com idempotência, retentativas e identificação de partida. Proteja sessões, limite pacotes inválidos e registre anomalias sem expor dados sensíveis.

## 11. Persistência e contratos

Modele PostgreSQL com migrations, chaves estrangeiras, índices e restrições. Comece com:

- player — UUID, nickname, level, experience, status, created_at, updated_at, last_login.
- player_identity — id, player_id, provider, provider_user_id, email opcional, created_at. Unicidade por provedor e identificador externo.
- player_session — id, player_id, refresh_token_hash, created_at, expires_at, revoked_at.
- character_class, ability, item, weapon, class_weapon, cosmetic, player_inventory, player_loadout, player_statistics, player_progression e player_friend.
- squad, squad_member, match, match_player e match_result. Defina o que fica apenas em memória e o que precisa persistir.

Especifique rotas de visitante, início e retorno de login social, vinculação, renovação, logout, perfil, equipamentos, lobby, convites, prontidão, fila e emissão de tickets. Defina tabelas de distribuição de loot e instâncias temporárias de itens e bolsas na memória do servidor. Defina eventos de geração, coleta, troca, descarte, saque, conexão, combate, captura, espectador, compra, retorno e encerramento. Documente autorização, erros, idempotência e versões.

## 12. Legibilidade obrigatória

Escreva código que outro desenvolvedor consiga ler, depurar e alterar com confiança. A revisão humana faz parte do aceite.

- Dê nomes precisos às ações e estados do jogo. Prefira funções coesas, fluxo direto, retornos antecipados e responsabilidades claras. Evite aninhamento profundo, expressões enigmáticas, abreviações obscuras e duplicação.
- Modele estados e transições explicitamente. Evite combinações ambíguas de booleanos. Use unidades claras para tempo, distância, ângulo e velocidade. Centralize parâmetros de balanceamento.
- Explique em comentários as decisões difíceis, invariantes, propriedade de memória, sincronização e motivos de otimizações. Evite comentários que apenas repetem a linha seguinte.
- Use RAII e propriedade explícita em C++. Em Rust, use tipos de domínio e erros tratáveis. Isole unsafe e FFI, documente as garantias de segurança e cubra os limites com testes.
- Evite arquivos gigantes, funções com múltiplas responsabilidades, hierarquias artificiais, abstrações especulativas e código comprimido para parecer otimizado. Prefira a solução legível quando o ganho de uma alternativa complexa não estiver medido.
- Aplique clang-format, clang-tidy, rustfmt e Clippy. Inclua testes de regressão e exemplos de execução. Preserve comportamento existente e revise o diff antes de concluir.
- Entregue implementações compiláveis. Informe comandos executados, resultados reais, pendências e limitações de ambiente. Nunca declare que um teste passou sem executá-lo.

## 13. Critérios de desempenho e aceitação

Construa um percurso reproduzível por aldeia, interior de casa, selva, horizonte, loja, combate e troca de câmera. Use a mesma semente, resolução e configuração nas comparações. Rode testes com e sem captura, discos e cosméticos. Meça separadamente cliente e servidor, inclusive com ambos no mesmo PC.

| Cenário | Verificação |
| --- | --- |
| Assistência de mira | Testar desligada, leve e moderada em controle e mouse, alvos cruzados, troca de ombro, escudo, cobertura, zoom e ausência de comando. Comparar a 30 e 60 FPS |
| Travessia rápida e mira longa | Tempo dos frames, picos de carregamento, transições de LOD e cobertura preservada |
| Magias, discos, escudos e correntes em combate | Custo por efeito, acertos únicos, bloqueio frontal e flancos |
| Captura de 60 segundos | Retorno negado antes do prazo, liberado no limite e nunca automático |
| Espectador e reconexão | Câmera correta, sem posição oculta, temporizador preservado e controle restaurado |
| Loot no mapa e em abates | Melhorias por classe, disputa simultânea pelo mesmo item, bolsa imóvel durante a captura e ausência de duplicação após reviver |
| Loja e altar | Sem débito duplicado, armas incompatíveis recusadas e retorno único |
| Lobby | Cinco vagas, convites concorrentes, troca de líder e entrada conjunta na partida |
| Voz | Com dois aliados e um adversário, validar privacidade do squad, entrada e saída do raio, troca de canal sem áudio duplicado, silenciamento, conversa entre captor e capturado, corte da proximidade ao fim do arrasto, retorno e reconexão. Medir uso de CPU e banda com falas simultâneas. |
| Conta visitante vinculada | Preservação de roupas, skins, progressão, inventário e identidade |
| Rede instável | Comportamento sob perda, atraso, jitter, duplicação e reordenação de pacotes |

Registre FPS médio, 1% low, tempo de frame e tick em P50/P95/P99/P99.9, CPU por núcleo, GPU, RAM, VRAM, alocações, draw calls, banda por jogador, pacotes por segundo, filas, perda, jitter e ticks atrasados. Compare um cenário de referência com cada recurso ativado. Use Tracy, Criterion e ferramentas de plataforma conforme necessário.

Crie bots headless que se movimentem, lutem, comprem e revivam. Aumente de 10 para 50 e 100 jogadores por partida. Depois avalie 1.000, 10.000 e 100.000 jogadores distribuídos por partidas e máquinas, conforme os recursos disponíveis. Diferencie conexões ociosas de jogadores ativos. Não extrapole resultados como capacidade garantida.

### Teste de aceitação visual e de desempenho

Execute o cliente exportado em Release fora do editor. Para aferir o PC do jogador, rode o servidor em outra máquina. Registre também o teste local com servidor e cliente juntos, identificado separadamente. Use três passagens do mesmo percurso, separe carregamento inicial e repetições e registre resolução interna real, hardware, drivers e versão do Godot.

1. Compare o cenário de formas simples com a versão artística, mantendo câmera e combates idênticos. Acrescente por etapas iluminação, vegetação e efeitos para localizar o custo de cada camada.
2. Na entrada da aldeia, confirme que a torre distante orienta o jogador. Ao atravessar o bosque, verifique se o inimigo não some nas sombras. Na ponte, teste discos, magias, corrente e vários escudos em combate simultâneo.
3. Salve capturas nos mesmos pontos em Ultra Low e High. Confirme que a atmosfera, as coberturas e os avisos continuam legíveis na qualidade mínima. Registre o percentual de frames acima de 16,67 ms e 33,33 ms, além da média e do 1% low.
4. Se o desempenho ficar abaixo da meta, identifique o gargalo com o profiler, ajuste uma variável e repita a medição. Se não houver acesso ao hardware de referência, marque a meta como pendente.

## 14. Ordem de desenvolvimento sugerida

1. Fundação do monorepo, builds Windows e Linux, testes, logs e benchmark vazio.
2. Protótipo jogável no Windows com servidor dedicado, dois clientes, câmera TPS, trecho jogável da Bacia dos Sinos em Ultra Low e comparação visual com o cenário simplificado.
3. Combate de Atirador contra Selvagem. Validar sensação de disparo, assistência de mira por dispositivo, bloqueio, latência e estabilidade dos frames.
4. Assassino, Curandeira e Mago. Testar troca de armas, discos, críticos, magias e escudo universal.
5. Loot em casas e baús, troca de armas, eliminação, saque da bolsa, captura, espectador, loja, altar e ressurreição. Medir custo antes de ampliar o mapa.
6. Autenticação social e visitante, persistência, personalização, formação dos squads, lobby e matchmaking.
7. Battle Royale completo com zona, coleta, resultados e retorno ao lobby.
8. Testes de carga, ajustes de balanceamento, compatibilidade com PCs fracos e implantação Linux.

## 15. Primeira entrega solicitada ao agente

Antes de implementar o jogo completo, produza um documento de arquitetura e um plano do primeiro protótipo executável. Entregue:

1. Requisitos confirmados, decisões propostas e perguntas de design ainda abertas.
2. Diagramas Mermaid de componentes, autenticação, lobby, comunicação em partida, distribuição de tarefas e infraestrutura Windows/Linux.
3. Máquina de estados de morte, captura, espectador e retorno, com relógio autoritativo e tratamento das disputas no mesmo tick.
4. Estrutura de diretórios, dependências, licenças, contratos C++/Rust, persistência e migrations.
5. Estratégia de LOD, streaming de mapa, física, memória e orçamento para magias, discos e correntes.
6. Plano de validação com dois clientes Windows, bots e medições comparáveis. Inclua critérios de aceitação, riscos e sequência das entregas.
7. Guia de arte para o trecho jogável com paleta, silhuetas, iluminação, materiais, som e comparações planejadas entre presets.
8. Fluxo de loot desde a geração até o saque e a ressurreição, com tabela de raridades, distribuição por região e testes de concorrência.
9. Registros curtos de decisões arquiteturais em docs/adr. Explique cada escolha importante, alternativas e custo de mudança.

Priorize provar cedo que o combate é divertido e que a câmera, o mapa e a rede funcionam nos computadores pretendidos. Preserve as regras obrigatórias e identifique claramente qualquer compromisso entre fidelidade visual, latência e desempenho.



## 16. Modos, comunicação e distribuição

- Solo usa equipes de um, Duo de dois e Squad de até cinco. A vitória pertence à última equipe com sobreviventes. Solo não oferece ritual por aliado. Na sala de teste o primeiro cliente escolhe com N. Separar filas por modo quando houver matchmaking.
- Chat de texto por equipe com Y. Enter envia e Esc cancela. Microfone e proximidade começam desligados. M ativa o microfone, T transmite à equipe, P permite proximidade e H transmite a até 20 metros. H tem prioridade. Estas teclas substituem a proposta da seção 8 para evitar conflito com espectador e loja.
- Validar volume, direção, privacidade, captura e reconexão com dois computadores. Faltam controles remapeáveis e compressão de voz.
- O launcher Windows consulta a última release no GitHub, compara SHA-256, instala o pacote completo em pasta por versão e preserva a instalação anterior em caso de falha de download. O launcher em si é atualizado manualmente.

## 17. Estado do protótipo em 22/12/2026

Desenvolvimento pausado para teste no Windows. A versão publicada a partir de `28eba0b` inclui cliente Godot 4.4.1, extensão C++20 de rede e previsão, servidor Rust a 30 Hz e snapshots a 15 Hz. Há cinco classes, bots, combate, loot, loja, captura, ritual, zona e vitória por equipe. O mapa de teste inclui ponte, torre sineira e aldeia.

O serviço `bacia-match` escuta em localhost na porta UDP 7000. O gateway `bacia-dtls` atende em `186.202.102.242:7001` via UDP. O [site](http://186.202.102.242/) aponta para o [launcher Windows](https://github.com/mateusdi/BaciaDosSinos/releases/latest/download/BaciaLauncher.exe). O acesso de teste é livre e sem progresso persistente.

### Teste no Windows

1. Abrir o launcher e confirmar o download e a inicialização. Abrir novamente para verificar a reutilização da instalação.
2. Entrar com dois computadores em redes distintas. Aguardar ambos na seleção antes de confirmar. O primeiro jogador escolhe o modo com N. Cada jogador escolhe a classe com 1–5 e confirma com Enter. L alterna para o modo local.
3. Conferir câmera, salto, escadas, correções de posição, animações e FPS. Registrar GPU, resolução e classe. Testar chat, microfone real, direção e corte por distância. F7 e F8 ajustam os volumes. O comando `/mute 2` alterna o silêncio do jogador 2.
4. Registrar falhas com modo, horário, passos de reprodução e resultado observado.

### Evidências e pendências

Os builds Windows e Linux passaram. O ZIP publicado foi conferido por SHA-256. Os testes automatizados cobriram roteamento nos três modos e reconciliação sob perda e atraso. A conexão ao IP público foi testada a partir da própria VPS. Ainda falta validar o acesso de outra rede e o desempenho gráfico no notebook.

Na retomada, priorizar falhas do teste Windows. Depois implementar visitante persistente, Google, Facebook, vínculo de contas, lobby com convites, matchmaking e gravação de resultados no PostgreSQL. A capacidade de 100 jogadores reais continua sem validação.

## 18. Revisão local de cliente e arena — implantação pendente

### Agente Linux — atualizar junto com o cliente Windows

- Usar a mesma revisão nos dois lados. A arena incorpora game-client/map.txt na compilação. Há 44 árvores novas com colisão. Misturar builds causa correções de movimento e divergência de tiros.
- O protocolo 2 mantém os tamanhos. Somente na seleção, o byte 17 de entrada indica a equipe desejada (0 automático) e o byte 26 do snapshot informa a quantidade de equipes. Durante a partida retomam as funções de alvo e abates. A primeira conexão escolhe o modo. As vagas são atribuídas por ordem de entrada, com realocação se a equipe lotar. Bots completam os espaços. O cliente online envia u32::MAX no campo item enquanto busca. O servidor abre uma janela de 8 segundos (byte 27), aceita cancelamento com Esc e remove quem não confirmou no fechamento. O modo segue a primeira conexão restante. Local e clientes antigos mantêm confirmação imediata.
- Q agora permite golpe pesado do Selvagem, corte do Assassino e disparo rápido do Atirador, com custo de 25 de resistência. Cura e gelo continuam usando mana.
- Na raiz da revisão recebida, executar os comandos abaixo em sequência, interrompendo em caso de falha. Aguardar o fim da partida antes da troca. Confirmar ExecStart com systemctl cat bacia-match. O caminho abaixo segue infrastructure/bacia-match.service.

```sh
set -e
cargo test --locked --workspace
cargo build --locked --release -p game-server
sudo cp -p /opt/bacia/game-server /opt/bacia/game-server.previous
sudo install -m 755 target/release/game-server /opt/bacia/game-server.next
sudo mv /opt/bacia/game-server.next /opt/bacia/game-server
sudo systemctl restart bacia-match
sudo systemctl is-active bacia-match
sudo journalctl -u bacia-match -n 25 --no-pager
sudo ss -lunp | grep -E ':(7000|7001) '
```

- Gateway bacia-dtls inalterado. Conferir dois clientes no mesmo Duo, terceiro realocado, Solo separado, movimento e flechas nas árvores. Em falha restaurar game-server.previous em /opt/bacia/game-server, reiniciar bacia-match e reverter os clientes em conjunto.
- Windows usa tools/windows.ps1 e a publicação existente. O launcher WinForms verifica o ZIP e arquivos essenciais, evita duas atualizações simultâneas e oferece a versão instalada após erro. Distribuir o launcher novo separadamente. Assinatura Authenticode, diagnóstico do alerta e publicação permanecem pendentes.

### Mudanças de partida para validar na VPS

O raio da zona cai de 50 m a zero em cinco etapas, cada uma com metade do tempo livre e metade encolhendo. A cada 45 s o controle exclusivo dos 3 m centrais da ponte dá 15 de vida e 10 moedas aos sobreviventes da equipe. Para jogadores vivos, bytes 28 e 29 informam segundos até o sino e até fechar a zona. Capturados continuam usando o mesmo espaço para o tempo de captura. Validar com dois clientes, incluindo cancelamento e disputa do sino. Atualizar o binário da arena é obrigatório. Não houve deploy ou restart nesta sessão.

### Cliente

A tecla F6 alterna resolução 3D de 65%, 80% (inicial) e 100%. A pontuação local começa em 1000 e grava até 50 resultados no perfil da máquina. Não usar como ranking competitivo. Cenário com pagodes, guardiões, folhagem e altares. Modelos gerados no Tripo e adaptados para Godot.

Lobby clicável, visitante local sem autenticação, minimapa, barra de ações (Esc libera o ponteiro), espada e escudo do Selvagem, duas lâminas do Assassino, zoom do arco e interpolação visual de disparos por proximidade. Projéteis simultâneos do mesmo tipo podem trocar de rastro. Limite de 60 FPS, 15 sem foco, sombras dinâmicas e MSAA desligados, reutilização de atores, redução de animações distantes e corte de vegetação. Godot renderiza, C++ mantém transporte e previsão. Medir CPU, GPU e FPS em hardware real.

Pendências incluem identidade persistente no backend, Google, Facebook, amigos, convites, filas independentes, validação online e arte final. O visitante local salva somente o apelido. O servidor ainda hospeda uma partida por vez. Clientes que aguardam outra rodada recebem snapshots quando ela acaba.

## 19. Bacia Tática

FPS original em desenvolvimento no diretório tactical, com cliente WebGL sem Godot e servidor separado. Consulte tactical/README.md para teste local e implantação isolada.
