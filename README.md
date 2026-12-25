# Costa Viva — Etapa 1

Jogo de mundo aberto original para Android/iOS, feito em **Godot 4.8** (GDScript, renderizador Mobile).

**Status:** o teste automático passa no GitHub Actions; o APK ainda não foi testado em celular.

**APK:** link direto em *Releases* → `teste-novo` (versão do ramo em desenvolvimento), ou aba *Actions* → última execução → *Artifacts* → `costa-viva-apk`.

## Abrir no computador
1. Baixe o Godot 4.8 (versão padrão, sem .NET) em https://godotengine.org/download
2. No gerenciador de projetos: *Importar* → escolha `project.godot`
3. Pressione **F5**. Mouse simula toque; WASD anda, Shift corre, Espaço pula.

## Teste automático
    godot --headless --path . -s test/smoke_test.gd
Deve terminar com `ALL OK`.

## Instalar no Android
1. Instale o OpenJDK 17 e o Android SDK (o Android Studio já traz o SDK).
2. No Godot: *Editor → Editor Settings → Export → Android*: informe os caminhos do Java e do SDK.
3. *Editor → Manage Export Templates → Download*.
4. *Project → Export → Add → Android*.
5. Ative a depuração USB no celular, conecte o cabo e clique no ícone do Android no topo do editor.

Guia oficial: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

iOS exige um Mac com Xcode e conta de desenvolvedor Apple.

## Arquitetura
| Arquivo | Sistema |
|---|---|
| `scripts/main.gd` | monta e conecta os sistemas; iluminação e céu |
| `scripts/city.gd` | geração da cidade |
| `scripts/player.gd` | movimentação e física |
| `scripts/hero_model.gd` | modelos e animações |
| `scripts/camera_rig.gd` | câmera em terceira pessoa |
| `scripts/touch_controls.gd` | toque e teclado |
| `scripts/hud.gd` | HUD |
| `scripts/gangs.gd` | gangues |
| `tools/make_textures.py` | pinta as texturas de `assets/textures/` |
| `shaders/` | mar |

## Menu e salvamento
Teclado (setas, Enter, Esc), controle (A confirma, B volta, Start pausa) e toque.
Três espaços de salvamento em `user://saves`; o jogo salva ao pausar e ao sair do aplicativo.
Sons e música são gerados por `scripts/game_audio.gd`.

## Protagonista
*Opções → Personagem* troca o modelo e importa um `.glb` (ou `.gltf` sem arquivos externos), até 60 MB.
O modelo precisa ter animações de parado e andar, ou usar o esqueleto da Universal Animation Library.
Corpo e animações padrão: [Quaternius](https://quaternius.com), CC0. A roupa foi pintada na textura.

Casas e prédios: [Quaternius](https://quaternius.com), CC0. Árvores: [PSX Trees](https://gravyassets.itch.io), da Gravy Assets, CC0. Carros: [Rally Cars Low Poly](https://kkyqr.itch.io/rally-cars-low-poly-3d-models), de Kayque Rotondo, CC0. Postes e bancos: [KayKit City Builder Bits](https://www.kaylousberg.com), de Kay Lousberg, CC0. Licenças em `assets/models/`.

## Cidade
Mapa original em estilo de 2004: centro com arranha-céus, viaduto, quadras, bairros, parque com lago,
aeroporto, porto, píer, montanhas, morros com estrada, viaduto com rampas, estádio, névoa colorida
e texturas pequenas pintadas por `tools/make_textures.py`.

## Morro e gangues
O Morro do Mirante fica ao norte e a praia ao sul. Duas gangues (Maré e Ladeira) revidam quando
levam soco; três socos derrubam um membro.

## Polícia e procurado (`scripts/police.gd`)
- Crime só conta se alguém viu: viatura ou policial por perto, ou um pedestre (soco, atropelamento, roubar carro do trânsito).
- 1 a 5 estrelas. Mais estrelas trazem mais viaturas e policiais, mais rápidos. Com 1 ou 2 estrelas eles prendem; com 3 ou mais, batem.
- Para escapar, fique fora da vista deles até as estrelas sumirem (elas piscam durante a busca). Pintar o carro na oficina também limpa.
- Preso: multa e volta na **Delegacia**. Sem vida: taxa e volta em casa ou no **Hospital**. A missão em andamento falha.
- Dirigindo há o botão **BUZINA** (tecla H), que espanta pedestres.

## Próximas etapas
1. Validar no celular (FPS, controles, visual)
2. Veículos dirigíveis
3. Trânsito e pedestres
4. Modelos 3D e animações prontos (.glb) no lugar das formas geradas
5. Clima
6. Missões, economia, propriedades
7. Carregamento do mapa por blocos para ampliar a cidade

- **Oficina**: entre dirigindo no galpão laranja e toque em **TUNING**.
- **Mapa** (botão MAPA ou tecla M): toque em um lugar para traçar a rota.

- **Novo jogo** abre com a chegada no aeroporto (botão PULAR CENA, Esc ou Start pulam). Primeiro objetivo: sair do aeroporto.
