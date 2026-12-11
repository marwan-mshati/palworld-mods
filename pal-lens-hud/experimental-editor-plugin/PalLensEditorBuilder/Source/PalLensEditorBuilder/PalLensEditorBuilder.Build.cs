using UnrealBuildTool;

public class PalLensEditorBuilder : ModuleRules
{
    public PalLensEditorBuilder(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

        PublicDependencyModuleNames.AddRange(new[]
        {
            "Core",
            "CoreUObject",
            "Engine",
            "Pal",
            "UMG"
        });

        PrivateDependencyModuleNames.AddRange(new[]
        {
            "AssetRegistry",
            "AssetTools",
            "BlueprintGraph",
            "EditorScriptingUtilities",
            "Kismet",
            "Slate",
            "SlateCore",
            "UMGEditor",
            "UnrealEd"
        });
    }
}
