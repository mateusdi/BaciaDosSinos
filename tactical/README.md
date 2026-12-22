# Bacia Tática

FPS original para navegador com renderização WebGL, servidor Node.js e partidas privadas por código.

## Executar

Na pasta tactical, execute npm ci e npm start. Abra http://127.0.0.1:8080 no navegador. Para testar numa segunda aba, copie o código da sala, entre com outro apelido e inicie a rodada pela primeira aba. Solo, Duo e Squad agrupam até um, dois e cinco jogadores por equipe. A partida exige pelo menos dois jogadores.

WASD move, Shift anda devagar, R recarrega e 1, 2 e 3 selecionam as armas. Clique na cena para capturar o cursor. Esc libera o mouse e abre as configurações. O ícone de microfone ativa voz entre aliados quando o navegador dá acesso ao dispositivo. O áudio usa WebRTC. Algumas redes exigem um relay TURN, que ainda não está configurado.

## VPS

Este servidor é um serviço separado. Mantenha o processo antigo e o launcher atual enquanto o FPS estiver em validação. Instale Node.js 20 ou mais recente e rode npm ci --omit=dev na pasta tactical da revisão. Inicie node server.mjs com HOST=127.0.0.1 e PORT=8080 em um serviço dedicado. Exponha por HTTPS em um host de teste dedicado, com proxy HTTP e suporte ao upgrade WebSocket. Confirme entrada de dois clientes em redes distintas, encerramento de rodada e microfone. Não aponte o launcher atual para o FPS.

As salas são efêmeras e os convites são por código ou link. Login Google, amigos persistentes, convites por conta e matchmaking público ainda precisam de backend e configuração.
