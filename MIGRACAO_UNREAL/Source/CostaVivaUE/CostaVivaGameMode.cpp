#include "CostaVivaGameMode.h"
#include "CostaVivaCharacter.h"
#include "CostaVivaCity.h"
#include "Engine/World.h"

ACostaVivaGameMode::ACostaVivaGameMode()
{
    DefaultPawnClass = ACostaVivaCharacter::StaticClass();
}

void ACostaVivaGameMode::BeginPlay()
{
    Super::BeginPlay();
    if (UWorld* World = GetWorld())
    {
        World->SpawnActor<ACostaVivaCity>(ACostaVivaCity::StaticClass(), FVector::ZeroVector, FRotator::ZeroRotator);
    }
}