#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "CostaVivaCharacter.generated.h"

class USpringArmComponent;
class UCameraComponent;

UCLASS()
class COSTAVIVAUE_API ACostaVivaCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    ACostaVivaCharacter();

protected:
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;
    void MoveForward(float Value);
    void MoveRight(float Value);
    void TurnCamera(float Value);
    void LookCamera(float Value);
    void StartSprint();
    void StopSprint();

    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category="Camera")
    TObjectPtr<USpringArmComponent> CameraBoom;

    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category="Camera")
    TObjectPtr<UCameraComponent> FollowCamera;

    UPROPERTY(EditDefaultsOnly, Category="Movement")
    float WalkSpeed = 360.0f;

    UPROPERTY(EditDefaultsOnly, Category="Movement")
    float SprintSpeed = 620.0f;
};