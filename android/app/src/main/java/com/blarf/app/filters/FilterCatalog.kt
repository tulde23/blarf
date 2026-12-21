package com.blarf.app.filters

/** One entry in a filter carousel: the live camera's filters, or the photo editor's. */
data class FilterChoice(val id: String, val name: String, val icon: String)

/** Every filter, in the order the picker shows them: the same as the iPhone's. Add a new one here. */
object FilterCatalog {
    const val STARTING_ID = "dog"

    val squishy = SquishyFilter()

    val all: List<FaceFilter> = listOf(
        FaceFilter("plain", "Plain", "🙂"), DogFilter(), BlarfFilter(), PukeyFilter(), PoopMouthFilter(), GooglyFilter(), BubblegumFilter(), CoolFilter(),
    ) +
        WarpFilter.all +
        listOf(
            squishy,
            BaldFilter(), AfroFilter(), MohawkFilter(), PigtailsFilter(), BowlCutFilter(), LongLocksFilter(), UnibrowFilter(), BeardFilter(),
            WerewolfFilter(), LipsFilter(),
            BunnyFilter(), CarrotFilter(), KittyFilter(), PiggyFilter(), FroggyFilter(), AlienFilter(), AstronautFilter(),
            HeartShadesFilter(), ClownFilter(), FancyFilter(), PirateFilter(), RoyalFilter(), HeroFilter(), WizardFilter(),
            UnicornFilter(), DevilFilter(), DraculaFilter(), AngelFilter(), DragonFilter(), SteamyFilter(), BooFilter(), FishyFilter(),
            LoveFilter(), FlowerFilter(), RobotFilter(), PartyFilter(), SleepyFilter(), SnowyFilter(), ReindeerFilter(), HolidayFilter(),
        )

    val choices = all.map { FilterChoice(it.id, it.name, Emoji.known(it.icon)) }

    fun filter(id: String) = all.firstOrNull { it.id == id } ?: all[0]
}
