# Ultimate Lotus Trilogy — Manual de utilização e desenvolvimento
**Edição 0.1 · MG-02 · 14 de dezembro de 2026 · Português de Portugal**

Este manual evolui juntamente com o programa. Os capítulos abaixo distinguem funções implementadas, experimentais e planeadas. O objetivo é uma aplicação macOS Apple Silicon com os três Lotus da Amiga, utilizando a infraestrutura comum AmigaRecompKit. Este projeto independente não é uma edição oficial dos jogos.

## 1. Estado e requisitos

| Título | Estado nesta edição |
|---|---|
| Lotus Esprit Turbo Challenge (1990) | Planeado; adaptador e versão de referência por identificar |
| Lotus Turbo Challenge II (1991) | Adaptador de diagnóstico em processo isolado, backend de referência Musashi |
| Lotus III: The Ultimate Challenge (1992) | Planeado; adaptador e RECS por qualificar |

A Trilogy ainda não é uma aplicação jogável ou uma recompilação nativa completa. O Ultimate Lotus 2 existente permanece independente. O processo MG-02 permite exercitar a interface real do motor de referência e separar completamente o estado de cada arranque. O código ARM64 nativo do host não significa que todas as instruções 68000 do jogo sejam traduzidas.

Requisitos da experiência: Mac Apple Silicon, Xcode Command Line Tools, Python 3, Musashi na revisão `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` com os objetos compilados, e uma cópia legítima do ADF de referência Lotus II. O programa não inclui ADFs, ROMs, música, gráficos ou código original. O motor valida tamanho e SHA-256; outras versões não são aceites nesta fase.

## 2. Guia rápido — execução atual (MG-02)

A partir da raiz deste repositório, com Musashi já compilado:

```sh
M=/caminho/para/musashi
make build/lotus_preview.o MUSASHI="$M"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic \
  trilogy/lotus2_worker.c build/lotus_preview.o \
  "$M/m68kcpu.o" "$M/m68kops.o" "$M/m68kdasm.o" \
  "$M/softfloat/softfloat.o" -o build/lotus2-worker
python3 trilogy/worker_test.py build/lotus2-worker /caminho/para/lotus2.adf
```

O teste verifica rejeição de recursos inválidos e comandos incorretos, executa duas sessões independentes e compara os resultados. Não grava imagens ou som, nem altera o ADF. Não é um jogo controlável com teclado: a interface gráfica, o seletor de títulos e a integração física dos comandos serão introduzidos posteriormente.

## 3. Utilização prevista da aplicação final

O ecrã inicial permitirá selecionar Lotus I, II ou III, consultar o estado dos recursos, iniciar uma corrida, configurar opções e regressar à coleção. Ao mudar de jogo, o motor anterior será encerrado antes de iniciar a sessão seguinte. Os menus e nomes finais serão confirmados quando o interface estiver implementado.

- **Vídeo:** original PAL por defeito; opções Enhanced, filtros CRT, máscaras, HDR/EDR, 60/120 Hz e NTSC experimental só quando qualificadas. A velocidade da simulação é independente da frequência de apresentação.
- **Som:** reprodução original por defeito; Paula HD, equalização, melhorias e captura são objetivos de integração, não funções disponíveis no worker atual.
- **Comandos:** dois jogadores, teclado, comandos USB e mapeamento individual; Gamer-PRO Advanced e 4Play dependem de validação física. Sem atualizações de firmware automáticas.
- **Game Archive:** catálogo por título com documentação, informação de compatibilidade e recursos privados; a disponibilidade e os direitos de utilização serão verificados. O catálogo não distribui os jogos originais.
- **Gravações:** recordes, preferências e save states separados por título e revisão. O MG-02 não guarda nem restaura estados; esta função exige compatibilidade de CPU, RAM e chipset. Um estado incompatível deve ser rejeitado sem alterar a sessão.
- **Atualizações:** uma aplicação e uma linha de versões progressiva. Sparkle só será ligado depois de qualificação da identidade, assinatura, instalação e recuperação. Não alterar o canal atual do Lotus II nesta experiência.

## 4. Arquitetura técnica

AmigaRecompKit fornece o runtime e os motores NEO68K, chipset, Display Engine, Paula HD, Controller Engine e Interface Engine. O adaptador de cada jogo fornece inicialização, carregador, mapeamento de memória, dependências, temporização, comunicação CPU/MMIO/IRQ e testes específicos. Cada adaptação deve ser validada contra a sua versão original legítima.

