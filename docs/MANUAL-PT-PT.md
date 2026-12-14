# Ultimate Lotus 2 — Manual de utilização

**Edição do manual:** 0.27 | 14 de dezembro de 2026  
**Plataforma:** macOS, Apple Silicon  
**Estado:** compilação interna de qualificação, código validado em `f62e79ff9c4a615b5fad5286d5cd31f9f29300f1`.

O Ultimate Lotus 2 é uma adaptação experimental do Lotus Turbo Challenge II do Commodore Amiga para macOS. É também o primeiro jogo de referência para a integração de todos os motores do AmigaRecompKit. Este manual acompanha a aplicação: os nomes dos controlos em inglês correspondem ao interface atual, enquanto as instruções são em português de Portugal.

> **Importante:** a 0.27 está compilada e foi testada no Apple M1 Pro. Não é ainda uma distribuição através do Sparkle. As funcionalidades em preparação estão claramente identificadas e não devem ser procuradas no interface desta versão.

## 1. Primeira utilização

### Requisitos
- Mac com Apple Silicon; a qualificação atual foi realizada num MacBook Pro M1 Pro.
- Versão de macOS compatível com a compilação, indicada no Info.plist da aplicação. Não se garante suporte a todos os modelos ou versões anteriores.
- Uma cópia própria e legítima do ADF de referência do jogo (901 120 bytes, revisão CPY suportada). A aplicação verifica o SHA-256 e não inclui o jogo original.
- Teclado ou comando compatível com GameController ou USB HID. Para comandos Amiga clássicos, utiliza um adaptador USB adequado.

### Abrir o jogo
1. Descomprime o pacote privado de recuperação, se necessário, e abre a aplicação Ultimate Lotus 2 no Mac. A compilação local de qualificação tem o nome «Ultimate Lotus 2 — 0.27 Qualification.app».
2. Se for apresentado o seletor de ficheiros, escolhe o ADF suportado.
3. Aguarda pelo menu original. Usa Fire (Espaço ou Enter) para avançar.
4. Abre o Ultimate Studio através de Command–vírgula (⌘,) para personalizar o jogo.

A aplicação também procura uma cópia validada de `reference.adf` na pasta `~/Library/Application Support/Ultimate Lotus 2 Recomp/`. Não é necessário alterar a extensão nem modificar o ADF. Se o ficheiro não for reconhecido, utiliza a revisão correta; não desatives a verificação de integridade.

A cópia de qualificação tem assinatura ad hoc e não é uma distribuição notarizada. Utiliza apenas os pacotes privados de origem conhecida.

## 2. Comandos e atalhos

| Tecla / ação | Função na 0.27 |
|---|---|
| Setas ou WASD | Direções do joystick |
| Espaço ou Enter | Fire |
| Esc | Pausar / retomar, fora dos painéis |
| F1 ou Control–Command–O | Abrir Quick Settings OSD |
| Command–vírgula | Interface Studio |
| Control–Command–F | Alternar ecrã completo |
| Control–1 a Control–9 e Control–0 | Acesso direto às dez páginas no Studio |
| Command–Q | Sair do jogo |

Os atalhos F5/F9 para gravação e recuperação estão planeados; não estão disponíveis na compilação 0.27. O jogo continua a usar os seus menus e regras originais. A atribuição de Fire pode ser personalizada no editor de comandos.

## 3. Ultimate Studio e Quick Settings

O Studio reúne as opções do jogo em dez páginas. Abrir o Studio pausa a sessão quando necessário; fechar o painel retoma-a se este tiver sido responsável pela pausa. A aparência pode ser alterada entre Lotus Motorsport, Amiga Demoscene e Classic 1991.

| Página | Finalidade |
|---|---|
| Play | Acesso rápido à sessão e ao Showcase |
| Display | Norma de vídeo, FPS, imagem, qualidade e efeitos |
| CRT Studio | Máscaras de fósforo, intensidade e perfis |
| Audio | Volume e silêncio |
| Controllers | Backend, portas e atribuição de botões |
| NEO68K | Motor CPU e diagnóstico |
| Enhancements | Soft Picture, Smooth Motion e opções experimentais |
| Updates | Informação sobre atualizações |
| Game Archive | Showcase, imprensa de 1991, manual e capas |
| Engine Dashboard | Capacidades dos motores e leituras observadas |

### Menu rápido durante o jogo
Carrega em F1. Ajusta Picture preset, CRT intensity, Shadow mask, 4:3 aspect ratio, Soft Picture, Smooth Motion, Presentation target, FPS counter, Master volume ou Mute. Escolhe Apply para aplicar as alterações ou Cancel para as abandonar. O OSD não altera o motor CPU, a norma de vídeo da máquina nem os perfis dos comandos.

A navegação por comando no Studio é opcional. Ativa Controller navigation (opt-in) em Play; usa direções para navegar, o botão de confirmação para entrar e o botão de recuo para voltar. A aplicação aguarda que os comandos sejam libertados antes de retomar o controlo do jogo. A compatibilidade física deve ser confirmada para cada dispositivo.

## 4. Imagem e Display Engine D7

