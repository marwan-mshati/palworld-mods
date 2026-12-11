return {
    -- Palbox Command Center v1.3 EXPERIMENTAL
    --
    -- Hold CTRL while clicking Pals to toggle the Teams multi-selection.
    -- Normal clicks remain native and available for moving/swapping Pals.

    Groups = {
        {
            Id = "raid_team",
            Name = "Raid Team",
            Badge = "R",
            ProtectFromCondensing = false,
            ProtectFromSelling = false,
            ProtectFromButchering = false,
            ProtectFromReleasing = false,
        },
        {
            Id = "breeding",
            Name = "Breeding Pals",
            Badge = "BD",
            ProtectFromCondensing = false,
            ProtectFromSelling = false,
            ProtectFromButchering = false,
            ProtectFromReleasing = false,
        },
        {
            Id = "base_workers",
            Name = "Base Workers",
            Badge = "W",
            ProtectFromCondensing = false,
            ProtectFromSelling = false,
            ProtectFromButchering = false,
            ProtectFromReleasing = false,
        },
        {
            Id = "drop_team",
            Name = "Drop-Boosting Team",
            Badge = "D",
            ProtectFromCondensing = false,
            ProtectFromSelling = false,
            ProtectFromButchering = false,
            ProtectFromReleasing = false,
        },
        {
            Id = "combat_favorites",
            Name = "Favorite Combat Pals",
            Badge = "C",
            ProtectFromCondensing = false,
            ProtectFromSelling = false,
            ProtectFromButchering = false,
            ProtectFromReleasing = false,
        },
    },

    HeaderGroupsText = "Sort Groups",
    HeaderAssignText = "Add to Group",

    -- Fast group-front mode moves only the selected group's members to the
    -- beginning. Non-group Pals keep their current order instead of being fully
    -- re-sorted by Palpedia number. This keeps the native burst small and fast.
    FastBurstMaxMoves = 64,

    -- Two buttons centered inside the stock Palbox width.
    HeaderOriginX = 50,
    HeaderOriginY = 20,
    HeaderButtonWidth = 180,
    HeaderButtonHeight = 32,
    HeaderButtonGap = 4,

    -- Static compatibility for the released Instant Palbox Search UE4SS mod.
    -- That mod places its dedicated row 36 units above Text_BoxName. Because
    -- Palbox Teams moves WBP_BoxPalList down, the row otherwise overlaps this
    -- header. This shifts only the two Palbox Teams header buttons.
    InstantPalboxSearchCompatibility = false,
    InstantPalboxSearchHeaderYOffset = -36,

    MoveOriginalPalboxDown = true,
    OriginalPalboxVerticalOffset = 38,

    ShowGroupBadges = true,
    BadgeOffsetX = 49,
    BadgeOffsetY = 1,
    BadgeWidth = 28,
    BadgeHeight = 14,
    BadgeScale = 0.52,

    -- Compact two-column dropdown opening below the header.
    PopupGrowUp = false,
    PopupOriginX = 50,
    PopupOriginY = 96,
    PopupButtonWidth = 180,
    PopupButtonHeight = 28,
    PopupColumnGap = 4,
    PopupRowGap = 3,
    PopupColumns = 2,

    -- Opened group-menu layout. Long lists use Previous/Next page buttons.
    -- These settings do not enlarge the two header buttons.
    GroupMenuRowHeight = 38,
    GroupMenuMinimumWidth = 260,
    GroupMenuMaximumWidth = 520,
    GroupMenuMaximumVisibleRows = 9,
    -- Valid values: "Auto", "SingleColumn", "TwoColumns".
    GroupMenuColumnMode = "Auto",
    ShowGroupMemberCounts = true,

    -- Bulk group actions.
    SelectGroupReplacesCurrentSelection = true,
    ConfirmRemoveFromAllGroups = true,
    ShowGroupActionNotifications = true,

    -- Phase 1 group-protection settings. Existing and newly created groups
    -- begin unprotected until changed in Manage Groups > Protection Settings.
    EnableGroupProtection = true,
    EnableProtectionOverride = true,
    ProtectionOverrideKey = "LeftShift",
    RequireProtectionOverrideConfirmation = true,
    ShowProtectionLockIcon = true,
    ShowProtectionReason = true,
    ShowProtectionNotifications = true,
    ProtectionNotificationCooldownSeconds = 2.0,

    -- External badge formatting is available to verified integrations through
    -- PalboxTeamsAPI. No unverified external interface is hooked in v1.3.
    -- Valid values: "PrimaryOnly", "PrimaryPlusCount", "UpToTwo", "Hidden".
    ExternalBadgeMode = "PrimaryPlusCount",
    ShowBadgesInPalbox = true,
    ShowBadgesInCondenser = true,
    ShowBadgesWhenSelling = true,
    ShowBadgesInButchering = true,
    ShowBadgesInBreeding = true,
    ShowBadgesInExpeditions = true,
    ShowBadgesInBaseAssignment = true,
    ShowBadgesInPartySelection = true,

    -- The only keyboard shortcut in this edition.
    OpenPalboxHotkey = "F7",
    OpenCooldownMs = 1200,

    NotificationSeconds = 4.0,

    -- In-game custom group manager. New groups are created through
    -- Sort Groups > Manage Groups or directly from Add to Group.
    MaxCustomGroups = 12,
    CustomGroupMaxNameLength = 20,
    -- Uses a real focused PalEditableTextBox directly inside the Palbox.
    -- It copies Palworld's native search-box style so typed names stay visible.
    -- While the editor is open, the Palbox cancel action is suspended so
    -- Backspace edits the name instead of closing the Palbox.
    UseInlineTextInput = true,

    -- Direct UE4SS A-Z keybind typing remains disabled because those callbacks
    -- do not consume the key before Palworld receives it.
    UsePhysicalKeyboardInput = false,

    -- The Signboard dispatch experiment is disabled on UE4SS 3.0.1 because its
    -- Blueprint delegate hooks are unavailable in this runtime.
    UseNativeKeyboardInput = false,
    CustomGroupsFileName = "PalboxTeams_CustomGroups.tsv",

    -- v0.3 uses a separate membership file so testing it cannot damage the
    -- confirmed v0.2.22 stable data. Existing v0.2.22 memberships are imported
    -- automatically the first time v0.3 starts.
    DataFileName = "PalboxTeams_v030_Data.tsv",
    LegacyDataFileName = "PalboxTeams_Data.tsv",
    -- Disabled by default to reduce console/file logging overhead.
    -- Set to true only while troubleshooting.
    Debug = false,
}
