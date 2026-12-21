# Costa Viva — migração para Unity 6

Esta pasta inicia a reconstrução do Costa Viva em Unity 6, mantendo o projeto Godot original intacto na branch `main`.

## Estado real
- Estrutura inicial Unity 6 criada.
- Controlador base em terceira pessoa com CharacterController e entrada de teclado/toque.
- Câmera de acompanhamento.
- Cena inicial e guia de montagem.
- **Ainda não é uma conversão completa**: cidade, praia, água, shaders, personagem e interface originais precisam ser recriados e validados dentro do Editor Unity.
- Nenhum APK foi compilado nesta etapa.

## Abrir
Use Unity Hub com Unity 6 (6000.0 LTS), abra a pasta `MIGRACAO_UNITY` e aguarde a importação. Para Android, instale pelo Unity Hub os módulos Android Build Support, Android SDK & NDK Tools e OpenJDK.

## Cena inicial
Crie uma cena vazia, adicione um Capsule com `CharacterController`, adicione `CostaVivaPlayerController` ao Capsule e uma Camera com `CostaVivaCameraFollow`. Arraste o Capsule no campo Target da câmera. A entrada touch básica usa o lado esquerdo da tela para mover e o lado direito para girar a câmera.

## Próximas etapas
1. Recriar terreno e litoral com escala compatível com o original.
2. Portar a cidade procedural e o streaming por distância.
3. Refazer água, areia, estradas e fachadas em shaders URP.
4. Integrar modelo/rig/animações, HUD e menu.
5. Testar em Android real e ajustar desempenho antes de gerar APK.

O conteúdo original da Godot continua preservado na raiz do repositório.