# Ultimate Lotus 2

Manual do utilizador — Português de Portugal | 0.27, edição de qualificação | Revisão 2026-12-14

Este manual acompanha a evolução de uma única aplicação até à versão 1.0. As funcionalidades em investigação não devem ser confundidas com funcionalidades disponíveis. Ultimate Lotus 2 é um projeto independente baseado no AmigaRecompKit; o jogo original e os seus recursos não são distribuídos no repositório.

## 1. Primeiros passos

Consulta este manual através de Help > User Manual (Português)… na aplicação. O manual abre no navegador predefinido, a partir de um ficheiro HTML local; não precisa de ligação à Internet. No GitHub, a fonte do manual acompanha a mesma revisão de código.

- Utiliza um Mac Apple Silicon compatível com a versão de macOS indicada na aplicação. A edição atual foi compilada e testada num Apple M1 Pro.
- Abre a aplicação Ultimate Lotus 2. Quando solicitado, seleciona a tua própria imagem ADF Amiga de referência compatível. Não é fornecida com a aplicação; imagens diferentes da referência validada são rejeitadas.
- Mantém o ADF na tua pasta privada. O motor lê os dados do jogo sem escrever no ADF original.
- A edição de qualificação ainda usa o motor Hybrid com tradução ARM64 e fallback Musashi. O modo nativo integral não está concluído.

## 2. Jogar e navegar

- Setas ou WASD: direções do joystick; Espaço ou Enter: Fire. Os efeitos concretos no automóvel dependem do jogo original.
- Esc: pausa ou retoma. F1: Quick Settings.
- Command + vírgula: Interface Studio, quando a janela de jogo está disponível.
- Control + Command + F: alternar ecrã completo. Control + Command + O: Quick Settings.
- Para configurar um comando, abre Controllers no Interface Studio e utiliza o editor de atribuições.

## 3. Ultimate Studio e Quick Settings

O Interface Studio reúne as páginas Play, Display, CRT Studio, Audio, Controllers, NEO68K, Enhancements, Updates, Game Archive e Engine Dashboard. Permite consultar as tecnologias e configurar a apresentação. As opções imediatas são aplicadas ao jogo; uma mudança de motor CPU ou timing de vídeo pode exigir reiniciar.

O painel Quick Settings permite ajustar opções sem navegar por todas as páginas. Apply confirma o rascunho e Cancel abandona as alterações. A navegação por comando no Studio é opcional. Para evitar comandos involuntários ao regressar ao jogo, liberta os botões e direções primeiro.

## 4. Imagem e Display Engine

- Pixel Perfect, scanlines e os modos CRT reproduzem diferentes apresentações do Amiga. Ajusta a intensidade, proporção e escala inteira consoante o monitor.
- A coleção de shadow masks permite escolher uma máscara e intensidade. O D8 acrescenta processamento bloom, opções EDR e leitura de máscaras compatíveis. Nesta edição a máscara externa é indicada através da variável de ambiente LOTUS_D8_MASK no arranque; ainda não existe um seletor de ficheiro para esta função. A apresentação SDR permanece disponível.
- Soft Picture e Smooth Motion são opcionais. A interpolação não aumenta a frequência da lógica original do jogo.
- PAL é a referência de compatibilidade. NTSC Force é experimental e altera o timing. NTSC Enhanced conserva o timing PAL e altera a apresentação. Os modos de elevada frequência dependem do monitor.
- O contador distingue os frames apresentados dos campos produzidos pelo motor. A telemetria não representa necessariamente a taxa de animação original, a latência do monitor ou uma medição de desempenho comparável entre máquinas.

## 5. Controladores e áudio

O modo GameController suporta comandos reconhecidos pelo macOS. O modo Classic HID permite utilizar adaptadores USB compatíveis com joysticks clássicos, incluindo a via experimental Gamer-PRO Advanced. No editor podes configurar atribuições, Fire, portas e autofire. As opções de diagnóstico, pressão e rumble dependem da capacidade do dispositivo; não está garantido suporte físico universal.

A saída de áudio utiliza o modelo PCM Paula clássico com volume e silêncio configuráveis. A qualidade sonora e o comportamento físico devem ser validados em cada sistema. Paula HD, áudio espacial e restantes desenvolvimentos do kit não devem ser considerados ativos apenas por aparecerem no roadmap.

## 6. Save & Backup — disponível nesta edição

O menu Save & Backup protege as configurações pessoais. O Backup Engine é desenvolvido no AmigaRecompKit; o Lotus 2 fornece o adaptador das suas preferências.

### Criar uma cópia

- Abre Save & Backup > Create Settings Backup. O jogo fica em pausa enquanto a operação é efetuada.
- Cada cópia tem um nome único, data, versão do produtor e checksum SHA-256. Não substitui cópias anteriores.
- São guardados configuração do jogo (incluindo opções de vídeo, áudio e perfis CRT), perfis de comandos, tema, preferências SAGA e navegação por comando.
- Não são guardados o ADF, ROMs, estado de uma corrida, recordes, scans, ficheiros de máscaras externos ou credenciais. O arquivo não é cifrado: conserva-o numa localização privada.

