#include "CostaVivaCity.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "UObject/ConstructorHelpers.h"

ACostaVivaCity::ACostaVivaCity()
{
    PrimaryActorTick.bCanEverTick = false;
    SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
    SetRootComponent(SceneRoot);

    GroundInstances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Ground"));
    GroundInstances->SetupAttachment(SceneRoot);
    RoadInstances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Roads"));
    RoadInstances->SetupAttachment(SceneRoot);
    BuildingInstances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Buildings"));
    BuildingInstances->SetupAttachment(SceneRoot);
    BeachInstances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Beach"));
    BeachInstances->SetupAttachment(SceneRoot);

    static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (CubeMesh.Succeeded())
    {
        GroundInstances->SetStaticMesh(CubeMesh.Object);
        RoadInstances->SetStaticMesh(CubeMesh.Object);
        BuildingInstances->SetStaticMesh(CubeMesh.Object);
        BeachInstances->SetStaticMesh(CubeMesh.Object);
    }
    GroundInstances->SetCollisionProfileName(TEXT("BlockAll"));
    RoadInstances->SetCollisionProfileName(TEXT("BlockAll"));
    BuildingInstances->SetCollisionProfileName(TEXT("BlockAll"));
    BeachInstances->SetCollisionProfileName(TEXT("BlockAll"));
}

void ACostaVivaCity::AddBox(UInstancedStaticMeshComponent* Component,
                            const FVector& Location, const FVector& Scale, float Yaw)
{
    if (!Component) return;
    Component->AddInstance(FTransform(FRotator(0.0f, Yaw, 0.0f), Location, Scale));
}

void ACostaVivaCity::OnConstruction(const FTransform& Transform)
{
    Super::OnConstruction(Transform);
    GroundInstances->ClearInstances();
    RoadInstances->ClearInstances();
    BuildingInstances->ClearInstances();
    BeachInstances->ClearInstances();

    const float Half = BlockSize * 0.5f;
    const float Total = BlocksPerSide * BlockSize;
    const float Start = -Total * 0.5f;
    const float StreetZ = -82.0f;

    AddBox(GroundInstances, FVector(0, 0, -120), FVector(Total * 0.01f, Total * 0.01f, 0.9f));

    // Connected road grid along the boundaries of each city block.
    for (int32 I = 0; I <= BlocksPerSide; ++I)
    {
        const float Edge = Start + I * BlockSize;
        AddBox(RoadInstances, FVector(Edge, 0, StreetZ),
               FVector(RoadWidth * 0.01f, Total * 0.01f, 0.35f));
        AddBox(RoadInstances, FVector(0, Edge, StreetZ),
               FVector(Total * 0.01f, RoadWidth * 0.01f, 0.35f));
    }

    // Two coastal bands: a broad sand-colored placeholder and a narrow water placeholder.
    AddBox(BeachInstances, FVector(Total * 0.22f, -Total * 0.58f, -82),
           FVector(Total * 0.01f, Total * 0.0012f, 0.25f));
    AddBox(BeachInstances, FVector(Total * 0.22f, -Total * 0.72f, -88),
           FVector(Total * 0.01f, Total * 0.0015f, 0.20f));

    for (int32 X = 0; X < BlocksPerSide; ++X)
    {
        for (int32 Y = 0; Y < BlocksPerSide; ++Y)
        {
            const float CX = Start + X * BlockSize + Half;
            const float CY = Start + Y * BlockSize + Half;
            const float Footprint = (BlockSize - RoadWidth) * 0.24f;
            const int32 BuildingCount = 2 + ((X + Y) % 3);

            for (int32 B = 0; B < BuildingCount; ++B)
            {
                const float OffsetX = (B % 2 == 0 ? -1.0f : 1.0f) * Footprint * 0.62f;
                const float OffsetY = (B < 2 ? -1.0f : 1.0f) * Footprint * 0.62f;
                const float Height = 180.0f + float((X * 7 + Y * 11 + B * 13) % 5) * 75.0f;
                AddBox(BuildingInstances, FVector(CX + OffsetX, CY + OffsetY, StreetZ + Height * 0.5f),
                       FVector(Footprint * 0.01f, Footprint * 0.01f, Height * 0.01f));
            }
        }
    }
}