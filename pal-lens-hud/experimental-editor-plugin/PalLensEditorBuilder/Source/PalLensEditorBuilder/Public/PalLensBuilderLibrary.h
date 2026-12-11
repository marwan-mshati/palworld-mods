#pragma once

#include "CoreMinimal.h"
#include "Kismet/BlueprintFunctionLibrary.h"
#include "PalLensBuilderLibrary.generated.h"

UCLASS()
class PALLENSEDITORBUILDER_API UPalLensBuilderLibrary final
    : public UBlueprintFunctionLibrary
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintCallable, Category = "Pal Lens|Editor")
    static FString BuildHybridTestAssets();
};
