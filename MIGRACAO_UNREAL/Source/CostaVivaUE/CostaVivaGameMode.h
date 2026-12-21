#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "CostaVivaGameMode.generated.h"

UCLASS()
class COSTAVIVAUE_API ACostaVivaGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    ACostaVivaGameMode();
    virtual void BeginPlay() override;
};