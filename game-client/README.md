# Cliente Godot 4.4.1

## Controles

| Tecla | Ação |
|---|---|
| L | Alternar entre VPS e servidor local |
| 1 a 5, Enter | Escolher Selvagem, Curandeira, Atirador, Assassino ou Mago e confirmar |
| WASD, Shift, Espaço | Mover, correr e pular |
| Mouse, botão esquerdo | Mirar e atacar. Segure e solte para disparar o arco |
| Botão direito | Erguer escudo |
| Tab | Alternar arma de Atirador ou Assassino |
| Q | Cura da Curandeira ou gelo do Mago |
| E, F, G | Coletar, equipar ou descartar o item da bolsa |
| C, B | Selecionar e comprar na loja dourada |
| R | Ficar parado e segurar por três segundos no altar turquesa para reviver um aliado elegível |
| V | Trocar de aliado observado |
| Esc | Liberar mouse e pressionar de novo para sair |

Uma captura impede o ritual por 60 segundos. O ritual exige 10 moedas, ausência de inimigos próximos e zona segura suficiente. O parceiro volta com equipamento básico.

## Compilar no Windows

Instale Rust estável para MSVC, Visual Studio Build Tools com C++ e Windows SDK, Git, Python e SCons. Em PowerShell na raiz do repositório, execute

```powershell
python -m pip install scons==4.8.1
./tools/windows.ps1
```

O script prepara o editor e o template Godot, compila a extensão e o servidor, exporta em dist e executa um teste automatizado. Mantenha o executável, a DLL, o PCK e o servidor juntos. Para editar, importe game-client/project.godot após compilar a extensão.

Para testar duas instâncias sem a VPS, inicie o servidor em um terminal e abra os dois clientes antes de pressionar Enter.

```powershell
Start-Process ./dist/game-server.exe
Start-Process ./dist/BaciaDosSinos.exe -ArgumentList '-- --port=7000'
Start-Process ./dist/BaciaDosSinos.exe -ArgumentList '-- --port=7000'
```

O servidor iniciado manualmente permanece aberto após encerrar os clientes. A opção `--port` seleciona o servidor local existente. A tecla L usa o servidor empacotado ao alternar para o modo local.
