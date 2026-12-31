# Atualizações do menu Studio

Cada menu Studio 0.4 abre o seu jogo e tem uma identidade própria no macOS. O Sparkle desta pasta atualiza apenas o menu. Os controlos de atualização do jogo continuam independentes.

## Como atualizar

1. Abre o Studio. No menu da aplicação, escolhe **Procurar atualizações do Studio…** ou prime **⌘U**.
2. Para experimentar uma beta, ativa **Incluir versões beta** antes de procurar. Vê a versão e a build propostas antes de instalar.
3. Ativa **Procurar automaticamente** se quiseres receber avisos. As pesquisas automáticas e o canal beta começam desligados. Desativar a beta mantém a versão instalada.

**Se a opção não aparecer**, tens uma build sem Sparkle. A primeira instalação de uma build com Sparkle é manual. Conserva uma cópia da aplicação anterior. Se a assinatura falhar, cancela a atualização.

## Estado experimental

Esta pasta contém o código de preparação. A disponibilidade de atualizações depende de um catálogo assinado e de testes de instalação no Mac. O comando habitual em [Studio](../Studio/README.md) continua a gerar o menu local sem Sparkle.

## Compilação de teste

Usa um Mac Apple Silicon, macOS 13 ou posterior, as ferramentas do Xcode, Python 3.9 ou posterior, Node.js 18 ou posterior e a distribuição oficial do [Sparkle](https://github.com/sparkle-project/Sparkle/releases) 2.10.1 ou posterior da série 2. Define `SPARKLE_SDK` como a pasta que contém `bin`, `LICENSE` e `Sparkle.xcframework`. Define `STUDIO_BASE_URL` como a raiz HTTPS de testes autorizada, sem parâmetros nem barra final. Escolhe uma pasta privada nova fora do repositório para `WORK`.

Executa na raiz do projeto. Usa uma conta do Porta-chaves por identificador. Na primeira preparação, cria a chave com `"$SPARKLE_SDK/bin/generate_keys" --account "$ID"` depois de definir `ID`. Nas builds seguintes, reutiliza a mesma chave.

```sh
set -eu
ID=$(plutil -extract CFBundleIdentifier raw Studio/Info.plist)
NAME=$(plutil -extract CFBundleName raw Studio/Info.plist)
export STUDIO_FEED_URL="$STUDIO_BASE_URL/$ID/appcast.xml"
STUDIO_PUBLIC_KEY=$("$SPARKLE_SDK/bin/generate_keys" --account "$ID" -p)
export STUDIO_PUBLIC_KEY
python3 -B -m unittest discover -s StudioSparkle
STUDIO_BUILD=5 python3 -B StudioSparkle/build.py "$WORK/5/$NAME.app"
STUDIO_BUILD=6 python3 -B StudioSparkle/build.py "$WORK/6/$NAME.app"
python3 -B StudioSparkle/beta.py "$WORK/5/$NAME.app" "$WORK/6/$NAME.app" "$WORK/verified"
```

As builds 5 e 6 exemplificam um ensaio local com o mesmo código. Para uma atualização real, usa a última build de confiança já distribuída e uma candidata com número superior. O processo de compilação aplica uma assinatura ad hoc para testes locais. A distribuição externa exige validar a assinatura de distribuição, os componentes internos do Sparkle, a notarização e o Gatekeeper.

O comando `beta.py` prepara um catálogo de teste novo com uma única beta e o respetivo ZIP completo. Confere a chave pública da aplicação anterior, as assinaturas Ed25519 do XML e do ZIP, o canal, o endereço e a identidade da aplicação no arquivo. Os dois ficheiros ficam na pasta privada de destino. Mantém essa pasta separada dos catálogos estáveis e dos jogos.

## Antes de disponibilizar

- Os testes portáteis usam assinaturas temporárias reais com dados sintéticos e simulam as ferramentas do macOS. Valida a compilação, a assinatura e a atualização completa num Mac de teste.
- Coloca primeiro o ZIP e depois o XML no endereço de testes exclusivo do menu. Confirma que a build anterior só recebe a candidata após ativar as betas. Testa também uma transferência interrompida e um pacote inválido num ambiente isolado.
- Confirma o reinício, a nova build, a manutenção das preferências e o arranque do mesmo jogo. Não publiques aplicações, arquivos, chaves privadas, dados de jogo ou gravações no repositório.
