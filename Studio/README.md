# Ultimate Collection · Studio 0.1

Quatro launchers para Apple Silicon com arte original desenhada em Swift e AppKit. Abre o ícone do jogo que queres jogar. Podes mudar para qualquer um dos outros três na barra superior. A linha por baixo do título mostra a versão e a build do jogo encontrado no Mac.

| Jogo | Perfil 1 | Perfil 2 | Perfil 3 |
| --- | --- | --- | --- |
| Ultimate SWS | Metal com sincronização vertical | Pixel sem suavização | Atual |
| Lotus 2 | ProMotion adaptativo | Pixel à escala inteira | Máscara CRT |
| DonPachi | Ritmo arcade | Escala 2× em janela | Atual |
| Super Off Road | Arcade HD | CRT via Metal | Original |

## Jogar

1. Escolhe o jogo e o perfil. No Off Road, clica em **Arcade** no rodapé para escolher entre sete edições. A escolha fica guardada entre sessões.
2. Carrega em **Jogar**. Se o jogo estiver aberto, **Retomar** traz a janela para a frente. Para aplicar outro perfil, fecha o jogo e volta a abri-lo pelo Studio.
3. Se vires **Localizar**, escolhe a aplicação original instalada no Mac. Podes mudar a localização no menu **…**. O Studio confirma o identificador do jogo e a presença do executável.

**Menu original** abre o jogo sem parâmetros. Usa as opções do próprio jogo para procurar atualizações quando disponíveis. O Studio não instala atualizações nem muda o canal Sparkle. **Gravações** abre a pasta existente no Finder. Os jogos continuam a gerir as suas próprias preferências e cópias de segurança.

| Ação | Teclado | Comando Apple Game Controller compatível |
| --- | --- | --- |
| Mudar de jogo | ⌘1 a ⌘4 ou ← → | ← → |
| Escolher perfil | 1 a 3 ou ↑ ↓ | ↑ ↓ |
| Jogar ou retomar | Return | A |
| Próxima edição do Off Road | Menu no rodapé | X |
| Pausar animação | Espaço | Botão de pausa no ecrã |

Os desenhos usam uma camada estática e animação a 24 imagens por segundo. O Studio respeita **Reduzir movimento**, pausa ao perder o foco ou ficar oculto e encerra depois de entregar o arranque ao jogo. O ritmo das animações é independente do ritmo dos jogos.

## Dados e requisitos

Usa macOS 13 ou posterior em Apple Silicon e instalações compatíveis dos jogos. Cada motor aplica as opções que suporta. ProMotion depende do ecrã, o modo HD precisa dos recursos locais e a escala de janela do DonPachi respeita a opção de ecrã inteiro. A deteção de comandos usa GameController do macOS e pode diferir do suporte SDL de cada jogo.

Não estão incluídos jogos, ROMs, packs, chaves nem gravações. Para o DonPachi de desenvolvimento, o primeiro arranque pode passar ao importador do próprio jogo um arquivo local já existente no mesmo projeto, se ainda não existir uma base de dados americana ou japonesa. Noutros casos segue as instruções de importação do jogo. **Menu original** ignora sempre essa deteção.

## Build and verification

From the repository root in a logged-in macOS desktop session with Xcode and Python 3, choose a fresh destination.

```sh
bash Studio/build.sh "$PWD/build/Ultimate Collection"
bash Studio/tests/handoff.sh
python3 -B Studio/bundle.py --check
node Studio/check.js
```

The build produces four ad hoc signed local apps and runs their self-tests. Node.js is only needed for the portable argument test. The handoff test runs a temporary background receiver through LaunchServices. It uses no real games. The launcher accepts `--check` for offline checks and `--render <directory>` for generic PNG previews with no personal version or controller details.

All four experimental branches share the same Studio source tree. Make changes together, review the tests, then update the tree ID in the Ultimate SWS monitor. Distribution signing, notarization, a physical controller trial and in-game validation are separate steps.
