#include "CostaVivaCharacter.h"
#include "Camera/CameraComponent.h"
#include "GameFramework/SpringArmComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Components/InputComponent.h"

ACostaVivaCharacter::ACostaVivaCharacter()
{
    PrimaryActorTick.bCanEverTick = false;

    GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
    GetCharacterMovement()->bOrientRotationToMovement = true;
    bUseControllerRotationYaw = false;

    CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
    CameraBoom->SetupAttachment(RootComponent);
    CameraBoom->TargetArmLength = 420.0f;
    CameraBoom->bUsePawnControlRotation = true;
    CameraBoom->SetRelativeLocation(FVector(0.0f, 0.0f, 65.0f));

    FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
    FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
    FollowCamera->bUsePawnControlRotation = false;
}

void ACostaVivaCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);
    check(PlayerInputComponent);

    PlayerInputComponent->BindAxis("MoveForward", this, &ACostaVivaCharacter::MoveForward);
    PlayerInputComponent->BindAxis("MoveRight", this, &ACostaVivaCharacter::MoveRight);
    PlayerInputComponent->BindAxis("Turn", this, &ACostaVivaCharacter::TurnCamera);
    PlayerInputComponent->BindAxis("LookUp", this, &ACostaVivaCharacter::LookCamera);
    PlayerInputComponent->BindAction("Sprint", IE_Pressed, this, &ACostaVivaCharacter::StartSprint);
    PlayerInputComponent->BindAction("Sprint", IE_Released, this, &ACostaVivaCharacter::StopSprint);
}

void ACostaVivaCharacter::MoveForward(float Value)
{
    if (Controller && FMath::Abs(Value) > KINDA_SMALL_NUMBER)
    {
        const FRotator YawRotation(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
        AddMovementInput(FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X), Value);
    }
}

void ACostaVivaCharacter::MoveRight(float Value)
{
    if (Controller && FMath::Abs(Value) > KINDA_SMALL_NUMBER)
    {
        const FRotator YawRotation(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
        AddMovementInput(FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y), Value);
    }
}

void ACostaVivaCharacter::TurnCamera(float Value)
{
    AddControllerYawInput(Value);
}

void ACostaVivaCharacter::LookCamera(float Value)
{
    AddControllerPitchInput(Value);
}

void ACostaVivaCharacter::StartSprint()
{
    GetCharacterMovement()->MaxWalkSpeed = SprintSpeed;
}

void ACostaVivaCharacter::StopSprint()
{
    GetCharacterMovement()->MaxWalkSpeed = WalkSpeed;
}