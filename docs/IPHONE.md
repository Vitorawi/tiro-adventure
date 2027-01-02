# App de iPhone (TestFlight)

O jogo também vira app de iPhone. A versão Web continua igual e é a mais rápida para o dia a dia; o app serve para
testar no aparelho como app de verdade e, mais tarde, para publicar na App Store.

- **Onde roda:** `.github/workflows/ios.yml`, num Mac do GitHub (`macos-26`). Nada disso publica a versão Web.
- **Quem faz o quê:** `tools/ios/projeto.sh` gera o projeto do Xcode com o Godot (funciona no Linux também),
  `tools/ios/enviar.sh` assina e envia ao TestFlight, `tools/ios/simulador.sh` abre o app num iPhone simulado e
  guarda fotos, `tools/ios/AreaSegura.swift` faz o jogo começar abaixo do recorte da câmera.
- **Configuração do app:** preset "iOS" de `game/export_presets.cfg` (o Web precisa continuar sendo o primeiro).
  Ícone (provisório) e imagem de abertura em `game/ios/`, fora do pacote do jogo.
- **Identificador:** `com.vitorawi.tiroadventure`. Depois do primeiro envio, a Apple não deixa mais trocar.
- **Número da versão:** `application/short_version` no preset; o número do envio é o da rodada no GitHub.
- **Diferenças para a Web:** o progresso é outro (começa do zero), toda a arte vai dentro do app e não existe o aviso
  "Nova versão!" (quem atualiza é o TestFlight).
- **Fonte de perto:** é a mesma página da Web. `tools/ios/fonte.py` põe os arquivos dentro do app e
  `tools/ios/FonteDePerto.swift` abre um navegador embutido por cima do jogo. Os dois conversam por arquivos em
  `Documents/fonte` (`pedido` e `resposta`). Se a cena não abrir, o jogo avisa e deixa tocar de novo.
- **Tela de carregamento:** `tools/ios/Abertura.swift` repete a tela da Web (`docs/DEPLOY.md`) por cima do jogo, desde o
  primeiro instante até a home aparecer. O jogo escreve em `Documents/abertura` a `fase` (qual desenho mostrar na próxima
  vez) e `pronto` (depois do primeiro quadro). Sem aviso, ela sai sozinha em 30 s. `tools/ios/simulador.sh` filma as duas
  aberturas.

## Uma vez só: ligar a conta da Apple

1. [Criar o identificador](https://developer.apple.com/account/resources/identifiers/add/bundleId): App IDs, App.
   Descrição `Tiro Adventure`, Bundle ID Explicit `com.vitorawi.tiroadventure`, sem marcar nenhuma capacidade.
2. [Criar o app](https://appstoreconnect.apple.com/apps): botão +, New App, iOS, nome `Tiro Adventure`, idioma
   Português (Brasil), o identificador do passo 1, SKU `tiro-adventure`, acesso Full. O nome precisa estar livre na
   App Store; se não estiver, use outro parecido (dá para mudar depois).
3. [Criar a chave](https://appstoreconnect.apple.com/access/integrations/api): Team Keys, Generate API Key, nome
   `GitHub`, acesso **Admin** (é o que deixa a Apple assinar sem certificado no computador). Baixe o arquivo `.p8`:
   só dá para baixar uma vez.
4. [Guardar quatro segredos no GitHub](https://github.com/Vitorawi/tiro-adventure/settings/secrets/actions):
   `APPLE_TEAM_ID` ([Team ID](https://developer.apple.com/account#MembershipDetailsCard)), `ASC_ISSUER_ID` e
   `ASC_KEY_ID` (os dois na página da chave) e `ASC_KEY_P8` (o texto inteiro do arquivo, com BEGIN e END).
   Nunca pôr esses valores no código nem numa conversa: o repositório é público.
5. No app, aba TestFlight, criar um grupo em Internal Testing com a distribuição automática ligada e se colocar nele.
   **Regra do Vitor (02/01/2027):** o teste interno é sempre o canal `dev` e o externo é sempre o `prod`, sem o painel DEV,
   da mesma versão e do mesmo código. A opção `dois` monta e envia os dois juntos (números `N.T.2` = dev, `N.T.1` = prod).
   `tools/ios/enviar.sh` marca o `dev` como "só interno", então ele nunca cai num grupo externo. Quem convida é o Vitor, e a
   primeira versão externa passa pela revisão da Apple. Até a 0.1.11 só existe o interno.
   No iPhone, instalar o app TestFlight e entrar com a mesma conta.

## Enviar uma versão

GitHub, Actions, **iPhone (TestFlight)**, Run workflow. `dois` (o padrão) envia o interno e o externo; `dev` tem as
ferramentas de teste e o gravador de desempenho; `prod` é o jogo normal. O botão só aparece com o arquivo na `main`. Sem os segredos, a rodada só confere se o app monta.
Depois de enviado, a Apple ainda processa o app antes de ele aparecer no TestFlight. Cada versão vale 90 dias.

**Primeiro envio:** 27/12/2026, versão 0.1.0 (4.1), aceita pela Apple e "Em testes" em menos de dez minutos.

- Dá para fazer tudo pelo Safari do iPhone. No App Store Connect em português: **Distribuição** (no alto, à direita)
  troca para **TestFlight**; o título **Compilações** abre o menu com **Teste interno**. "Adicionar para revisão" e os
  avisos da China são da loja, não do teste.
- O iPhone simulado só abre num Mac Intel (`macos-26-intel`), porque a biblioteca do Godot para o simulador é x86_64.
  Demora uns 20 minutos e não segura o envio. Três fotos saem em base64 no registro (`FOTO1`, `FOTO2`, `FOTO4`).
- **Até abril de 2027:** a Apple passa a exigir o Xcode 27 (SDK do iOS 27). Trocar a máquina no `ios.yml` antes disso.
