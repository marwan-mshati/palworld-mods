#include "PalLensBuilderLibrary.h"

#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetToolsModule.h"
#include "Blueprint/UserWidget.h"
#include "Blueprint/WidgetBlueprintLibrary.h"
#include "Blueprint/WidgetTree.h"
#include "Components/Border.h"
#include "Components/CanvasPanel.h"
#include "Components/CanvasPanelSlot.h"
#include "Components/HorizontalBox.h"
#include "Components/HorizontalBoxSlot.h"
#include "Components/Image.h"
#include "Components/Overlay.h"
#include "Components/OverlaySlot.h"
#include "Components/ProgressBar.h"
#include "Components/SizeBox.h"
#include "Components/Spacer.h"
#include "Components/TextBlock.h"
#include "Components/VerticalBox.h"
#include "Components/VerticalBoxSlot.h"
#include "Components/Widget.h"
#include "EditorAssetLibrary.h"
#include "EdGraph/EdGraph.h"
#include "EdGraph/EdGraphPin.h"
#include "EdGraphSchema_K2.h"
#include "Engine/Blueprint.h"
#include "Engine/PrimaryAssetLabel.h"
#include "Engine/SCS_Node.h"
#include "Engine/SimpleConstructionScript.h"
#include "Factories/BlueprintFactory.h"
#include "IAssetTools.h"
#include "K2Node_CallFunction.h"
#include "K2Node_DynamicCast.h"
#include "K2Node_Event.h"
#include "K2Node_FunctionEntry.h"
#include "K2Node_FunctionResult.h"
#include "K2Node_IfThenElse.h"
#include "K2Node_Self.h"
#include "K2Node_VariableGet.h"
#include "K2Node_VariableSet.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetMathLibrary.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Kismet/KismetTextLibrary.h"
#include "Kismet2/BlueprintEditorUtils.h"
#include "Kismet2/KismetEditorUtilities.h"
#include "GameFramework/Controller.h"
#include "GameFramework/HUD.h"
#include "GameFramework/PlayerController.h"
#include "PalHUDInGame.h"
#include "UObject/UnrealType.h"
#include "WidgetBlueprint.h"
#include "WidgetBlueprintFactory.h"

