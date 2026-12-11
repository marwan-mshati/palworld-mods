-- Pal Lens v1.0 user configuration.
-- This file is read only. The mod never rewrites it.
return {
    Enabled = true,

    Display = {
        DisplayMode = "Always", -- "Always", "HoldAlt", or "Aim"
        HoldKey = "LeftAlt",
        DisplayModeCycleKey = "F6", -- cycles Always -> HoldAlt -> Aim
        PositionDiagnosticKey = "F4", -- cycles Forced Fixed -> Above Target -> Fixed
        AimKey = "RightMouseButton",
        SettingsKey = "F5", -- reloads this file
        ShowDisplayModeNotification = true,
        RememberDisplayMode = true, -- saves only the selected mode beside this file
        ControllerInputEnabled = false,
        RequireAimInput = false,
        EnableADSReacquisitionDiagnostics = false,
        MaximumDetectionDistance = 3500,
        LostTargetHideDelay = 0.65,
        FadeInDuration = 0.16,
        FadeOutDuration = 0.28,
    },

    Position = {
        PanelPositionMode = "AboveTarget", -- "AboveTarget" or "Fixed"
        DebugForceFixedPosition = false, -- set true only to force the top-left fallback
        EnableVisibilityDiagnostics = false,
        AboveTargetFallbackToFixed = true,
        AboveTargetVerticalOffset = 40,
        PositionSmoothing = true,
        PositionSmoothingSpeed = 14,
        StaticPositionX = 30 / 2560,
        StaticPositionY = 90 / 1440,
        PanelPositionX = 30,
        PanelPositionY = 90,
        TargetOffsetX = 0,
        TargetOffsetY = 0,
        InterfaceScale = 1.00,
        PanelWidth = 410,
        PanelReferenceWidth = 410,
        ScreenEdgePadding = 20,
    },

    Responsive = {
        ReferenceResolutionWidth = 2560,
        ReferenceResolutionHeight = 1440,
        AutomaticResolutionScaling = true,
        MinimumResolutionScale = 0.75,
        MaximumResolutionScale = 1.35,
    },

    Appearance = {
        BackgroundColor = { R = 0.035, G = 0.050, B = 0.075, A = 1.00 },
        BackgroundOpacity = 0.95,
        SectionBackgroundOpacity = 0.28,
        BorderColor = { R = 0.31, G = 0.39, B = 0.48, A = 0.90 },
        AccentMode = "Element",
        CustomAccentColor = { R = 0.20, G = 0.78, B = 0.92, A = 1.00 },
        PrimaryTextColor = { R = 0.96, G = 0.98, B = 1.00, A = 1.00 },
        SecondaryTextColor = { R = 0.66, G = 0.72, B = 0.79, A = 1.00 },
        HeaderFontSize = 0.95,
        BodyFontSize = 0.72,
        BodyFontScale = 1.00,
        SmallFontSize = 0.56,
        IconSize = 22,
        WorkIconSize = 20,
        SectionSpacing = 4,
        RowSpacing = 2,
        ShowPassiveRankIcons = true,
        ShowPassiveRankFrame = true,
        PassiveRankIconScale = 1.00,
        PassiveRankBadgeScale = 1.15,
        PassiveNameColorMode = "Original", -- "Original", "Effect", "Rank", or "SingleColor"
    },

    Content = {
        LayoutMode = "Detailed",
        ShowHealth = true,
        ShowStats = true,
        ShowIVs = true,
        ShowIVBonusPercent = false,
        ShowPassives = true,
        ShowActiveSkills = true,
        ShowWorkSuitability = true,
        ShowDrops = true,
        ShowCaptureProgress = true,
        ShowCaptureCount = true,
        ShowOwnedCount = true,
        ShowAlphaCount = false,
        ShowLuckyCount = true,
        AnalyzeHumanNPCs = false,
        AnalyzeBasePals = false,
        ShowPalPortrait = true,
        ShowDropIcons = false,
        DropIconFailureMode = "TextOnly", -- "TextOnly", "Placeholder", or "HideEntryIcon"
        ShowElementIcons = true,
        ShowWorkIcons = true,
        ShowUnavailableFields = false,
        ShowGender = true,
        CompactWorkNames = false,
        WorkLayout = "Auto",
        ShowCompactFooter = true,
        HideGuaranteedDropChance = true,
        AlwaysShowZeroCounts = false,
        MaximumPassiveRows = 4,
        MaximumActiveSkillRows = 3,
        MaximumDropRows = 10,
    },

    IV = {
        BadIVMaximum = 29,
        GoodIVMinimum = 70,
        BadIVColor = { R = 0.96, G = 0.27, B = 0.25, A = 1.00 },
        NeutralIVColor = { R = 0.98, G = 0.78, B = 0.22, A = 1.00 },
        GoodIVColor = { R = 0.28, G = 0.90, B = 0.49, A = 1.00 },
        PerfectIVColor = { R = 0.25, G = 0.91, B = 1.00, A = 1.00 },
        IVSeparator = " / ",
        IVNumberFormat = "%d",
    },

    Reveal = {
        MinimumCaptureCountForIVs = 0,
        MinimumCaptureCountForPassives = 0,
        MinimumCaptureCountForActiveSkills = 0,
        MinimumCaptureCountForWorkSuitability = 0,
        MinimumCaptureCountForDrops = 0,
    },

    Performance = {
        DataRefreshInterval = 0.75,
        TargetRefreshInterval = 0.10,
        OwnershipCacheSeconds = 5.0,
        DebugLogging = false,
    },
}
