/// Every filter, in the order the picker shows them. Add a new one here.
enum FilterCatalog {
    static let squishy = SquishyFilter()

    static let all: [FaceFilter] = [
        FaceFilter(id: "plain", name: "Plain", icon: "🙂"),
        DogFilter(),
        BlarfFilter(),
        GooglyFilter(),
        BubblegumFilter(),
        CoolFilter(),
        BigNoseFilter(),
        BigEyesFilter(),
        BigEarsFilter(),
        PinchyFilter(),
        BigHeadFilter(),
        BigMouthFilter(),
        squishy,
        BaldFilter(),
        AfroFilter(),
        MohawkFilter(),
        PigtailsFilter(),
        BowlCutFilter(),
        LongLocksFilter(),
        UnibrowFilter(),
        BeardFilter(),
        BunnyFilter(),
        KittyFilter(),
        PiggyFilter(),
        FroggyFilter(),
        AlienFilter(),
        AstronautFilter(),
        HeartShadesFilter(),
        ClownFilter(),
        FancyFilter(),
        PirateFilter(),
        RoyalFilter(),
        HeroFilter(),
        WizardFilter(),
        UnicornFilter(),
        DevilFilter(),
        AngelFilter(),
        DragonFilter(),
        SteamyFilter(),
        BooFilter(),
        FishyFilter(),
        LoveFilter(),
        FlowerFilter(),
        RobotFilter(),
        PartyFilter(),
        SleepyFilter(),
        SnowyFilter(),
        ReindeerFilter(),
        HolidayFilter(),
    ]

    static let startingId = "dog"

    /// The carousel's entries.
    static let choices = all.map { FilterChoice(id: $0.id, name: $0.name, icon: $0.icon) }

    static func filter(id: String) -> FaceFilter {
        all.first { $0.id == id } ?? all[0]
    }
}