### Escolher o modo de vídeo
- **PAL:** referência original a 50 Hz nominais; ponto de partida recomendado.
- **NTSC Force:** altera o modelo temporal da máquina para NTSC não entrelaçado, experimental. Pode alterar o comportamento do jogo.
- **NTSC Enhanced:** preserva o relógio PAL do Amiga e procura uma apresentação mais fluida no ecrã, sem acelerar a lógica original.

A mudança da norma da máquina requer reiniciar. Presentation target pode ser Auto ou uma das taxas disponibilizadas, de 50 a 240 FPS, limitada pelo ecrã. Não confundir a taxa de apresentação com a taxa de atualização da lógica ou dos fotogramas originais do jogo.

### Escolher a imagem
Pixel Perfect privilegia a imagem nítida. NeoGeo Scanlines, CRT Monitor (Classic) e NeoGeo CRT simulam características de monitores clássicos. Usa CRT intensity, 4:3 aspect ratio, Integer scaling e Spatial filter para ajustar a apresentação. Os nomes podem variar ligeiramente consoante o modo do interface.

O CRT Studio oferece 14 modos de shadow mask. Ajusta Mask intensity, Phosphor pitch e Brightness compensation. Guarda, carrega ou elimina perfis através de Save Current Profile, Load Profile e Delete Profile. Os perfis de aparência não devem alterar as regras do jogo.

### Efeitos D6 e D7
Adaptive spatial quality, Separable spatial shader, Metal texture pool e NEON exact compare são opções experimentais. Começa pelos valores predefinidos; ativa uma opção de cada vez para avaliar o resultado. NEON exact compare requer Exact texture reuse. Phosphor glow (SDR) simula um brilho de fósforo.

Na secção D7 OUTPUT, os cinco controlos seguintes são guardados e aplicados no próximo arranque:

- HDR / EDR (experimental): pede um intervalo dinâmico alargado; a apresentação pode voltar a SDR conforme o ecrã.
- CRT Bloom (experimental): controla a intensidade do brilho.
- Bloom radius: ajusta o raio entre 1 e 4 pixels.
- D7 motion shader (experimental): utiliza o novo shader com as opções de movimento existentes.
- Drawable pacing telemetry: mede intervalos de apresentação; não mede a latência do comando.

Reset Display Enhancements repõe as opções gráficas avançadas; os ajustes D7 só se refletem após reiniciar. Mantém Smooth Motion desativado se preferires o movimento original. Não se garante HDR físico nem uma cadência estável de 120 Hz nesta versão.

## 5. NEO68K e chipset

O modo Hybrid utiliza despacho ARM64 para instruções qualificadas e Musashi para compatibilidade. O modo Musashi é a alternativa de investigação. A seleção do motor aplica-se no arranque; não representa uma mudança de CPU a meio de uma corrida.

O Engine Dashboard distingue a configuração escolhida, as capacidades da compilação e as medições recolhidas ao entrar no Studio. Uma percentagem de despacho nativo não é uma percentagem de aceleração nem prova de recompilação integral.

O chipset efetivo continua a ser o modelo OCS de investigação, com Copper, Blitter, CIA e Paula. As opções SAGA R4 são experimentais: não existe ainda um controlador RTG SAGA integrado no jogo original. NEO68K R9, Turbo e suporte 68010 completo permanecem em integração ou investigação.

## 6. Áudio

Abre Audio ou Quick Settings para ajustar Master volume e Mute. A 0.27 utiliza a mistura PCM estéreo original do modelo Paula, a 48 kHz, através do AVAudioEngine. O controlo de volume atua no lado do Mac.

O Paula HD 0.8 completo, processamento avançado, modos espaciais, captura de canais e negociação de formatos permanecem em preparação. Não são opções disponíveis na compilação atual. Os testes de áudio sintético não substituem a audição em colunas ou auscultadores reais.

## 7. Controladores

1. Liga o comando ou adaptador compatível.
2. Em Controllers, escolhe GameController para comandos modernos reconhecidos pelo macOS ou Classic USB HID para adaptadores HID.
3. Abre Define Joystick Buttons.
4. Seleciona o dispositivo, atribui as direções e Fire e guarda o perfil. Confirma os controlos em jogo.
5. Se o comando atuar na porta errada, usa Swap controller ports.

O editor suporta atribuições principal/alternativa, modos de pressão, Hold, Toggle e Classic AutoFire, consoante o perfil. Os comandos com a mesma identidade de modelo podem partilhar a configuração. A identificação individual e o encaminhamento avançado de jogadores do Controller Engine Dev 5 ainda não fazem parte da 0.27.

Para Gamer-PRO Advanced e Bliss-Box, utiliza Classic USB HID. As operações de status, pressão e teste de rumble são explícitas e efetuadas com o jogo pausado; dependem do firmware e do comando. Uma resposta USB positiva não garante que o motor de vibração tenha funcionado. A aplicação não necessita de atualizar o firmware para correr o jogo.

## 8. Game Archive e Showcase

O Game Archive organiza três áreas: Showcase, Press 1991 e Manual & Covers. Podes abrir fontes externas ou importar os teus próprios PDFs e imagens, que ficam em armazenamento privado. O leitor permite navegar pelas páginas e ajustar o zoom; as publicações e capas originais não são fornecidas com o código.