### Restaurar uma cópia

- Seleciona Save & Backup > Restore Settings Backup… e escolhe um ficheiro .lotusbackup.
- A aplicação verifica o formato, a identidade do jogo, a dimensão e a integridade antes de pedir confirmação.
- Ao confirmar, é criada primeiro uma cópia verificada das configurações atuais. Se essa cópia falhar, não se inicia o restauro.
- As configurações disponíveis são repostas e o jogo permanece em pausa. Pressiona Esc para retomar ou reinicia para aplicar mudanças de CPU/timing.
- O SHA-256 deteta corrupção acidental, mas não autentica a origem de um ficheiro. Importa apenas cópias que conheces.

### Histórico e recuperação

Save & Backup > Show Backup Folder… abre a pasta local Library/Application Support/Ultimate Lotus 2 Recomp/Backups. No encerramento normal, quando houve alterações, é tentada uma nova cópia das configurações. A deduplicação verifica cópias recentes válidas; não elimina automaticamente ficheiros. Uma falha do sistema pode impedir a cópia de encerramento.

Para manter uma segunda cópia, copia os ficheiros .lotusbackup para uma pasta privada do teu Google Drive. Confirma que o ficheiro está sincronizado antes de apagar uma cópia local. A sincronização automática, gestão de conflitos, retenção e exportação integral de dados pessoais estão ainda previstas, não implementadas.

## 7. Save States — em desenvolvimento

Não existe ainda um save state completo da corrida nesta edição. A opção aparece indisponível no menu. O Showcase pode captar imagens reais do jogo, mas uma captura visual não permite retomar a corrida.

O plano inclui Quick Save/Quick Load, slots com miniaturas, autosave, retoma da última sessão e proteção contra corrupção. Um estado deve guardar CPU, RAM, chipset, timing, áudio e entrada de forma consistente. A compatibilidade será verificada por jogo, imagem original e versão do motor. Os estados de corrida não devem ser confundidos com ficheiros de backup de configurações.

## 8. Trainers — em desenvolvimento

O Trainer Engine pertence ao AmigaRecompKit. Cada jogo terá perfis próprios, validados para a imagem e versão correspondentes. A base genérica consegue validar e aplicar alterações reversíveis em RAM sintética; não existe ainda ligação ao jogo real.

Para Lotus 2, as opções a investigar são tempo ilimitado, ausência de penalização em colisões, acesso a pistas e outras ajudas de treino compatíveis com a lógica original. Vidas infinitas serão relevantes noutros jogos. Nenhuma destas opções está ativada nesta edição. As futuras sessões assistidas deverão ficar identificadas e os recordes separados dos resultados originais.

## 9. Arquivo e Showcase

Game Archive permite consultar o Showcase, as referências de imprensa de 1991 e os scans privados que importares. O leitor local suporta manuais PDF e capas compatíveis. O Showcase pode apresentar uma sequência original e amostras de gameplay capturadas em memória. Os recursos originais protegidos não são fornecidos.

## 10. Atualizações e versões

Uma única aplicação evoluirá progressivamente até à 1.0. O Sparkle será o mecanismo de atualização dessa linha, com verificação de assinaturas e instalação sem interromper uma corrida. As atualizações estão desativadas nesta edição de qualificação. A presença do Sparkle não significa que o download e a instalação de uma nova versão tenham sido validados.

As designações de integração são internas. Mantém a versão anterior para recuperação; não instales um ficheiro de origem desconhecida ou incompatível.

## 11. Resolução de problemas

- ADF rejeitado: confirma que selecionaste a referência compatível, sem alterações nem compressão externa.
- Imagem demasiado escura: reduz a intensidade CRT/bloom, testa Pixel Perfect ou SDR.
- Comando sem resposta: verifica o reconhecimento no macOS, o modo de entrada, a atribuição de Fire e a porta. Liberta os botões após sair do Studio.
- Áudio sem saída: verifica o volume do jogo, a opção mute e o dispositivo de saída macOS.
- Backup rejeitado: utiliza uma cópia válida deste jogo, sem editar o ficheiro à mão. As configurações anteriores são preservadas antes de iniciar um restauro válido.
- Se uma opção ainda não estiver disponível, consulta o estado no Engine Dashboard e as notas de versão. Não substituas um save ou backup por uma captura do Showcase.

## 12. Estado desta revisão

Compilação nativa Apple Silicon, testes sintéticos da interface, Metal D8, entrada, áudio, formato de backup e restauro de preferências aprovados. Os testes manuais de utilização, hardware, corrida completa e qualidade de áudio ainda são necessários. Save States e trainers do Lotus 2 permanecem por implementar. A documentação é mantida juntamente com o código-fonte e deve ser atualizada em cada versão que introduza ou altere funcionalidades.
