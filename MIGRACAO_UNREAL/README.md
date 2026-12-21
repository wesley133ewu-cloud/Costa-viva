# Costa Viva — reconstrução Unreal Engine 5

## Estado real
A branch `unreal-port` agora contém um esqueleto de projeto UE 5.4 em C++, com personagem em terceira pessoa, câmera spring-arm, caminhada/corrida, GameMode e um primeiro blockout procedural de cidade costeira. O projeto Godot original permanece intacto na branch `main`.

**Ainda não é um APK nem uma conversão fiel pronta para jogar.** O código não foi compilado nesta sessão; falta abrir/compilar no Unreal 5.4, criar e salvar um mapa inicial, validar os controles no Android e substituir o blockout por modelos, materiais e animações finais.

## O que já foi reconstruído nesta branch
- `CostaVivaCharacter`: personagem ACharacter, câmera terceira pessoa, movimento e corrida.
- `CostaVivaGameMode`: define o personagem e instancia a cidade no início.
- `CostaVivaCity`: blockout procedural com chão, malha de ruas, blocos de prédios e faixa costeira usando instâncias de cubos para prototipagem.
- Configuração inicial de renderização mobile e joystick virtual padrão do Unreal.
- Targets Game e Editor para o módulo C++.

## O que ainda falta
1. Compilar o projeto com Unreal Engine 5.4 e corrigir eventuais erros de compilação.
2. Criar/salvar o mapa inicial e definir a experiência de entrada.
3. Portar a cidade Godot real para distritos com geometria, colisões e streaming por distância/visibilidade.
4. Recriar água, areia, praia, fachadas, asfalto e iluminação com materiais próprios da Unreal.
5. Implementar HUD, menu, tela de carregamento e controles touch completos.
6. Integrar modelos 3D, rig, animações e sons; o repositório Godot atual não contém um pacote completo desses assets.
7. Testar em Android, ajustar desempenho e só então gerar/assinar APK.

## Como testar quando houver uma máquina Unreal disponível
- Abrir `CostaVivaUE.uproject` no Unreal Engine 5.4.
- Gerar os arquivos de projeto C++ se o editor solicitar.
- Compilar o módulo `CostaVivaUE`.
- Criar um mapa vazio, salvar em `Content/Maps/Main` e defini-lo como mapa inicial nas configurações do projeto.
- Executar no editor; depois configurar Android SDK/NDK e empacotar para Android.

## Limite da compilação em nuvem
O workflow Android existente no repositório é exclusivo da versão Godot. GitHub-hosted runners não incluem Unreal Engine; a compilação UE requer uma máquina/runner com a engine instalada e acesso/licença válidos. Não existe APK Unreal gerado até que essa etapa seja executada.

## Inventário da versão Godot de referência
- Cidade: `scripts/city.gd`.
- Personagem: `scripts/player.gd`, `scripts/character_model.gd`.
- Câmera: `scripts/camera_rig.gd`.
- Controles: `scripts/touch_controls.gd`.
- HUD, menu e loading: `scripts/hud.gd`, `scripts/main_menu.gd`, `scripts/loading_screen.gd`.
- Ciclo de iluminação: `scripts/main.gd`.
- Shaders: `shaders/*.gdshader`.

## Preservação
Não sobrescrever nem apagar a branch `main` da Godot durante a migração. Esta branch é a reconstrução paralela em Unreal.