O Showcase inclui uma apresentação demoscene e um ciclo de imprensa histórica. Capture gameplay regista até 12 segundos de imagens reais, a um máximo de oito amostras por segundo, para visualizar localmente sem som. A captura não é um vídeo integral, não é um save state e não permite retomar uma corrida.

## 9. Backup Engine e Save States — em desenvolvimento

As cópias de desenvolvimento já incluem código, aplicação, histórico Git, documentação e resultados de testes. Estas cópias não guardam o estado de uma corrida.

O novo Backup Engine pertencerá ao AmigaRecompKit, com um adaptador específico de cada jogo. O objetivo é oferecer Quick Save/Quick Load (F5/F9), slots manuais, autosave, histórico de recuperação e, posteriormente, rewind e sincronização privada com o Google Drive. Uma primeira implementação de checkpoints por replay está em preparação; reconstituirá a máquina a partir do arranque e dos inputs, validando uma impressão digital do estado. Não será um snapshot instantâneo.

A recuperação deve validar a revisão do jogo, a compatibilidade do motor e a integridade do ficheiro, preservar a gravação anterior e impedir um carregamento incompatível. Um save state instantâneo terá de incluir CPU, RAM, chipset, áudio, temporização e alterações de trainers de forma verificável. Não inclui ROMs ou ADFs para distribuição.

**Não uses F5/F9 como forma de guardar progresso na 0.27.** A funcionalidade só passará a constar das instruções operacionais após testes de gravação e recuperação reais.

## 10. Trainer Engine — em desenvolvimento

O Trainer Engine será geral no AmigaRecompKit, mas cada jogo terá um perfil compatível com a sua revisão. Vidas infinitas, tempo infinito, desbloqueio de níveis e modos de prática são exemplos de funções possíveis, não uma lista de trainers já disponíveis no Lotus 2.

Para Lotus 2 serão investigados tempo infinito, seleção de pistas e modo de prática. Os trainers só poderão ser apresentados após validação dos efeitos no jogo. O modo original deve permanecer intacto por predefinição. As alterações deverão ficar registadas nos save states, quando suportadas. Não existem cheats ativos na 0.27.

## 11. Atualizações

A política do projeto é manter uma única versão progressiva, 0.27, 0.28 e seguintes, até à 1.0. As designações INT são checkpoints internos, não edições concorrentes.

Sparkle 2.10.1 está integrado, mas desativado na compilação 0.27 de qualificação. Quando a distribuição única estiver validada, as atualizações utilizarão a pasta privada Updates, um appcast e arquivos assinados. A instalação poderá ocorrer ao sair, sem interromper a corrida. A política de download, assinatura, migração de preferências e instalação ainda necessita de qualificação nesta linha.

## 12. Resolução de problemas

| Situação | Ação |
|---|---|
| O ADF é rejeitado | Confirma a revisão CPY suportada e a integridade. Não modifiques o ADF. |
| Imagem incorreta após um efeito | Desativa as opções experimentais, repõe Display Enhancements e reinicia se necessário. |
| Movimento pouco fluido | Começa em PAL com Auto, sem interpolação, e testa filtros mais leves. Verifica as leituras, não apenas o alvo de FPS. |
| Não há áudio | Confirma a saída macOS, Master volume e Mute; reinicia se a ligação ao dispositivo falhar. |
| O comando não responde | Verifica o backend, a ligação, a atribuição de Fire e a troca de portas. |
| Não surge uma atualização | A compilação de qualificação tem o Sparkle desativado. |
| O jogo interrompe por erro | Não forces a continuação. Regista a versão, o motor, as opções e a mensagem; preserva a compilação anterior. |

## 13. Estado da versão e manutenção do manual

Na qualificação 0.27 foram aprovadas as suites nativas de interface, Metal, NEON, RTG, áudio e HID sintéticos, bem como três corridas automatizadas com a cópia privada. Foram observados 3 128 frames de emulação, zero erros de renderização e zero perdas PCM, com 99,9984% de despacho nativo na sequência testada. Estes números não constituem validação de uma corrida manual completa, 2P, dispositivos físicos ou aceleração equivalente.

O manual será versionado com o código. Cada alteração funcional deve atualizar este documento na mesma integração: nomes dos menus, atalhos, opções, requisitos, passos de utilização, compatibilidade e limitações. Uma funcionalidade em investigação só muda para disponível depois de qualificada. O manual técnico de cada motor é mantido no AmigaRecompKit; o presente manual descreve a experiência específica do Lotus.

Referências:
- Código da compilação 0.27: https://github.com/RetroShopPT/Lotus2Recomp/tree/f62e79ff9c4a615b5fad5286d5cd31f9f29300f1
- Registo de integração: https://github.com/RetroShopPT/Lotus2Recomp/blob/f62e79ff9c4a615b5fad5286d5cd31f9f29300f1/docs/FUSION-INTEGRATION.md
- AmigaRecompKit: https://github.com/RetroShopPT/AmigaRecompKit
