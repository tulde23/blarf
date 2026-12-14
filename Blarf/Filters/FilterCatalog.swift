/// Every filter, in the order the picker shows them. Add a new one here.
enum FilterCatalog {
    static let all: [FaceFilter] = [
        FaceFilter(id: "plain", name: "Plain", icon: "🙂"),
        DogFilter(),
        BlarfFilter(),
        GooglyFilter(),
        BunnyFilter(),
        KittyFilter(),
        PiggyFilter(),
        FroggyFilter(),
        AlienFilter(),
        HeartShadesFilter(),
        ClownFilter(),
        FancyFilter(),
        PirateFilter(),
        RoyalFilter(),
        UnicornFilter(),
        DevilFilter(),
        AngelFilter(),
        DragonFilter(),
        FishyFilter(),
        LoveFilter(),
        RobotFilter(),
        PartyFilter(),
        SleepyFilter(),
        SnowyFilter(),
        ReindeerFilter(),
        HolidayFilter(),
    ]

    static let startingId = "dog"

    static func filter(id: String) -> FaceFilter {
        all.first { $0.id == id } ?? all[0]
    }
}
