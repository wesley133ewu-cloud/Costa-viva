# Costa Viva — migração para Unreal Engine 5

## Estado
Migração iniciada como trilha paralela. O projeto Godot original permanece intacto na branch main. Este repositório ainda não contém um projeto Unreal compilável nem os modelos 3D-fonte necessários para uma conversão fiel.

## Inventário confirmado na versão Godot
- Cidade procedural: `scripts/city.gd` (quadras, ruas, comércio, parque, posto e praia; streaming por enquadramento da câmera).
- Personagem e movimento: `scripts/player.gd`, `scripts/character_model.gd`.
- Câmera terceira pessoa: `scripts/camera_rig.gd`.
- Controles móveis: `scripts/touch_controls.gd`.
- HUD, menu e carregamento: `scripts/hud.gd`, `scripts/main_menu.gd`, `scripts/loading_screen.gd`.
- Ciclo de iluminação: `scripts/main.gd`.
- Materiais/shaders: `shaders/*.gdshader`, incluindo água, areia, asfalto, concreto e fachadas.

## Mapeamento Godot → Unreal
| Godot | Unreal Engine 5 |
|---|---|
| CharacterBody3D | ACharacter + CharacterMovementComponent |
| SpringArm3D + Camera3D | USpringArmComponent + UCameraComponent |
| GDScript de cidade | Actors/Components C++ ou Blueprints por distrito |
| Meshes procedurais | Static Meshes / Procedural Mesh Component |
| gdshader | Material Graph / Custom HLSL |
| CanvasLayer / Control | UMG Widgets |
| streaming por câmera | World Partition + Data Layers + HLOD |
| controles touch | Enhanced Input + Common UI / UMG |

## Ordem de migração
1. Criar projeto UE5 com alvo Android e renderização mobile; manter um perfil de qualidade escalável.
2. Implementar personagem, câmera e Enhanced Input; validar caminhada, corrida, salto e toque.
3. Recriar a cidade em blocos/distritos, com colisões e carregamento por distância/visibilidade.
4. Recriar praia, areia e água como materiais e geometria próprios da Unreal; não converter shader automaticamente.
5. Recriar HUD, menu e tela de carregamento em UMG.
6. Integrar modelos, texturas, rig e animações originais quando forem fornecidos.
7. Medir no aparelho-alvo e ajustar iluminação, sombras, LOD, HLOD e resolução dinâmica antes de gerar APK.

## Limitações e preservação
- Não remover nem sobrescrever o projeto Godot durante a migração.
- O repositório atual contém principalmente código e geometria procedural; não há pacote de modelos/rigs 3D importáveis no inventário atual.
- O APK não substitui os arquivos-fonte e não é uma base adequada para reconstrução do projeto Unreal.
- Esta documentação é o primeiro marco de migração; ainda não é um projeto UE5 compilável, APK ou conversão concluída.