namespace PalLensBuilder
{
constexpr const TCHAR* AssetPath = TEXT("/Game/Mods/PalLensV11");
constexpr int32 ChunkId = 3812;

const FLinearColor Background(0.020f, 0.035f, 0.050f, 0.96f);
const FLinearColor HeaderBackground(0.035f, 0.065f, 0.085f, 0.98f);
const FLinearColor SectionBackground(0.035f, 0.055f, 0.070f, 0.92f);
const FLinearColor Accent(0.10f, 0.73f, 0.82f, 1.0f);
const FLinearColor Primary(0.91f, 0.96f, 0.98f, 1.0f);
const FLinearColor Secondary(0.58f, 0.68f, 0.72f, 1.0f);
const FLinearColor Positive(0.20f, 0.88f, 0.58f, 1.0f);

bool AddWidgetBridgeFunctions(UWidgetBlueprint* Blueprint);

template <typename T>
T* MakeWidget(UWidgetTree* Tree, const FName Name, const bool bVariable = false)
{
    T* Widget = Tree->ConstructWidget<T>(T::StaticClass(), Name);
    Widget->bIsVariable = bVariable;
    Widget->SetVisibility(ESlateVisibility::HitTestInvisible);
    return Widget;
}

UTextBlock* MakeText(
    UWidgetTree* Tree,
    const FName Name,
    const FString& Value,
    const int32 Size,
    const FLinearColor& Color,
    const bool bVariable = false,
    const ETextJustify::Type Justify = ETextJustify::Left)
{
    UTextBlock* Text = MakeWidget<UTextBlock>(Tree, Name, bVariable);
    Text->SetText(FText::FromString(Value));
    Text->SetColorAndOpacity(FSlateColor(Color));
    Text->SetJustification(Justify);
    Text->SetAutoWrapText(false);
    FSlateFontInfo Font = Text->GetFont();
    Font.Size = Size;
    Text->SetFont(Font);
    return Text;
}

void AddVertical(UVerticalBox* Parent, UWidget* Child, const FMargin Padding = FMargin(0.0f))
{
    UVerticalBoxSlot* Slot = Parent->AddChildToVerticalBox(Child);
    Slot->SetPadding(Padding);
    Slot->SetHorizontalAlignment(HAlign_Fill);
}

void AddHorizontal(
    UHorizontalBox* Parent,
    UWidget* Child,
    const FMargin Padding = FMargin(0.0f),
    const float Fill = 0.0f,
    const EHorizontalAlignment Alignment = HAlign_Fill)
{
    UHorizontalBoxSlot* Slot = Parent->AddChildToHorizontalBox(Child);
    Slot->SetPadding(Padding);
    Slot->SetHorizontalAlignment(Alignment);
    Slot->SetVerticalAlignment(VAlign_Center);
    if (Fill > 0.0f)
    {
        FSlateChildSize Size;
        Size.SizeRule = ESlateSizeRule::Fill;
        Size.Value = Fill;
        Slot->SetSize(Size);
    }
}

USizeBox* FixedBox(
    UWidgetTree* Tree,
    const FName Name,
    UWidget* Content,
    const float Width,
    const float Height = 0.0f,
    const bool bVariable = false)
{
    USizeBox* Box = MakeWidget<USizeBox>(Tree, Name, bVariable);
    if (Width > 0.0f)
    {
        Box->SetWidthOverride(Width);
    }
    if (Height > 0.0f)
    {
        Box->SetHeightOverride(Height);
    }
    if (Content != nullptr)
    {
        Box->SetContent(Content);
    }
    return Box;
}

UBorder* MakePanel(
    UWidgetTree* Tree,
    const FName Name,
    const FLinearColor& Color,
    const FMargin Padding,
    const bool bVariable = false)
{
    UBorder* Panel = MakeWidget<UBorder>(Tree, Name, bVariable);
    Panel->SetBrushColor(Color);
    Panel->SetPadding(Padding);
    Panel->SetHorizontalAlignment(HAlign_Fill);
    Panel->SetVerticalAlignment(VAlign_Fill);
    return Panel;
}

void AddSectionTitle(UWidgetTree* Tree, UVerticalBox* Parent, const FString& Title)
{
    UBorder* Bar = MakePanel(
        Tree,
        FName(*(Title.Replace(TEXT(" "), TEXT("")) + TEXT("TitleBar"))),
        FLinearColor(0.20f, 0.36f, 0.40f, 0.94f),
        FMargin(7.0f, 1.0f));
    Bar->SetContent(MakeText(
        Tree,
        FName(*(Title.Replace(TEXT(" "), TEXT("")) + TEXT("Title"))),
        Title,
        12,
        Primary));
    AddVertical(Parent, Bar, FMargin(0.0f, 3.0f, 0.0f, 0.0f));
}

UBorder* AddStatCell(
    UWidgetTree* Tree,
    UHorizontalBox* Parent,
    const FString& Prefix,
    const FString& Label,
    const FString& Value,
    const float Fill = 1.0f)
{
    UBorder* Cell = MakePanel(
        Tree,
        FName(*(Prefix + TEXT("Cell"))),
        SectionBackground,
        FMargin(6.0f, 4.0f));
    UVerticalBox* Stack = MakeWidget<UVerticalBox>(Tree, FName(*(Prefix + TEXT("Stack"))));
    AddVertical(Stack, MakeText(
        Tree,
        FName(*(Prefix + TEXT("Label"))),
        Label,
        10,
        Secondary,
        false,
        ETextJustify::Center));
    AddVertical(Stack, MakeText(
        Tree,
        FName(*(Prefix + TEXT("Text"))),
        Value,
        15,
        Primary,
        true,
        ETextJustify::Center));
    Cell->SetContent(Stack);
    AddHorizontal(Parent, Cell, FMargin(2.0f, 0.0f), Fill);
    return Cell;
}

UHorizontalBox* AddTextRow(
    UWidgetTree* Tree,
    UVerticalBox* Parent,
    const FString& Prefix,
    const FString& LeftValue,
    const FString& RightValue,
    const bool bIcon)
{
    UHorizontalBox* Row = MakeWidget<UHorizontalBox>(
        Tree, FName(*(Prefix + TEXT("Row"))), true);
    if (bIcon)
    {
        UOverlay* IconStack = MakeWidget<UOverlay>(
            Tree, FName(*(Prefix + TEXT("IconStack"))));
        UImage* Icon = MakeWidget<UImage>(
            Tree, FName(*(Prefix + TEXT("Icon"))), true);
        Icon->SetColorAndOpacity(FLinearColor::White);
        UOverlaySlot* ImageSlot = IconStack->AddChildToOverlay(Icon);
        ImageSlot->SetHorizontalAlignment(HAlign_Fill);
        ImageSlot->SetVerticalAlignment(VAlign_Fill);
        UTextBlock* Marker = MakeText(
            Tree,
            FName(*(Prefix + TEXT("MarkerText"))),
            TEXT("◆"),
            11,
            Accent,
            true,
            ETextJustify::Center);
        Marker->SetVisibility(ESlateVisibility::Collapsed);
        UOverlaySlot* MarkerSlot = IconStack->AddChildToOverlay(Marker);
        MarkerSlot->SetHorizontalAlignment(HAlign_Center);
        MarkerSlot->SetVerticalAlignment(VAlign_Center);
        AddHorizontal(
            Row,
            FixedBox(
                Tree,
                FName(*(Prefix + TEXT("IconBox"))),
                IconStack,
                20.0f,
                20.0f,
                true),
            FMargin(1.0f, 1.0f, 7.0f, 1.0f));
    }
    AddHorizontal(Row, MakeText(
        Tree,
        FName(*(Prefix + TEXT("NameText"))),
        LeftValue,
        13,
        Primary,
        true), FMargin(0.0f, 2.0f), 1.0f);
    AddHorizontal(Row, MakeText(
        Tree,
        FName(*(Prefix + TEXT("ValueText"))),
        RightValue,
        12,
        Secondary,
        true,
        ETextJustify::Right), FMargin(7.0f, 2.0f), 0.0f, HAlign_Right);
    AddVertical(Parent, Row, FMargin(7.0f, 0.0f));
    return Row;
}

UWidgetBlueprint* CreateWidgetBlueprint(IAssetTools& AssetTools)
{
    UWidgetBlueprintFactory* Factory = NewObject<UWidgetBlueprintFactory>();
    Factory->ParentClass = UUserWidget::StaticClass();
    UWidgetBlueprint* Blueprint = Cast<UWidgetBlueprint>(AssetTools.CreateAsset(
        TEXT("WBP_PalLensCard"),
        AssetPath,
        UWidgetBlueprint::StaticClass(),
        Factory));
    if (Blueprint == nullptr)
    {
        return nullptr;
    }

    UWidgetTree* Tree = Blueprint->WidgetTree;
    UCanvasPanel* Root = MakeWidget<UCanvasPanel>(
        Tree, TEXT("RootCanvas"), true);
    Root->SetVisibility(ESlateVisibility::HitTestInvisible);
    Tree->RootWidget = Root;

    USizeBox* CardContainer = FixedBox(
        Tree, TEXT("CardContainer"), nullptr, 410.0f, 118.0f, true);
    UCanvasPanelSlot* CardSlot = Root->AddChildToCanvas(CardContainer);
    CardSlot->SetAnchors(FAnchors(0.0f, 0.0f));
    CardSlot->SetAlignment(FVector2D(0.0f, 0.0f));
    CardSlot->SetPosition(FVector2D(30.0f, 90.0f));
    CardSlot->SetSize(FVector2D(410.0f, 118.0f));
    CardSlot->SetAutoSize(false);

    UBorder* CardBackground = MakePanel(
        Tree, TEXT("CardBackground"), Background, FMargin(9.0f, 7.0f), true);
    CardContainer->SetContent(CardBackground);

    UVerticalBox* CardContent = MakeWidget<UVerticalBox>(
        Tree, TEXT("CardContent"), true);
    CardBackground->SetContent(CardContent);

    UHorizontalBox* HeaderRow = MakeWidget<UHorizontalBox>(
        Tree, TEXT("HeaderRow"));
    AddHorizontal(HeaderRow, MakeText(
        Tree, TEXT("HeaderText"), TEXT("PAL LENS"), 14, Accent),
        FMargin(0.0f), 1.0f);
    AddHorizontal(HeaderRow, MakeText(
        Tree, TEXT("StatusText"), TEXT("UMG READY"), 10, Positive, true,
        ETextJustify::Right), FMargin(8.0f, 2.0f, 0.0f, 0.0f),
        0.0f, HAlign_Right);
    AddVertical(CardContent, HeaderRow);

    UBorder* AccentLine = MakePanel(
        Tree, TEXT("AccentLine"), Accent, FMargin(0.0f));
    AddVertical(CardContent,
        FixedBox(Tree, TEXT("AccentLineBox"), AccentLine, 0.0f, 2.0f),
        FMargin(0.0f, 3.0f, 0.0f, 5.0f));

    UHorizontalBox* BodyRow = MakeWidget<UHorizontalBox>(
        Tree, TEXT("BodyRow"));
    UBorder* PortraitPlaceholder = MakePanel(
        Tree,
        TEXT("PortraitPlaceholder"),
        FLinearColor(0.08f, 0.12f, 0.15f, 1.0f),
        FMargin(0.0f),
        true);
    PortraitPlaceholder->SetContent(MakeText(
        Tree, TEXT("PortraitPlaceholderText"), TEXT("PL"), 13, Secondary,
        false, ETextJustify::Center));
    AddHorizontal(BodyRow,
        FixedBox(Tree, TEXT("PortraitBox"), PortraitPlaceholder,
            52.0f, 52.0f, true),
        FMargin(0.0f, 0.0f, 10.0f, 0.0f));

    UVerticalBox* IdentityStack = MakeWidget<UVerticalBox>(
        Tree, TEXT("IdentityStack"));
    AddVertical(IdentityStack, MakeText(
        Tree, TEXT("NameText"), TEXT("Waiting for Pal target"),
        17, Primary, true));

    UHorizontalBox* MetaRow = MakeWidget<UHorizontalBox>(
        Tree, TEXT("MetaRow"), true);
    AddHorizontal(MetaRow, MakeText(
        Tree, TEXT("LevelLabelText"), TEXT("LV"), 9, Secondary),
        FMargin(0.0f, 2.0f, 5.0f, 0.0f));
    AddHorizontal(MetaRow, MakeText(
        Tree, TEXT("LevelText"), TEXT(""), 11, Accent, true),
        FMargin(0.0f, 1.0f, 12.0f, 0.0f));
    AddHorizontal(MetaRow, MakeText(
        Tree, TEXT("GenderText"), TEXT(""), 11, Secondary, true),
        FMargin(0.0f, 1.0f, 0.0f, 0.0f));
    MetaRow->SetVisibility(ESlateVisibility::Collapsed);
    AddVertical(IdentityStack, MetaRow);

    UVerticalBox* HealthPanel = MakeWidget<UVerticalBox>(
        Tree, TEXT("HealthPanel"), true);
    UHorizontalBox* HealthTextRow = MakeWidget<UHorizontalBox>(
        Tree, TEXT("HealthTextRow"));
    AddHorizontal(HealthTextRow, MakeText(
        Tree, TEXT("HealthLabelText"), TEXT("HP"), 9, Secondary),
        FMargin(0.0f, 2.0f, 6.0f, 0.0f));
    AddHorizontal(HealthTextRow, MakeText(
        Tree, TEXT("CurrentHPText"), TEXT(""), 10, Primary, true),
        FMargin(0.0f, 1.0f));
    AddHorizontal(HealthTextRow, MakeText(
        Tree, TEXT("HealthSeparatorText"), TEXT(" / "), 10, Secondary),
        FMargin(0.0f, 1.0f));
    AddHorizontal(HealthTextRow, MakeText(
        Tree, TEXT("MaximumHPText"), TEXT(""), 10, Secondary, true),
        FMargin(0.0f, 1.0f));
    AddVertical(HealthPanel, HealthTextRow);
    UProgressBar* HealthBar = MakeWidget<UProgressBar>(
        Tree, TEXT("HealthBar"), true);
    HealthBar->SetPercent(0.0f);
    HealthBar->SetFillColorAndOpacity(Positive);
    AddVertical(HealthPanel,
        FixedBox(Tree, TEXT("HealthBarBox"), HealthBar, 0.0f, 6.0f),
        FMargin(0.0f, 2.0f, 0.0f, 0.0f));
    HealthPanel->SetVisibility(ESlateVisibility::Collapsed);
    AddVertical(IdentityStack, HealthPanel, FMargin(0.0f, 2.0f, 0.0f, 0.0f));

    AddHorizontal(BodyRow, IdentityStack, FMargin(0.0f), 1.0f);
    AddVertical(CardContent, BodyRow);

    FKismetEditorUtilities::CompileBlueprint(Blueprint);
    if (Blueprint->Status == BS_Error || Blueprint->GeneratedClass == nullptr
        || !AddWidgetBridgeFunctions(Blueprint))
    {
        return nullptr;
    }
    FKismetEditorUtilities::CompileBlueprint(Blueprint);
    if (Blueprint->Status == BS_Error || Blueprint->GeneratedClass == nullptr)
    {
        return nullptr;
    }
    if (FEnumProperty* TickProperty = FindFProperty<FEnumProperty>(
            Blueprint->GeneratedClass, TEXT("TickFrequency")))
    {
        void* ValueAddress = TickProperty->ContainerPtrToValuePtr<void>(
            Blueprint->GeneratedClass->GetDefaultObject());
        TickProperty->GetUnderlyingProperty()->SetIntPropertyValue(
            ValueAddress, static_cast<int64>(EWidgetTickFrequency::Never));
    }
    Blueprint->MarkPackageDirty();
    return Blueprint;
}

template <typename NodeType, typename ConfigureType>
NodeType* SpawnNode(
    UEdGraph* Graph,
    const int32 X,
    const int32 Y,
    ConfigureType Configure)
{
    FGraphNodeCreator<NodeType> Creator(*Graph);
    NodeType* Node = Creator.CreateNode();
    Node->NodePosX = X;
    Node->NodePosY = Y;
    Configure(Node);
    Creator.Finalize();
    return Node;
}

template <typename NodeType>
NodeType* SpawnNode(UEdGraph* Graph, const int32 X, const int32 Y)
{
    return SpawnNode<NodeType>(Graph, X, Y, [](NodeType*) {});
}

UK2Node_FunctionEntry* CreateFunctionGraph(
    UBlueprint* Blueprint,
    const FName FunctionName,
    UEdGraph*& OutGraph)
{
    OutGraph = FBlueprintEditorUtils::CreateNewGraph(
        Blueprint,
        FunctionName,
        UEdGraph::StaticClass(),
        UEdGraphSchema_K2::StaticClass());
    FBlueprintEditorUtils::AddFunctionGraph<UClass>(
        Blueprint,
        OutGraph,
        true,
        nullptr);
    TArray<UK2Node_FunctionEntry*> Entries;
    OutGraph->GetNodesOfClass(Entries);
    if (Entries.Num() != 1)
    {
        return nullptr;
    }
    Entries[0]->AddExtraFlags(FUNC_BlueprintCallable | FUNC_Public);
    return Entries[0];
}

UK2Node_CallFunction* SpawnFunctionCall(
    UEdGraph* Graph,
    UFunction* Function,
    const int32 X,
    const int32 Y)
{
    if (Function == nullptr)
    {
        return nullptr;
    }
    return SpawnNode<UK2Node_CallFunction>(Graph, X, Y,
        [Function](UK2Node_CallFunction* Node)
        {
            Node->SetFromFunction(Function);
        });
}

UK2Node_CallFunction* SpawnSelfFunctionCall(
    UEdGraph* Graph,
    const FName FunctionName,
    const int32 X,
    const int32 Y)
{
    return SpawnNode<UK2Node_CallFunction>(Graph, X, Y,
        [FunctionName](UK2Node_CallFunction* Node)
        {
            Node->FunctionReference.SetSelfMember(FunctionName);
        });
}

UK2Node_VariableGet* SpawnVariableGet(
    UEdGraph* Graph,
    const FName VariableName,
    const int32 X,
    const int32 Y)
{
    return SpawnNode<UK2Node_VariableGet>(Graph, X, Y,
        [VariableName](UK2Node_VariableGet* Node)
        {
            Node->VariableReference.SetSelfMember(VariableName);
        });
}

UK2Node_VariableSet* SpawnVariableSet(
    UEdGraph* Graph,
    const FName VariableName,
    const int32 X,
    const int32 Y)
{
    return SpawnNode<UK2Node_VariableSet>(Graph, X, Y,
        [VariableName](UK2Node_VariableSet* Node)
        {
            Node->VariableReference.SetSelfMember(VariableName);
        });
}

bool Connect(
    UEdGraph* Graph,
    UEdGraphNode* Source,
    const FName SourcePin,
    UEdGraphNode* Target,
    const FName TargetPin)
{
    if (Graph == nullptr || Source == nullptr || Target == nullptr)
    {
        return false;
    }
    UEdGraphPin* Output = Source->FindPin(SourcePin);
    UEdGraphPin* Input = Target->FindPin(TargetPin);
    const bool bConnected = Output != nullptr && Input != nullptr
        && Graph->GetSchema()->TryCreateConnection(Output, Input);
    if (!bConnected)
    {
        UE_LOG(
            LogTemp,
            Error,
            TEXT("Pal Lens graph connection failed: %s.%s -> %s.%s (output=%d input=%d)"),
            *Source->GetName(),
            *SourcePin.ToString(),
            *Target->GetName(),
            *TargetPin.ToString(),
            Output != nullptr,
            Input != nullptr);
    }
    return bConnected;
}

bool AddWidgetBridgeFunctions(UWidgetBlueprint* Blueprint)
{
    if (Blueprint == nullptr)
    {
        return false;
    }

    const FEdGraphPinType StringType(
        UEdGraphSchema_K2::PC_String, NAME_None, nullptr,
        EPinContainerType::None, false, FEdGraphTerminalType());
    const FEdGraphPinType IntType(
        UEdGraphSchema_K2::PC_Int, NAME_None, nullptr,
        EPinContainerType::None, false, FEdGraphTerminalType());
    const FEdGraphPinType RealType(
        UEdGraphSchema_K2::PC_Real, UEdGraphSchema_K2::PC_Double, nullptr,
        EPinContainerType::None, false, FEdGraphTerminalType());

    bool bValid = true;

    UEdGraph* IdentityGraph = nullptr;
    UK2Node_FunctionEntry* IdentityEntry = CreateFunctionGraph(
        Blueprint, TEXT("SetPalLensIdentity"), IdentityGraph);
    if (IdentityEntry == nullptr)
    {
        return false;
    }
    IdentityEntry->CreateUserDefinedPin(TEXT("PalName"), StringType, EGPD_Output, false);
    IdentityEntry->CreateUserDefinedPin(TEXT("PalLevel"), IntType, EGPD_Output, false);
    IdentityEntry->CreateUserDefinedPin(TEXT("GenderText"), StringType, EGPD_Output, false);

    UK2Node_CallFunction* NameToText = SpawnFunctionCall(
        IdentityGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_StringToText")),
        260, -180);
    UK2Node_CallFunction* LevelToText = SpawnFunctionCall(
        IdentityGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_IntToText")),
        260, 20);
    UK2Node_CallFunction* GenderToText = SpawnFunctionCall(
        IdentityGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_StringToText")),
        260, 220);
    UK2Node_VariableGet* NameWidget = SpawnVariableGet(
        IdentityGraph, TEXT("NameText"), 520, -180);
    UK2Node_VariableGet* LevelWidget = SpawnVariableGet(
        IdentityGraph, TEXT("LevelText"), 780, 20);
    UK2Node_VariableGet* GenderWidget = SpawnVariableGet(
        IdentityGraph, TEXT("GenderText"), 1040, 220);
    UK2Node_VariableGet* MetaWidget = SpawnVariableGet(
        IdentityGraph, TEXT("MetaRow"), 1260, 350);
    UK2Node_CallFunction* SetName = SpawnFunctionCall(
        IdentityGraph,
        UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        520, -40);
    UK2Node_CallFunction* SetLevel = SpawnFunctionCall(
        IdentityGraph,
        UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        780, -40);
    UK2Node_CallFunction* SetGender = SpawnFunctionCall(
        IdentityGraph,
        UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        1040, -40);
    UK2Node_CallFunction* ShowMeta = SpawnFunctionCall(
        IdentityGraph,
        UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
        1300, -40);
    if (NameToText == nullptr || LevelToText == nullptr || GenderToText == nullptr
        || SetName == nullptr || SetLevel == nullptr || SetGender == nullptr
        || ShowMeta == nullptr)
    {
        return false;
    }
    LevelToText->FindPin(TEXT("bUseGrouping"))->DefaultValue = TEXT("false");
    ShowMeta->FindPin(TEXT("InVisibility"))->DefaultValue = TEXT("Visible");
    bValid &= Connect(IdentityGraph, IdentityEntry, UEdGraphSchema_K2::PN_Then,
        SetName, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(IdentityGraph, IdentityEntry, TEXT("PalName"),
        NameToText, TEXT("InString"));
    bValid &= Connect(IdentityGraph, NameToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetName, TEXT("InText"));
    bValid &= Connect(IdentityGraph, NameWidget, TEXT("NameText"),
        SetName, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(IdentityGraph, SetName, UEdGraphSchema_K2::PN_Then,
        SetLevel, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(IdentityGraph, IdentityEntry, TEXT("PalLevel"),
        LevelToText, TEXT("Value"));
    bValid &= Connect(IdentityGraph, LevelToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetLevel, TEXT("InText"));
    bValid &= Connect(IdentityGraph, LevelWidget, TEXT("LevelText"),
        SetLevel, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(IdentityGraph, SetLevel, UEdGraphSchema_K2::PN_Then,
        SetGender, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(IdentityGraph, IdentityEntry, TEXT("GenderText"),
        GenderToText, TEXT("InString"));
    bValid &= Connect(IdentityGraph, GenderToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetGender, TEXT("InText"));
    bValid &= Connect(IdentityGraph, GenderWidget, TEXT("GenderText"),
        SetGender, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(IdentityGraph, SetGender, UEdGraphSchema_K2::PN_Then,
        ShowMeta, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(IdentityGraph, MetaWidget, TEXT("MetaRow"),
        ShowMeta, UEdGraphSchema_K2::PN_Self);

    UEdGraph* HealthGraph = nullptr;
    UK2Node_FunctionEntry* HealthEntry = CreateFunctionGraph(
        Blueprint, TEXT("SetPalLensHealth"), HealthGraph);
    if (HealthEntry == nullptr)
    {
        return false;
    }
    HealthEntry->CreateUserDefinedPin(TEXT("CurrentHP"), RealType, EGPD_Output, false);
    HealthEntry->CreateUserDefinedPin(TEXT("MaximumHP"), RealType, EGPD_Output, false);
    UK2Node_CallFunction* RoundCurrent = SpawnFunctionCall(
        HealthGraph,
        UKismetMathLibrary::StaticClass()->FindFunctionByName(TEXT("Round")),
        250, -240);
    UK2Node_CallFunction* RoundMaximum = SpawnFunctionCall(
        HealthGraph,
        UKismetMathLibrary::StaticClass()->FindFunctionByName(TEXT("Round")),
        250, -80);
    UK2Node_CallFunction* CurrentToText = SpawnFunctionCall(
        HealthGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_IntToText")),
        480, -240);
    UK2Node_CallFunction* MaximumToText = SpawnFunctionCall(
        HealthGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_IntToText")),
        480, -80);
    UK2Node_CallFunction* DivideHealth = SpawnFunctionCall(
        HealthGraph,
        UKismetMathLibrary::StaticClass()->FindFunctionByName(TEXT("SafeDivide")),
        480, 160);
    UK2Node_CallFunction* ClampHealth = SpawnFunctionCall(
        HealthGraph,
        UKismetMathLibrary::StaticClass()->FindFunctionByName(TEXT("FClamp")),
        700, 160);
    UK2Node_VariableGet* CurrentWidget = SpawnVariableGet(
        HealthGraph, TEXT("CurrentHPText"), 700, -300);
    UK2Node_VariableGet* MaximumWidget = SpawnVariableGet(
        HealthGraph, TEXT("MaximumHPText"), 960, -160);
    UK2Node_VariableGet* HealthBarWidget = SpawnVariableGet(
        HealthGraph, TEXT("HealthBar"), 1200, 80);
    UK2Node_VariableGet* HealthPanelWidget = SpawnVariableGet(
        HealthGraph, TEXT("HealthPanel"), 1430, 220);
    UK2Node_CallFunction* SetCurrent = SpawnFunctionCall(
        HealthGraph,
        UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        700, -60);
    UK2Node_CallFunction* SetMaximum = SpawnFunctionCall(
        HealthGraph,
        UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        960, -60);
    UK2Node_CallFunction* SetPercent = SpawnFunctionCall(
        HealthGraph,
        UProgressBar::StaticClass()->FindFunctionByName(TEXT("SetPercent")),
        1200, -60);
    UK2Node_CallFunction* ShowHealth = SpawnFunctionCall(
        HealthGraph,
        UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
        1470, -60);
    if (RoundCurrent == nullptr || RoundMaximum == nullptr
        || CurrentToText == nullptr || MaximumToText == nullptr
        || DivideHealth == nullptr || ClampHealth == nullptr
        || SetCurrent == nullptr || SetMaximum == nullptr || SetPercent == nullptr
        || ShowHealth == nullptr)
    {
        return false;
    }
    CurrentToText->FindPin(TEXT("bUseGrouping"))->DefaultValue = TEXT("false");
    MaximumToText->FindPin(TEXT("bUseGrouping"))->DefaultValue = TEXT("false");
    ClampHealth->FindPin(TEXT("Min"))->DefaultValue = TEXT("0.0");
    ClampHealth->FindPin(TEXT("Max"))->DefaultValue = TEXT("1.0");
    ShowHealth->FindPin(TEXT("InVisibility"))->DefaultValue = TEXT("Visible");
    bValid &= Connect(HealthGraph, HealthEntry, UEdGraphSchema_K2::PN_Then,
        SetCurrent, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(HealthGraph, HealthEntry, TEXT("CurrentHP"),
        RoundCurrent, TEXT("A"));
    bValid &= Connect(HealthGraph, RoundCurrent, UEdGraphSchema_K2::PN_ReturnValue,
        CurrentToText, TEXT("Value"));
    bValid &= Connect(HealthGraph, CurrentToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetCurrent, TEXT("InText"));
    bValid &= Connect(HealthGraph, CurrentWidget, TEXT("CurrentHPText"),
        SetCurrent, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(HealthGraph, SetCurrent, UEdGraphSchema_K2::PN_Then,
        SetMaximum, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(HealthGraph, HealthEntry, TEXT("MaximumHP"),
        RoundMaximum, TEXT("A"));
    bValid &= Connect(HealthGraph, RoundMaximum, UEdGraphSchema_K2::PN_ReturnValue,
        MaximumToText, TEXT("Value"));
    bValid &= Connect(HealthGraph, MaximumToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetMaximum, TEXT("InText"));
    bValid &= Connect(HealthGraph, MaximumWidget, TEXT("MaximumHPText"),
        SetMaximum, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(HealthGraph, SetMaximum, UEdGraphSchema_K2::PN_Then,
        SetPercent, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(HealthGraph, HealthEntry, TEXT("CurrentHP"),
        DivideHealth, TEXT("A"));
    bValid &= Connect(HealthGraph, HealthEntry, TEXT("MaximumHP"),
        DivideHealth, TEXT("B"));
    bValid &= Connect(HealthGraph, DivideHealth, UEdGraphSchema_K2::PN_ReturnValue,
        ClampHealth, TEXT("Value"));
    bValid &= Connect(HealthGraph, ClampHealth, UEdGraphSchema_K2::PN_ReturnValue,
        SetPercent, TEXT("InPercent"));
    bValid &= Connect(HealthGraph, HealthBarWidget, TEXT("HealthBar"),
        SetPercent, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(HealthGraph, SetPercent, UEdGraphSchema_K2::PN_Then,
        ShowHealth, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(HealthGraph, HealthPanelWidget, TEXT("HealthPanel"),
        ShowHealth, UEdGraphSchema_K2::PN_Self);

    UEdGraph* WaitingGraph = nullptr;
    UK2Node_FunctionEntry* WaitingEntry = CreateFunctionGraph(
        Blueprint, TEXT("SetPalLensWaitingState"), WaitingGraph);
    if (WaitingEntry == nullptr)
    {
        return false;
    }
    UK2Node_CallFunction* WaitingToText = SpawnFunctionCall(
        WaitingGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_StringToText")),
        230, -220);
    UK2Node_CallFunction* EmptyLevelText = SpawnFunctionCall(
        WaitingGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_StringToText")),
        230, -80);
    UK2Node_CallFunction* EmptyGenderText = SpawnFunctionCall(
        WaitingGraph,
        UKismetTextLibrary::StaticClass()->FindFunctionByName(TEXT("Conv_StringToText")),
        230, 60);
    WaitingToText->FindPin(TEXT("InString"))->DefaultValue =
        TEXT("Waiting for Pal target");
    EmptyLevelText->FindPin(TEXT("InString"))->DefaultValue = TEXT("");
    EmptyGenderText->FindPin(TEXT("InString"))->DefaultValue = TEXT("");
    UK2Node_VariableGet* WaitingNameWidget = SpawnVariableGet(
        WaitingGraph, TEXT("NameText"), 470, -280);
    UK2Node_VariableGet* WaitingLevelWidget = SpawnVariableGet(
        WaitingGraph, TEXT("LevelText"), 700, -140);
    UK2Node_VariableGet* WaitingGenderWidget = SpawnVariableGet(
        WaitingGraph, TEXT("GenderText"), 930, 0);
    UK2Node_VariableGet* WaitingMetaWidget = SpawnVariableGet(
        WaitingGraph, TEXT("MetaRow"), 1160, 100);
    UK2Node_VariableGet* WaitingHealthWidget = SpawnVariableGet(
        WaitingGraph, TEXT("HealthPanel"), 1390, 180);
    UK2Node_CallFunction* SetWaitingName = SpawnFunctionCall(
        WaitingGraph, UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        470, -40);
    UK2Node_CallFunction* ClearWaitingLevel = SpawnFunctionCall(
        WaitingGraph, UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        700, -40);
    UK2Node_CallFunction* ClearWaitingGender = SpawnFunctionCall(
        WaitingGraph, UTextBlock::StaticClass()->FindFunctionByName(TEXT("SetText")),
        930, -40);
    UK2Node_CallFunction* HideWaitingMeta = SpawnFunctionCall(
        WaitingGraph, UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
        1160, -40);
    UK2Node_CallFunction* HideWaitingHealth = SpawnFunctionCall(
        WaitingGraph, UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
        1390, -40);
    if (SetWaitingName == nullptr || ClearWaitingLevel == nullptr
        || ClearWaitingGender == nullptr || HideWaitingMeta == nullptr
        || HideWaitingHealth == nullptr)
    {
        return false;
    }
    HideWaitingMeta->FindPin(TEXT("InVisibility"))->DefaultValue = TEXT("Collapsed");
    HideWaitingHealth->FindPin(TEXT("InVisibility"))->DefaultValue = TEXT("Collapsed");
    bValid &= Connect(WaitingGraph, WaitingEntry, UEdGraphSchema_K2::PN_Then,
        SetWaitingName, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(WaitingGraph, WaitingToText, UEdGraphSchema_K2::PN_ReturnValue,
        SetWaitingName, TEXT("InText"));
    bValid &= Connect(WaitingGraph, WaitingNameWidget, TEXT("NameText"),
        SetWaitingName, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(WaitingGraph, SetWaitingName, UEdGraphSchema_K2::PN_Then,
        ClearWaitingLevel, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(WaitingGraph, EmptyLevelText, UEdGraphSchema_K2::PN_ReturnValue,
        ClearWaitingLevel, TEXT("InText"));
    bValid &= Connect(WaitingGraph, WaitingLevelWidget, TEXT("LevelText"),
        ClearWaitingLevel, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(WaitingGraph, ClearWaitingLevel, UEdGraphSchema_K2::PN_Then,
        ClearWaitingGender, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(WaitingGraph, EmptyGenderText, UEdGraphSchema_K2::PN_ReturnValue,
        ClearWaitingGender, TEXT("InText"));
    bValid &= Connect(WaitingGraph, WaitingGenderWidget, TEXT("GenderText"),
        ClearWaitingGender, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(WaitingGraph, ClearWaitingGender, UEdGraphSchema_K2::PN_Then,
        HideWaitingMeta, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(WaitingGraph, WaitingMetaWidget, TEXT("MetaRow"),
        HideWaitingMeta, UEdGraphSchema_K2::PN_Self);
    bValid &= Connect(WaitingGraph, HideWaitingMeta, UEdGraphSchema_K2::PN_Then,
        HideWaitingHealth, UEdGraphSchema_K2::PN_Execute);
    bValid &= Connect(WaitingGraph, WaitingHealthWidget, TEXT("HealthPanel"),
        HideWaitingHealth, UEdGraphSchema_K2::PN_Self);

    const auto AddSelfVisibilityFunction = [&Blueprint, &bValid](
        const FName FunctionName, const TCHAR* Visibility)
    {
        UEdGraph* Graph = nullptr;
        UK2Node_FunctionEntry* Entry = CreateFunctionGraph(
            Blueprint, FunctionName, Graph);
        UK2Node_Self* Self = Entry != nullptr
            ? SpawnNode<UK2Node_Self>(Graph, 220, 120) : nullptr;
        UK2Node_CallFunction* SetVisibility = Entry != nullptr
            ? SpawnFunctionCall(
                Graph,
                UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
                450, 0)
            : nullptr;
        if (Entry == nullptr || Self == nullptr || SetVisibility == nullptr)
        {
            bValid = false;
            return;
        }
        SetVisibility->FindPin(TEXT("InVisibility"))->DefaultValue = Visibility;
        bValid &= Connect(Graph, Entry, UEdGraphSchema_K2::PN_Then,
            SetVisibility, UEdGraphSchema_K2::PN_Execute);
        bValid &= Connect(Graph, Self, UEdGraphSchema_K2::PN_Self,
            SetVisibility, UEdGraphSchema_K2::PN_Self);
    };
    AddSelfVisibilityFunction(TEXT("SetPalLensVisible"), TEXT("HitTestInvisible"));
    AddSelfVisibilityFunction(TEXT("SetPalLensHidden"), TEXT("Hidden"));

    return bValid;
}

UEdGraph* FindEventGraph(UBlueprint* Blueprint)
{
    if (Blueprint->UbergraphPages.Num() > 0)
    {
        return Blueprint->UbergraphPages[0];
    }
    UEdGraph* Graph = FBlueprintEditorUtils::CreateNewGraph(
        Blueprint,
        UEdGraphSchema_K2::GN_EventGraph,
        UEdGraph::StaticClass(),
        UEdGraphSchema_K2::StaticClass());
    Blueprint->UbergraphPages.Add(Graph);
    return Graph;
}

bool AddLifecycleEvent(
    UBlueprint* Blueprint,
    UEdGraph* EventGraph,
    const FName EventName,
    const FName CalledFunction,
    const int32 Y)
{
    if (AActor::StaticClass()->FindFunctionByName(EventName) == nullptr)
    {
        return false;
    }
    UK2Node_Event* Event = SpawnNode<UK2Node_Event>(EventGraph, 0, Y,
        [EventName](UK2Node_Event* Node)
        {
            Node->EventReference.SetExternalMember(EventName, AActor::StaticClass());
            Node->bOverrideFunction = true;
        });
    UFunction* Function = Blueprint != nullptr && Blueprint->GeneratedClass != nullptr
        ? Blueprint->GeneratedClass->FindFunctionByName(CalledFunction)
        : nullptr;
    UK2Node_CallFunction* Call = SpawnFunctionCall(
        EventGraph, Function, 300, Y);
    return Connect(
        EventGraph,
        Event,
        UEdGraphSchema_K2::PN_Then,
        Call,
        UEdGraphSchema_K2::PN_Execute);
}

UBlueprint* CreateModActor(IAssetTools& AssetTools, UWidgetBlueprint* WidgetBlueprint)
{
    UBlueprintFactory* Factory = NewObject<UBlueprintFactory>();
    Factory->ParentClass = AActor::StaticClass();
    UBlueprint* Blueprint = Cast<UBlueprint>(AssetTools.CreateAsset(
        TEXT("ModActor"),
        AssetPath,
        UBlueprint::StaticClass(),
        Factory));
    if (Blueprint == nullptr || WidgetBlueprint == nullptr
        || WidgetBlueprint->GeneratedClass == nullptr)
    {
        return nullptr;
    }

    const FName WidgetClassVariable(TEXT("PalLensWidgetClass"));
    const FName WidgetInstanceVariable(TEXT("PalLensWidgetInstance"));
    const FName GameplayActiveVariable(TEXT("PalLensGameplayActive"));
    const FEdGraphPinType WidgetClassType(
        UEdGraphSchema_K2::PC_Class,
        NAME_None,
        UUserWidget::StaticClass(),
        EPinContainerType::None,
        false,
        FEdGraphTerminalType());
    const FEdGraphPinType WidgetObjectType(
        UEdGraphSchema_K2::PC_Object,
        NAME_None,
        UUserWidget::StaticClass(),
        EPinContainerType::None,
        false,
        FEdGraphTerminalType());
    const FEdGraphPinType BoolType(
        UEdGraphSchema_K2::PC_Boolean,
        NAME_None,
        nullptr,
        EPinContainerType::None,
        false,
        FEdGraphTerminalType());
    if (!FBlueprintEditorUtils::AddMemberVariable(
            Blueprint, WidgetClassVariable, WidgetClassType)
        || !FBlueprintEditorUtils::AddMemberVariable(
            Blueprint, WidgetInstanceVariable, WidgetObjectType)
        || !FBlueprintEditorUtils::AddMemberVariable(
            Blueprint, GameplayActiveVariable, BoolType))
    {
        return nullptr;
    }

    UClass* GameplayHUDClass = APalHUDInGame::StaticClass();

    bool bGraphValid = true;
    UEdGraph* CreateGraph = nullptr;
    UK2Node_FunctionEntry* CreateEntry = CreateFunctionGraph(
        Blueprint, TEXT("CreatePalLensWidget"), CreateGraph);
    if (CreateEntry == nullptr)
    {
        return nullptr;
    }
    UK2Node_VariableGet* ExistingWidget = SpawnVariableGet(
        CreateGraph, WidgetInstanceVariable, 220, -180);
    UK2Node_CallFunction* DedicatedServer = SpawnFunctionCall(
        CreateGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(
            TEXT("IsDedicatedServer")),
        220,
        -360);
    UK2Node_IfThenElse* DedicatedBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 450, -300);
    UK2Node_CallFunction* ExistingValid = SpawnFunctionCall(
        CreateGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
        450,
        -180);
    UK2Node_IfThenElse* ExistingBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 680, 0);
    UK2Node_CallFunction* GetController = SpawnFunctionCall(
        CreateGraph,
        UGameplayStatics::StaticClass()->FindFunctionByName(TEXT("GetPlayerController")),
        450,
        180);
    UK2Node_CallFunction* ControllerValid = SpawnFunctionCall(
        CreateGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
        680,
        180);
    UK2Node_IfThenElse* ControllerBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 920, 80);
    UK2Node_CallFunction* LocalController = SpawnFunctionCall(
        CreateGraph,
        AController::StaticClass()->FindFunctionByName(TEXT("IsLocalPlayerController")),
        920,
        300);
    UK2Node_IfThenElse* LocalBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 1160, 180);
    UK2Node_CallFunction* GetPawn = SpawnFunctionCall(
        CreateGraph,
        UGameplayStatics::StaticClass()->FindFunctionByName(TEXT("GetPlayerPawn")),
        920,
        500);
    UK2Node_CallFunction* PawnValid = SpawnFunctionCall(
        CreateGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
        1160,
        500);
    UK2Node_IfThenElse* PawnBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 1400, 300);
    UK2Node_CallFunction* GetHUD = SpawnFunctionCall(
        CreateGraph,
        APlayerController::StaticClass()->FindFunctionByName(TEXT("GetHUD")),
        1400,
        520);
    UK2Node_CallFunction* HUDValid = SpawnFunctionCall(
        CreateGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
        1640,
        520);
    UK2Node_IfThenElse* HUDBranch = SpawnNode<UK2Node_IfThenElse>(
        CreateGraph, 1660, 300);
    UK2Node_DynamicCast* GameplayHUDCast = SpawnNode<UK2Node_DynamicCast>(
        CreateGraph, 1900, 300,
        [GameplayHUDClass](UK2Node_DynamicCast* Node)
        {
            Node->TargetType = GameplayHUDClass;
            Node->SetPurity(false);
        });
    UK2Node_VariableSet* SetGameplayActive = SpawnVariableSet(
        CreateGraph, GameplayActiveVariable, 2140, 300);
    UK2Node_CallFunction* CreateWidget = SpawnFunctionCall(
        CreateGraph,
        UWidgetBlueprintLibrary::StaticClass()->FindFunctionByName(TEXT("Create")),
        2380,
        300);
    UK2Node_VariableSet* SetWidget = SpawnVariableSet(
        CreateGraph, WidgetInstanceVariable, 2640, 300);
    UK2Node_CallFunction* AddToViewport = SpawnFunctionCall(
        CreateGraph,
        UUserWidget::StaticClass()->FindFunctionByName(TEXT("AddToViewport")),
        2900,
        300);
    if (DedicatedServer == nullptr || ExistingValid == nullptr
        || GetController == nullptr
        || ControllerValid == nullptr || LocalController == nullptr
        || GetPawn == nullptr || PawnValid == nullptr || GetHUD == nullptr
        || HUDValid == nullptr || GameplayHUDCast == nullptr
        || CreateWidget == nullptr || AddToViewport == nullptr)
    {
        return nullptr;
    }
    GetController->FindPin(TEXT("PlayerIndex"))->DefaultValue = TEXT("0");
    GetPawn->FindPin(TEXT("PlayerIndex"))->DefaultValue = TEXT("0");
    CreateWidget->FindPin(TEXT("WidgetType"))->DefaultObject =
        WidgetBlueprint->GeneratedClass;
    AddToViewport->FindPin(TEXT("ZOrder"))->DefaultValue = TEXT("100");

    SetGameplayActive->FindPin(GameplayActiveVariable)->DefaultValue = TEXT("true");
    bGraphValid &= Connect(CreateGraph, CreateEntry, UEdGraphSchema_K2::PN_Then,
        DedicatedBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, DedicatedServer,
        UEdGraphSchema_K2::PN_ReturnValue,
        DedicatedBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, DedicatedBranch, UEdGraphSchema_K2::PN_Else,
        ExistingBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, ExistingWidget, WidgetInstanceVariable,
        ExistingValid, TEXT("Object"));
    bGraphValid &= Connect(CreateGraph, ExistingValid, UEdGraphSchema_K2::PN_ReturnValue,
        ExistingBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, ExistingBranch, UEdGraphSchema_K2::PN_Else,
        ControllerBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetController, UEdGraphSchema_K2::PN_ReturnValue,
        ControllerValid, TEXT("Object"));
    bGraphValid &= Connect(CreateGraph, ControllerValid, UEdGraphSchema_K2::PN_ReturnValue,
        ControllerBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, ControllerBranch, UEdGraphSchema_K2::PN_Then,
        LocalBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetController, UEdGraphSchema_K2::PN_ReturnValue,
        LocalController, UEdGraphSchema_K2::PN_Self);
    bGraphValid &= Connect(CreateGraph, LocalController, UEdGraphSchema_K2::PN_ReturnValue,
        LocalBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, LocalBranch, UEdGraphSchema_K2::PN_Then,
        PawnBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetPawn, UEdGraphSchema_K2::PN_ReturnValue,
        PawnValid, TEXT("Object"));
    bGraphValid &= Connect(CreateGraph, PawnValid, UEdGraphSchema_K2::PN_ReturnValue,
        PawnBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, PawnBranch, UEdGraphSchema_K2::PN_Then,
        HUDBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetController,
        UEdGraphSchema_K2::PN_ReturnValue,
        GetHUD, UEdGraphSchema_K2::PN_Self);
    bGraphValid &= Connect(CreateGraph, GetHUD, UEdGraphSchema_K2::PN_ReturnValue,
        HUDValid, TEXT("Object"));
    bGraphValid &= Connect(CreateGraph, HUDValid,
        UEdGraphSchema_K2::PN_ReturnValue,
        HUDBranch, UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(CreateGraph, HUDBranch, UEdGraphSchema_K2::PN_Then,
        GameplayHUDCast, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetHUD, UEdGraphSchema_K2::PN_ReturnValue,
        GameplayHUDCast, UEdGraphSchema_K2::PN_ObjectToCast);
    bGraphValid &= Connect(CreateGraph, GameplayHUDCast,
        UEdGraphSchema_K2::PN_CastSucceeded,
        SetGameplayActive, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, SetGameplayActive,
        UEdGraphSchema_K2::PN_Then,
        CreateWidget, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, GetController, UEdGraphSchema_K2::PN_ReturnValue,
        CreateWidget, TEXT("OwningPlayer"));
    bGraphValid &= Connect(CreateGraph, CreateWidget, UEdGraphSchema_K2::PN_Then,
        SetWidget, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, CreateWidget, UEdGraphSchema_K2::PN_ReturnValue,
        SetWidget, WidgetInstanceVariable);
    bGraphValid &= Connect(CreateGraph, SetWidget, UEdGraphSchema_K2::PN_Then,
        AddToViewport, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(CreateGraph, CreateWidget, UEdGraphSchema_K2::PN_ReturnValue,
        AddToViewport, UEdGraphSchema_K2::PN_Self);

    UEdGraph* GetGraph = nullptr;
    UK2Node_FunctionEntry* GetEntry = CreateFunctionGraph(
        Blueprint, TEXT("GetPalLensWidget"), GetGraph);
    UK2Node_FunctionResult* GetResult = GetEntry != nullptr
        ? FBlueprintEditorUtils::FindOrCreateFunctionResultNode(GetEntry)
        : nullptr;
    if (GetEntry == nullptr || GetResult == nullptr)
    {
        return nullptr;
    }
    GetResult->CreateUserDefinedPin(
        TEXT("ReturnValue"), WidgetObjectType, EGPD_Input, false);
    UK2Node_VariableGet* GetWidget = SpawnVariableGet(
        GetGraph, WidgetInstanceVariable, 250, 150);
    bGraphValid &= Connect(GetGraph, GetEntry, UEdGraphSchema_K2::PN_Then,
        GetResult, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(GetGraph, GetWidget, WidgetInstanceVariable,
        GetResult, TEXT("ReturnValue"));

    UEdGraph* GameplayGraph = nullptr;
    UK2Node_FunctionEntry* GameplayEntry = CreateFunctionGraph(
        Blueprint, TEXT("IsPalLensGameplayWorld"), GameplayGraph);
    UK2Node_FunctionResult* GameplayResult = GameplayEntry != nullptr
        ? FBlueprintEditorUtils::FindOrCreateFunctionResultNode(GameplayEntry)
        : nullptr;
    if (GameplayEntry == nullptr || GameplayResult == nullptr)
    {
        return nullptr;
    }
    GameplayResult->CreateUserDefinedPin(
        TEXT("ReturnValue"), BoolType, EGPD_Input, false);
    UK2Node_VariableGet* GetGameplayActive = SpawnVariableGet(
        GameplayGraph, GameplayActiveVariable, 250, 150);
    bGraphValid &= Connect(GameplayGraph, GameplayEntry,
        UEdGraphSchema_K2::PN_Then,
        GameplayResult, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(GameplayGraph, GetGameplayActive,
        GameplayActiveVariable,
        GameplayResult, TEXT("ReturnValue"));

    const auto AddVisibilityFunction = [&Blueprint, &WidgetInstanceVariable,
        &bGraphValid](const FName FunctionName, const TCHAR* Visibility)
    {
        UEdGraph* Graph = nullptr;
        UK2Node_FunctionEntry* Entry = CreateFunctionGraph(
            Blueprint, FunctionName, Graph);
        if (Entry == nullptr)
        {
            bGraphValid = false;
            return;
        }
        UK2Node_VariableGet* Widget = SpawnVariableGet(
            Graph, WidgetInstanceVariable, 230, 140);
        UK2Node_CallFunction* WidgetValid = SpawnFunctionCall(
            Graph,
            UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
            450,
            140);
        UK2Node_IfThenElse* Branch = SpawnNode<UK2Node_IfThenElse>(
            Graph, 500, 0);
        UK2Node_CallFunction* SetVisibility = SpawnFunctionCall(
            Graph,
            UWidget::StaticClass()->FindFunctionByName(TEXT("SetVisibility")),
            760,
            0);
        if (WidgetValid == nullptr || SetVisibility == nullptr)
        {
            bGraphValid = false;
            return;
        }
        SetVisibility->FindPin(TEXT("InVisibility"))->DefaultValue = Visibility;
        bGraphValid &= Connect(Graph, Entry, UEdGraphSchema_K2::PN_Then,
            Branch, UEdGraphSchema_K2::PN_Execute);
        bGraphValid &= Connect(Graph, Widget, WidgetInstanceVariable,
            WidgetValid, TEXT("Object"));
        bGraphValid &= Connect(Graph, WidgetValid, UEdGraphSchema_K2::PN_ReturnValue,
            Branch, UEdGraphSchema_K2::PN_Condition);
        bGraphValid &= Connect(Graph, Branch, UEdGraphSchema_K2::PN_Then,
            SetVisibility, UEdGraphSchema_K2::PN_Execute);
        bGraphValid &= Connect(Graph, Widget, WidgetInstanceVariable,
            SetVisibility, UEdGraphSchema_K2::PN_Self);
    };
    AddVisibilityFunction(TEXT("ShowPalLensWidget"), TEXT("Visible"));
    AddVisibilityFunction(TEXT("HidePalLensWidget"), TEXT("Hidden"));

    UEdGraph* RemoveGraph = nullptr;
    UK2Node_FunctionEntry* RemoveEntry = CreateFunctionGraph(
        Blueprint, TEXT("RemovePalLensWidget"), RemoveGraph);
    if (RemoveEntry == nullptr)
    {
        return nullptr;
    }
    UK2Node_VariableGet* RemoveWidget = SpawnVariableGet(
        RemoveGraph, WidgetInstanceVariable, 230, 140);
    UK2Node_VariableSet* ClearGameplayActive = SpawnVariableSet(
        RemoveGraph, GameplayActiveVariable, 230, -80);
    UK2Node_CallFunction* RemoveWidgetValid = SpawnFunctionCall(
        RemoveGraph,
        UKismetSystemLibrary::StaticClass()->FindFunctionByName(TEXT("IsValid")),
        450,
        140);
    UK2Node_IfThenElse* RemoveBranch = SpawnNode<UK2Node_IfThenElse>(
        RemoveGraph, 500, 0);
    UK2Node_CallFunction* RemoveFromParent = SpawnFunctionCall(
        RemoveGraph,
        UWidget::StaticClass()->FindFunctionByName(TEXT("RemoveFromParent")),
        760,
        0);
    UK2Node_VariableSet* ClearWidget = SpawnVariableSet(
        RemoveGraph, WidgetInstanceVariable, 1020, 0);
    if (RemoveWidgetValid == nullptr || RemoveFromParent == nullptr)
    {
        return nullptr;
    }
    ClearGameplayActive->FindPin(GameplayActiveVariable)->DefaultValue = TEXT("false");
    bGraphValid &= Connect(RemoveGraph, RemoveEntry, UEdGraphSchema_K2::PN_Then,
        ClearGameplayActive, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(RemoveGraph, ClearGameplayActive,
        UEdGraphSchema_K2::PN_Then,
        RemoveBranch, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(RemoveGraph, RemoveWidget, WidgetInstanceVariable,
        RemoveWidgetValid, TEXT("Object"));
    bGraphValid &= Connect(RemoveGraph, RemoveWidgetValid,
        UEdGraphSchema_K2::PN_ReturnValue, RemoveBranch,
        UEdGraphSchema_K2::PN_Condition);
    bGraphValid &= Connect(RemoveGraph, RemoveBranch, UEdGraphSchema_K2::PN_Then,
        RemoveFromParent, UEdGraphSchema_K2::PN_Execute);
    bGraphValid &= Connect(RemoveGraph, RemoveWidget, WidgetInstanceVariable,
        RemoveFromParent, UEdGraphSchema_K2::PN_Self);
    bGraphValid &= Connect(RemoveGraph, RemoveFromParent, UEdGraphSchema_K2::PN_Then,
        ClearWidget, UEdGraphSchema_K2::PN_Execute);

    if (!bGraphValid)
    {
        UE_LOG(LogTemp, Error, TEXT("Pal Lens ModActor graph connection failed before lifecycle creation."));
        return nullptr;
    }
    FKismetEditorUtilities::CompileBlueprint(Blueprint);
    if (Blueprint->Status == BS_Error || Blueprint->GeneratedClass == nullptr)
    {
        UE_LOG(LogTemp, Error, TEXT("Pal Lens ModActor base function compile failed."));
        return nullptr;
    }

    UEdGraph* PostBeginPlayGraph = nullptr;
    UK2Node_FunctionEntry* PostBeginPlayEntry = CreateFunctionGraph(
        Blueprint, TEXT("PostBeginPlay"), PostBeginPlayGraph);
    if (PostBeginPlayEntry == nullptr)
    {
        return nullptr;
    }
    UK2Node_CallFunction* PostCreate = SpawnFunctionCall(
        PostBeginPlayGraph,
        Blueprint->GeneratedClass->FindFunctionByName(TEXT("CreatePalLensWidget")),
        300,
        0);
    bGraphValid &= Connect(PostBeginPlayGraph, PostBeginPlayEntry,
        UEdGraphSchema_K2::PN_Then, PostCreate, UEdGraphSchema_K2::PN_Execute);

    FKismetEditorUtilities::CompileBlueprint(Blueprint);
    if (Blueprint->Status == BS_Error || Blueprint->GeneratedClass == nullptr)
    {
        UE_LOG(LogTemp, Error, TEXT("Pal Lens ModActor PostBeginPlay compile failed."));
        return nullptr;
    }

    UEdGraph* EventGraph = FindEventGraph(Blueprint);
    bGraphValid &= AddLifecycleEvent(
        Blueprint, EventGraph, TEXT("ReceiveBeginPlay"), TEXT("PostBeginPlay"), 0);
    bGraphValid &= AddLifecycleEvent(
        Blueprint, EventGraph, TEXT("ReceiveEndPlay"), TEXT("RemovePalLensWidget"), 300);
    if (!bGraphValid)
    {
        UE_LOG(LogTemp, Error, TEXT("Pal Lens ModActor lifecycle graph connection failed."));
        return nullptr;
    }

    FKismetEditorUtilities::CompileBlueprint(Blueprint);
    if (Blueprint->Status == BS_Error || Blueprint->GeneratedClass == nullptr)
    {
        return nullptr;
    }
    if (FClassProperty* ClassProperty = FindFProperty<FClassProperty>(
            Blueprint->GeneratedClass, WidgetClassVariable))
    {
        ClassProperty->SetPropertyValue_InContainer(
            Blueprint->GeneratedClass->GetDefaultObject(),
            WidgetBlueprint->GeneratedClass);
    }
    else
    {
        return nullptr;
    }
    if (AActor* ActorCDO = Cast<AActor>(
            Blueprint->GeneratedClass->GetDefaultObject()))
    {
        ActorCDO->PrimaryActorTick.bCanEverTick = false;
        ActorCDO->PrimaryActorTick.bStartWithTickEnabled = false;
        ActorCDO->SetActorTickEnabled(false);
    }
    Blueprint->MarkPackageDirty();
    return Blueprint;
}

UPrimaryAssetLabel* CreateLabel()
{
    const FString PackageName = FString(AssetPath) + TEXT("/PalLensV11");
    UPackage* Package = CreatePackage(*PackageName);
    UPrimaryAssetLabel* Label = NewObject<UPrimaryAssetLabel>(
        Package,
        TEXT("PalLensV11"),
        RF_Public | RF_Standalone | RF_Transactional);
    if (Label == nullptr)
    {
        return nullptr;
    }

    Label->bLabelAssetsInMyDirectory = true;
    Label->bIsRuntimeLabel = true;
    Label->Rules.Priority = 1;
    Label->Rules.ChunkId = ChunkId;
    Label->Rules.bApplyRecursively = true;
    Label->Rules.CookRule = EPrimaryAssetCookRule::AlwaysCook;
    FAssetRegistryModule::AssetCreated(Label);
    Label->MarkPackageDirty();
    return Label;
}
}

FString UPalLensBuilderLibrary::BuildHybridTestAssets()
{
    using namespace PalLensBuilder;

    if (UEditorAssetLibrary::DoesAssetExist(
        FString(AssetPath) + TEXT("/WBP_PalLensCard"))
        || UEditorAssetLibrary::DoesAssetExist(
            FString(AssetPath) + TEXT("/ModActor"))
        || UEditorAssetLibrary::DoesAssetExist(
            FString(AssetPath) + TEXT("/PalLensV11")))
    {
        return TEXT("FAILED: Pal Lens hybrid assets already exist; refusing to overwrite them.");
    }

    IAssetTools& AssetTools = FAssetToolsModule::GetModule().Get();
    UWidgetBlueprint* WidgetBlueprint = CreateWidgetBlueprint(AssetTools);
    if (WidgetBlueprint == nullptr)
    {
        return TEXT("FAILED: WBP_PalLensCard could not be created.");
    }

    UBlueprint* ModActor = CreateModActor(AssetTools, WidgetBlueprint);
    if (ModActor == nullptr)
    {
        return TEXT("FAILED: ModActor could not be created.");
    }

    UPrimaryAssetLabel* Label = CreateLabel();
    if (Label == nullptr)
    {
        return TEXT("FAILED: PrimaryAssetLabel could not be created.");
    }

    const bool bWidgetSaved = UEditorAssetLibrary::SaveAsset(
        FString(AssetPath) + TEXT("/WBP_PalLensCard"), false);
    const bool bActorSaved = UEditorAssetLibrary::SaveAsset(
        FString(AssetPath) + TEXT("/ModActor"), false);
    const bool bLabelSaved = UEditorAssetLibrary::SaveAsset(
        FString(AssetPath) + TEXT("/PalLensV11"), false);
    if (!bWidgetSaved || !bActorSaved || !bLabelSaved)
    {
        return FString::Printf(
            TEXT("FAILED: save status widget=%d actor=%d label=%d"),
            bWidgetSaved,
            bActorSaved,
            bLabelSaved);
    }

    return FString::Printf(
        TEXT("SUCCESS: created WBP_PalLensCard, ModActor, and chunk label %d."),
        ChunkId);
}
