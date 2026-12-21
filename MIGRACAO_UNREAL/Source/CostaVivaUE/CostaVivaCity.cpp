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
    const FTransform Instance(FRotator(0.0f, Yaw, 0.0f), Location, Scale);
    Component->AddInstance(Instance);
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

    // Base ground and a simple coastal strip.
    AddBox(GroundInstances, FVector(0, 0, -45), FVector(Total * 0.006f, Total * 0.006f, 0.08f));
    AddBox(BeachInstances, FVector(Total * 0.22f, -Total * 0.58f, -5),
           FVector(Total * 0.006f, Total * 0.0012f, 0.035f));
    AddBox(BeachInstances, FVector(Total * 0.22f, -Total * 0.72f, -18),
           FVector(Total * 0.006f, Total * 0.0015f, 0.025f));

    for (int32 X = 0; X < BlocksPerSide; ++X)
    {
        for (int32 Y = 0; Y < BlocksPerSide; ++Y)
        {
            const float CX = Start + X * BlockSize + Half;
            const float CY = Start + Y * BlockSize + Half;

            // Streets form a connected grid; the center of each cell remains a buildable block.
            AddBox(RoadInstances, FVector(CX, CY, -8),
                   FVector((BlockSize - RoadWidth) * 0.0047f, (BlockSize - RoadWidth) * 0.0047f, 0.035f));

            const float Footprint = (BlockSize - RoadWidth) * 0.30f;
            const int32 BuildingCount = 2 + ((X + Y) % 3);
            for (int32 B = 0; B < BuildingCount; ++B)
            {
                const float OffsetX = (B % 2 == 0 ? -1.0f : 1.0f) * Footprint * 0.42f;
                const float OffsetY = (B < 2 ? -1.0f : 1.0f) * Footprint * 0.42f;
                const float Height = 180.0f + float((X * 7 + Y * 11 + B * 13) % 5) * 75.0f;
                AddBox(BuildingInstances,
                       FVector(CX + OffsetX, CY + OffsetY, Height * 0.5f),
                       FVector(Footprint * 0.0010f, Footprint * 0.0010f, Height * 0.005f));
            }
        }
    }
}