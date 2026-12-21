#include "CostaVivaGameMode.h"
#include "CostaVivaCharacter.h"

ACostaVivaGameMode::ACostaVivaGameMode()
{
    DefaultPawnClass = ACostaVivaCharacter::StaticClass();
}