A API Lotus II existente contém variáveis globais e não oferece uma operação de close/reopen. O MG-02 executa-a num processo autónomo, com um único guest e uma única linha de execução. O encerramento do processo elimina o estado global. Não é ainda uma sandbox de segurança para dados não confiáveis.

O worker usa stdin/stdout privados e mantém mensagens de diagnóstico em stderr. A resposta inicial é `READY 1 320 200 48000`. Enviar `STEP p1 p2 frames` (0..31, 0..31 e 1..8) e ler a resposta `FRAME rc frame steps cycles rgba_bytes pcm_frames`, seguida de RGBA8888 (0 ou 256000 bytes) e PCM estéreo signed 16-bit little-endian (4 bytes/frame, até 16384 frames). O código 0 indica limite de campo alcançado; 1 indica fatia de execução esgotada, não erro fatal. Um campo intermédio do lote pode não ser apresentado. `QUIT` termina com `BYE`. `ERR` indica rejeição e termina o processo. Não misturar mensagens binárias com logs ou interpretar bytes incompletos. O cliente diagnóstico impõe limites de comprimento, espera limitada e termina o processo em caso de falha de encerramento.

O host final terá de validar mensagens e recursos, drenar áudio/GPU, neutralizar input, impedir eventos de sessões antigas e preservar preferências. O cliente atual ainda não liga esses subsistemas e não executa jogos em paralelo.

## 5. Como integrar um novo jogo

1. Identificar a edição exata do original, confirmar autorização, inventariar recursos privados e dependências Amiga.
2. Capturar referências determinísticas de arranque, menus, jogo, dois jogadores, imagem e áudio num ambiente validado.
3. Construir adaptador independente, com código e recursos específicos fora do kit; nunca reutilizar endereços de memória de Lotus II sem confirmação.
4. Ligar hardware partilhado e garantir que instruções não traduzidas recorrem ao backend de referência de forma explícita.
5. Validar regressões CPU, RAM, IRQ/MMIO, raster, PCM e input antes de promover otimizações.
6. Registar o jogo no catálogo e testar o ciclo completo iniciar → jogar → sair → iniciar outro → regressar, incluindo erro de recursos e encerramento.
7. Atualizar este manual, as notas de versão e os resultados de testes no mesmo commit da alteração. Não declarar uma função concluída sem evidência.

## 6. Resolução de problemas

| Sintoma | Ação |
|---|---|
| ERR OPEN 1 | Confirmar acesso e tamanho do ADF, sem o modificar |
| ERR OPEN 2 | Confirmar a edição de referência; não contornar SHA-256 |
| ERR COMMAND | Enviar comando dentro dos limites definidos |
| ERR GUEST | Guardar apenas diagnóstico não proprietário, fechar sessão e investigar compatibilidade |
| Timeout ou EOF inesperado | Encerrar worker; nunca reutilizar fluxo desincronizado |
| Sem imagem inicial | Verificar progresso dos campos; a imagem válida pode demorar |
| Sem som na experiência | O worker devolve PCM, não reproduz áudio através dos altifalantes |

## 7. Histórico e qualificação

- MG-01 — modelo sintético de sessões multijogo, AmigaRecompKit.
- MG-02 — adaptador real de referência Lotus II por processo; protocolo 1, cliente de diagnóstico e manual 0.1.
- MG-03 — segundo adaptador Lotus I, teste de troca real entre títulos.
- MG-04 — Lotus III, incluindo RECS.
- MG-05 — interface gráfica, integração dos motores, validação em hardware e updater.
- MG-06 — template de integração e manual SDK para outras coleções.

Os resultados desta edição estão no [registo de validação MG-02](VALIDATION.md). O manual será versionado com o código. A versão 1.0 exige corridas completas nos três jogos, 1P/2P, comparação de comportamento original, testes físicos de áudio, vídeo e controladores, gravações compatíveis e atualizações recuperáveis. O conteúdo planeado não constitui uma garantia de compatibilidade.

## 8. Créditos e direitos

Jogos originais de Magnetic Fields / Gremlin; referências e marcas pertencem aos respetivos titulares. Projeto independente. O código original desta infraestrutura segue as licenças dos repositórios; Musashi conserva a sua licença. Não distribuir ADFs, ROMs, recursos ou binários derivados sem direitos suficientes. As notas de investigação e resultados agregados podem acompanhar o código, sem incluir material proprietário.
