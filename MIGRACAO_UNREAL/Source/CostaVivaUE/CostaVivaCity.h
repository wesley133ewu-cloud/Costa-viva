#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "CostaVivaCity.generated.h"

class UInstancedStaticMeshComponent;
class UStaticMesh;

UCLASS()
class COSTAVIVAUE_API ACostaVivaCity : public AActor
{
    GENERATED_BODY()

public:
    ACostaVivaCity();

protected:
    virtual void OnConstruction(const FTransform& Transform) override;

    UPROPERTY(VisibleAnywhere, Category="Costa Viva")
    TObjectPtr<USceneComponent> SceneRoot;

    UPROPERTY(VisibleAnywhere, Category="Costa Viva")
    TObjectPtr<UInstancedStaticMeshComponent> GroundInstances;

    UPROPERTY(VisibleAnywhere, Category="Costa Viva")
    TObjectPtr<UInstancedStaticMeshComponent> RoadInstances;

    UPROPERTY(VisibleAnywhere, Category="Costa Viva")
    TObjectPtr<UInstancedStaticMeshComponent> BuildingInstances;

    UPROPERTY(VisibleAnywhere, Category="Costa Viva")
    TObjectPtr<UInstancedStaticMeshComponent> BeachInstances;

    UPROPERTY(EditAnywhere, Category="Costa Viva", meta=(ClampMin="1", ClampMax="8"))
    int32 BlocksPerSide = 5;

    UPROPERTY(EditAnywhere, Category="Costa Viva", meta=(ClampMin="600", ClampMax="3000"))
    float BlockSize = 1200.0f;

    UPROPERTY(EditAnywhere, Category="Costa Viva")
    float RoadWidth = 220.0f;

private:
    void AddBox(UInstancedStaticMeshComponent* Component, const FVector& Location,
                const FVector& Scale, float Yaw = 0.0f);
};