# Bacia Tática — implantação da branch fps-tatico

Servidor Node.js 22, PostgreSQL e cliente Three.js na pasta tactical. Cada processo mantém salas em memória. Drene partidas antes de reiniciar. Use uma única instância enquanto as salas forem locais.

1. Registre revisão ativa e faça backup do banco. Confira a branch fps-tatico e a revisão publicada na issue 1. Preserve as variáveis locais fora do Git.
2. Aplique em ordem database/migrations/0002_tactical.sql e database/migrations/0003_tactical_email.sql com psql -v ON_ERROR_STOP=1 na base do jogo. A migração é aditiva e idempotente. Conceda ao usuário de execução SELECT, INSERT e UPDATE em tactical_account.
3. Configure no arquivo de ambiente protegido do serviço DATABASE_URL, HOST=127.0.0.1, PORT livre e ADMIN_IDS com UUIDs autorizados separados por vírgulas. Cadastre a conta do dono, confira a identidade pessoalmente e obtenha id e nickname da tabela. Deixe ADMIN_IDS vazio até confirmar o titular. Use cadastro local com login, e-mail, senha e nickname público opcional. Aceite login ou e-mail na autenticação. Sem DATABASE_URL o jogo opera como visitante. O ranking é persistente para contas autenticadas. A autenticação vale na conexão atual.
4. Em tactical execute npm ci --omit=dev e npm test. Inicie node server.mjs no serviço dedicado ao FPS. Use HTTPS e proxy de mesma origem com Host, Upgrade e Connection corretos e encaminhe /s/, /addons/ e WebSocket. Para TRUST_PROXY=1 o proxy local deve sobrescrever X-Real-IP. Autorize microfone na origem do jogo. Voz entre pares usa STUN e pode exigir TURN em redes restritivas.
5. Reinicie o serviço do FPS. Confira status, logs, página inicial, convite /s/código, cadastro e login, ranking e dois clientes conectados. Verifique bomba e desarme, voz, toque e rotação. Responda na issue 1 com URL, hash e resultados. Para rollback restaure a revisão e ambiente anteriores e reinicie o FPS. Preserve a tabela de contas.

A remoção do cliente RPG do repositório não exige apagar serviços, bancos ou certificados de produção.
