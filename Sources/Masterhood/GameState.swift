import SwiftUI

enum Screen: String, Codable, Equatable {
    case title
    case exploration
    case cards
    case camp
    case interaction
    case combat
    case rewards
    case progression
    case ending
}

enum CombatPhase: String, Codable, Equatable {
    case playerTurn
    case enemyTurn
    case victory
    case defeat
}

final class GameState: ObservableObject {
    private static let saveKey = "masterhood.save.v2"
    @Published var lastDamage: Int = 0
    @Published var showDamagePopup: Bool = false
    private static let startingCardStash: [Card] = [
        Card(effect: .bladeBurst),
        Card(effect: .shieldChant),
        Card(effect: .shadowSlip),
        Card(effect: .fieldMend),
        Card(effect: .arcanePulse)
    ]
    private static let startingParty: [PartyMember] = [
        PartyMember(
            name: "Ellio",
            domains: [.warfare: 5, .leadership: 2, .scholarship: 1],
            equippedCards: [
                Card(effect: .bladeBurst),
                Card(effect: .shieldChant)
            ],
            masterDomain: nil
        ),
        PartyMember(
            name: "Lilas",
            domains: [.scholarship: 5, .enchantment: 3, .craftsmanship: 2],
            equippedCards: [
                Card(effect: .arcanePulse),
                Card(effect: .fieldMend),
                Card(effect: .tinkersEdge)
            ],
            masterDomain: nil
        ),
        PartyMember(
            name: "Guide",
            domains: [.deception: 4, .craftsmanship: 4, .leadership: 1],
            equippedCards: [
                Card(effect: .shadowSlip)
            ],
            masterDomain: nil
        )
    ]
    private let rollValue: (ClosedRange<Int>) -> Int
    private let coinFlipValue: () -> Bool

    @Published var screen: Screen = .title
    @Published var selectedMemberIndex: Int = 0
    @Published var selectedCardIndex: Int = 0
    @Published var message: String = "Explore the ruins and grow toward Masterhood."
    @Published var currentEncounter: EncounterNode?
    @Published var currentEnemy: Enemy?
    @Published var currentOption: EncounterOption?
    @Published var rewardText: String = ""
    @Published var lastRoll: Int = 0
    @Published var combatPhase: CombatPhase = .playerTurn
    @Published var enemyHP: Int = 0
    @Published var partyHP: Int = 24
    @Published var combatLog: String = "Take your turn."
    @Published var rewardChoices: [RewardOption] = []
    @Published var pendingDomainGain: DomainGain?
    @Published var supplyCharges: Int = 1
    @Published var mapLayer: MapLayer = .outerRuins
    @Published var cardStash: [Card] = startingCardStash

    @Published var party: [PartyMember] = startingParty

    init(
        loadSavedGame: Bool = true,
        roll: @escaping (ClosedRange<Int>) -> Int = { Int.random(in: $0) },
        coinFlip: @escaping () -> Bool = { Bool.random() }
    ) {
        self.rollValue = roll
        self.coinFlipValue = coinFlip
        if loadSavedGame { refreshSave() }
    }

    private let encounterByLayer: [MapLayer: [EncounterNode]] = [
        .outerRuins: [
            EncounterNode(
                title: "Bear Trap",
                flavor: "A rusted trap blocks the old path through the ruins.",
                options: [
                    EncounterOption(
                        title: "Disarm it carefully",
                        domain: .craftsmanship,
                        difficulty: 4,
                        rewardText: "You recover a salvaged card.",
                        failureText: "The mechanism snaps and you lose time."
                    ),
                    EncounterOption(
                        title: "Trigger it from range",
                        domain: .warfare,
                        difficulty: 5,
                        rewardText: "You clear the route cleanly.",
                        failureText: "The trap bites your footing."
                    )
                ]
            ),
            EncounterNode(
                title: "Ancient Tablet",
                flavor: "Symbols flicker under the dust.",
                options: [
                    EncounterOption(
                        title: "Interpret the runes",
                        domain: .scholarship,
                        difficulty: 4,
                        rewardText: "You learn a hidden route.",
                        failureText: "The meaning slips away."
                    ),
                    EncounterOption(
                        title: "Channel the residue",
                        domain: .enchantment,
                        difficulty: 5,
                        rewardText: "You awaken a dormant blessing.",
                        failureText: "The magic scatters."
                    )
                ]
            )
        ],
        .floodedHall: [
            EncounterNode(
                title: "Locked Reliquary",
                flavor: "A sealed chamber hums with old authority.",
                options: [
                    EncounterOption(
                        title: "Pick the lock",
                        domain: .craftsmanship,
                        difficulty: 5,
                        rewardText: "The reliquary opens and reveals supplies.",
                        failureText: "The lock snaps back with a harsh clack."
                    ),
                    EncounterOption(
                        title: "Command the seal",
                        domain: .leadership,
                        difficulty: 6,
                        rewardText: "The seal yields to your will.",
                        failureText: "The chamber ignores the attempt."
                    )
                ]
            ),
            EncounterNode(
                title: "Flooded Bridge",
                flavor: "Cold water rushes under a brittle crossing.",
                options: [
                    EncounterOption(
                        title: "Stabilize the span",
                        domain: .craftsmanship,
                        difficulty: 5,
                        rewardText: "You secure a safer route.",
                        failureText: "The bridge shudders and splinters."
                    ),
                    EncounterOption(
                        title: "Slip through unseen",
                        domain: .deception,
                        difficulty: 5,
                        rewardText: "You bypass a lurking threat.",
                        failureText: "The water exposes your movement."
                    )
                ]
            )
        ],
        .innerSanctum: [
            EncounterNode(
                title: "Crown Sigil",
                flavor: "The throne chamber tests those who claim it.",
                options: [
                    EncounterOption(
                        title: "Decode the seal",
                        domain: .scholarship,
                        difficulty: 6,
                        rewardText: "The sigil bends to your understanding.",
                        failureText: "The sigil remains sealed."
                    ),
                    EncounterOption(
                        title: "Break the claim",
                        domain: .warfare,
                        difficulty: 7,
                        rewardText: "You crack the chamber's hold.",
                        failureText: "The chamber resists your force."
                    )
                ]
            )
        ]
    ]

    let enemy = Enemy(name: "Ruin Warden", hp: 18, attack: 4, defense: 2, weakness: .deception)
    let bossEnemy = Enemy(name: "Ancestral Regent", hp: 24, attack: 5, defense: 3, weakness: .scholarship)

    var activeMember: PartyMember {
        party[selectedMemberIndex]
    }

    func masterySummary(for member: PartyMember) -> String? {
        guard let domain = member.masterDomain else { return nil }
        let masteredCount = member.masteredDomains.isEmpty ? 1 : member.masteredDomains.count
        let masteredList = member.masteredDomains.isEmpty
            ? domain.title
            : member.masteredDomains.map(\.title).sorted().joined(separator: ", ")
        return "\(domain.masteryTitle): \(domain.masteryBlurb) (\(masteredCount) mastered: \(masteredList))"
    }

    private func warfareMasterBonus(for member: PartyMember) -> Int {
        member.hasMastered(.warfare) ? 2 : 0
    }

    private func deceptionMitigation(for member: PartyMember) -> Int {
        member.hasMastered(.deception) ? 1 : 0
    }

    private func leadershipRestBonus(for member: PartyMember) -> Int {
        member.hasMastered(.leadership) ? 4 : 0
    }

    private func craftsmanshipSupplyBonus(for member: PartyMember) -> Int {
        member.hasMastered(.craftsmanship) ? 2 : 0
    }

    private func enchantmentPulseBonus(for member: PartyMember) -> Int {
        member.hasMastered(.enchantment) ? 2 : 0
    }

    private func recordMastery(for memberIndex: Int, domain: Domain) {
        var member = party[memberIndex]
        member.domains[domain] = 10
        member.masterDomain = domain
        member.masteredDomains.insert(domain)
        party[memberIndex] = member
    }

    private var masteredDomains: Set<Domain> {
        Set(party.flatMap { member -> [Domain] in
            if !member.masteredDomains.isEmpty {
                return Array(member.masteredDomains)
            }
            if let masterDomain = member.masterDomain {
                return [masterDomain]
            }
            return []
        })
    }

    private var isMasterhoodComplete: Bool {
        masteredDomains.count == Domain.allCases.count
    }

    private func updateEndgameIfNeeded() {
        guard isMasterhoodComplete else { return }
        screen = .ending
        message = "Masterhood achieved. The ruins yield their final lesson."
        currentEncounter = nil
        currentEnemy = nil
        currentOption = nil
        rewardChoices = []
        rewardText = "The full circle of mastery is complete."
    }

    @Published var position = CGPoint(x:24.5,y:33.5)
    @Published var battle: Tactics?
    private var locations: [String:CGPoint] = [:]
    var field:Field { Field.regions[MapLayer.allCases.firstIndex(of:mapLayer) ?? 0] }
    @Published var progress = ExplorationProgress()
    @Published var patrols:[Patrol] = []
    @Published var dialogue:String?
    var localName:String {mapLayer == .outerRuins ? "Pip" : mapLayer == .floodedHall ? "Ona" : "Venn"}
    var order:[String] {
        switch mapLayer {
        case .outerRuins: return ["Amber","Blue","Rose"]
        case .floodedHall: return ["Blue","Rose","Amber"]
        case .innerSanctum: return ["Rose","Amber","Blue"]
        }
    }
    var riddle:String {
        let clues = ["Amber":"honey in a hive","Blue":"the deep sea","Rose":"a blushing cheek"]
        let words = order.map {clues[$0] ?? $0}
        return "\(localName): Three lamps just north of me unlock the chest. First, the color of \(words[0]). Then \(words[1]). Last, \(words[2])."
    }
    var lights:Int {progress.lit[field.name] ?? 0}
    func key(_ site:Site) -> String {"\(field.name).\(site.id)"}
    func resetGuards() {
        patrols = field.sites.filter { $0.kind == "Hoard" && !progress.defeated.contains(key($0)) }.map { Patrol($0) }
    }
    func tickGuards(_ dt:CGFloat) {
        guard screen == .exploration, dialogue == nil else {return}
        var guards = patrols
        for i in guards.indices {
            if guards[i].tick(dt,player:position,field:field) {
                progress.fighting = key(guards[i].home)
                currentOption = nil;currentEncounter = nil
                pendingDomainGain = DomainGain(memberIndex:selectedMemberIndex,domain:enemy.weakness)
                beginCombat(enemy:enemy);return
            }
        }
        patrols = guards
    }
    var nearby:Site? {
        field.sites.filter { $0.distance(position) < 1.75 }.min { $0.distance(position) < $1.distance(position) }
    }
    private func restorePosition() { position = field.restored(locations[mapLayer.rawValue]) }
    // Namespaced discovery entries share the existing per-save location store.
    private func cacheKey(_ site:Site) -> String { "cache.\(field.name).\(Int(site.x)+48*Int(site.y))" }
    func opened(_ site:Site) -> Bool {(site.kind == "Cache" && locations[cacheKey(site)] != nil) || progress.claimed.contains(key(site))}
    func interact() {
        guard screen == .exploration, let site = nearby else {return}
        switch site.kind {
        case "Local": dialogue = lights == 3 ? "\(localName): The three lamps sing together. The chest between them is yours." : riddle
        case "Amber", "Blue", "Rose":
            let n = progress.light(site.kind,in:field.name,order:order)
            dialogue = n == 0 ? "The lamps go dark. Ask \(localName) for the order." : n == 3 ? "The chest clicks open." : "\(site.kind) glows. \(n) of 3 lamps lit."
            persist()
        case "Hoard", "Vault":
            if opened(site) {return}
            if site.kind == "Vault" && lights < 3 {dialogue = "Three lamps hold the lock. Talk to \(localName) just south of here.";return}
            if site.kind == "Hoard" && !progress.defeated.contains(key(site)) {dialogue = "The sentry carries the key. Get close to start a battle.";return}
            let effect:CardEffect = site.kind == "Vault" ? .arcanePulse : (site.id % 2 == 0 ? .shieldChant : .shadowSlip)
            cardStash.append(Card(effect:effect));progress.claimed.insert(key(site))
            dialogue = "Found \(effect.title)! Equip it in Party & Deck."
            persist()
        case "Cache":
            guard !opened(site), supplyCharges < 3 else {return}
            locations[cacheKey(site)] = position
            supplyCharges += 1
            persist()
        case "Rune": pickEncounter()
        case "Camp": openCamp()
        case "Gate": advanceMapLayer()
        case "Back":
            locations[mapLayer.rawValue] = position
            mapLayer = mapLayer == .innerSanctum ? .floodedHall : .outerRuins
            restorePosition();persist()
        case "Warp":
            if let other = field.sites.first(where: {$0.kind == "Warp" && $0.id != site.id}) {
                position = CGPoint(x:other.x,y:other.y);persist()
            }
        case "Duel", "Boss":
            currentOption = nil;currentEncounter = nil
            let foe = site.kind == "Boss" ? bossEnemy : enemy
            pendingDomainGain = DomainGain(memberIndex:selectedMemberIndex,domain:foe.weakness)
            beginCombat(enemy:foe)
        default: break
        }
    }
    func returnToMap() {
        pendingDomainGain = nil
        continueExploring()
    }
    @Published private(set) var savedRegion:String?
    var hasSaveData:Bool { UserDefaults.standard.data(forKey:Self.saveKey) != nil }
    private func refreshSave() {
        savedRegion = Self.loadSnapshot()?.mapLayer.title
    }
    func saveAndExit() {
        persist()
        refreshSave()
        screen = .title
    }
    func resumeGame() {
        guard let saved = Self.loadSnapshot() else { savedRegion = nil; return }
        dialogue = nil
        restore(from:saved)
    }
    static func candidates() -> [PartyMember] {
        let extra = [
            PartyMember(name:"Rowan",domains:[.leadership:5,.warfare:3,.deception:1],equippedCards:[Card(effect:.shieldChant),Card(effect:.bladeBurst)],masterDomain:nil),
            PartyMember(name:"Iris",domains:[.enchantment:5,.scholarship:3,.leadership:1],equippedCards:[Card(effect:.arcanePulse),Card(effect:.fieldMend)],masterDomain:nil),
            PartyMember(name:"Flint",domains:[.craftsmanship:5,.deception:3,.warfare:1],equippedCards:[Card(effect:.tinkersEdge),Card(effect:.shadowSlip)],masterDomain:nil)
        ]
        return startingParty + extra
    }
    static func draft() -> [PartyMember] {
        Array(candidates().shuffled().prefix(3))
    }
    static func lineup(_ hero:PartyMember) -> (party:[PartyMember],slot:Int) {
        var members = startingParty
        let slot = ["Rowan":0,"Iris":1,"Flint":2][hero.name] ?? members.firstIndex(where:{$0.name == hero.name}) ?? 0
        members[slot] = hero
        return (members,slot)
    }
    func startGame(leader:PartyMember? = nil) {
        progress = ExplorationProgress();dialogue = nil;locations = [:]; battle = nil; selectedMemberIndex = 0
        position = CGPoint(x:24.5,y:33.5)
        party = Self.startingParty
        if let hero = leader {
            let lineup = Self.lineup(hero)
            party = lineup.party
            selectedMemberIndex = lineup.slot
        }
        cardStash = Self.startingCardStash
        mapLayer = .outerRuins
        currentEncounter = nil
        currentEnemy = nil
        currentOption = nil
        rewardText = ""
        rewardChoices = []
        lastRoll = 0
        combatPhase = .playerTurn
        enemyHP = 0
        partyHP = 24
        combatLog = "Take your turn."
        pendingDomainGain = nil
        supplyCharges = 1
        selectedCardIndex = 0
        screen = .exploration
        message = "You enter the Ruins of Old Pass."
        persist()
    }

    func pickEncounter() {
        currentEncounter = encounterByLayer[mapLayer]?.randomElement()
        screen = .interaction
        message = currentEncounter?.title ?? "You found something interesting."
        persist()
    }

    func openCardManager() {
        screen = .cards
        message = "Manage the party's loadouts."
        persist()
    }

    func openCamp() {
        screen = .camp
        message = "Set up camp and spend supplies."
        persist()
    }

    func advanceMapLayer() {
        guard let nextIndex = MapLayer.allCases.firstIndex(of: mapLayer).map({ $0 + 1 }),
              nextIndex < MapLayer.allCases.count else { return }
        locations[mapLayer.rawValue] = position
        mapLayer = MapLayer.allCases[nextIndex]
        restorePosition()
        currentEncounter = nil
        message = "\(mapLayer.title): \(mapLayer.flavor)"
        persist()
    }

    func chooseOption(_ option: EncounterOption) {
        currentOption = option
        let roll = rollValue(1...6)
        lastRoll = roll
        let member = activeMember
        let score = roll + member.value(for: option.domain)
        let success = score >= option.difficulty + 3

        rewardText = success ? option.rewardText : option.failureText
        pendingDomainGain = DomainGain(memberIndex: selectedMemberIndex, domain: option.domain)

        if success {
            if coinFlipValue() {
                beginCombat(enemy: coinFlipValue() ? bossEnemy : enemy)
                message = currentEnemy.map { "\($0.name) emerges." } ?? "An enemy emerges."
            } else {
                prepareRewards(preferredDomain: option.domain)
                screen = .rewards
                message = "The encounter resolves."
            }
        } else {
            prepareRewards(preferredDomain: option.domain)
            screen = .rewards
            message = "The attempt fails, but the story continues."
        }

        persist()
    }

    func beginCombat(enemy encounterEnemy: Enemy? = nil) {
        let chosenEnemy = encounterEnemy ?? self.enemy
        currentEnemy = chosenEnemy
        enemyHP = chosenEnemy.hp
        partyHP = 24
        battle = Tactics(party,chosenEnemy,supplyCharges)
        combatPhase = .playerTurn
        screen = .combat
        message = chosenEnemy.name
        persist()
    }
    func resolve(_ next:Tactics) {
        guard screen == .combat else {return}
        battle = next
        supplyCharges = next.supply
        partyHP = next.allies.reduce(0) { $0 + $1.hp }
        enemyHP = next.foes.reduce(0) { $0 + $1.hp }
        combatLog = next.log
        if next.won || next.lost {
            if progress.fighting != nil {
                progress.finish(next.won)
                if !next.won {position = field.restored(nil)}
            }
            combatPhase = next.won ? .victory : .defeat
            message = next.won ? "The line holds" : "The party regroups"
            rewardText = next.won ? "All fronts cleared in \(next.beat) beats." : "Defeated. Return to camp to prepare."
            rewardChoices = []
            if next.won { prepareRewards(preferredDomain:pendingDomainGain?.domain) }
            else { pendingDomainGain = nil;partyHP = 1 }
            battle = nil;screen = .rewards
        }
        persist()
    }

    func switchMember() {
        selectedMemberIndex = (selectedMemberIndex + 1) % party.count
        selectedCardIndex = 0
        persist()
    }

    func equipCard(_ card: Card) {
        let memberIndex = selectedMemberIndex
        guard cardStash.contains(card), party[memberIndex].equippedCards.count < party[memberIndex].cardSlots else {
            return
        }

        party[memberIndex].equippedCards.append(card)
        cardStash.removeAll { $0 == card }
        persist()
    }

    func unequipCard(_ card: Card) {
        let memberIndex = selectedMemberIndex
        guard let cardIndex = party[memberIndex].equippedCards.firstIndex(of: card) else { return }

        party[memberIndex].equippedCards.remove(at: cardIndex)
        cardStash.append(card)
        persist()
    }

    func trainAtCamp(_ domain: Domain) {
        guard supplyCharges > 0 else { return }
        supplyCharges -= 1

        var member = party[selectedMemberIndex]
        var value = member.domains[domain, default: 0]
        value = min(value + 1, 10)
        member.domains[domain] = value
        if value == 10 {
            recordMastery(for: selectedMemberIndex, domain: domain)
            member = party[selectedMemberIndex]
        }
        party[selectedMemberIndex] = member
        rewardText = value == 10 ? "\(member.name) becomes Master of \(domain.title)." : "\(member.name) trains in \(domain.title)."
        updateEndgameIfNeeded()
        persist()
    }

    func restAtCamp() {
        guard supplyCharges > 0 else { return }
        supplyCharges -= 1
        let heal = 8 + leadershipRestBonus(for: activeMember)
        partyHP = min(24, partyHP + heal)
        rewardText = "The party rests and recovers \(heal) HP."
        persist()
    }

    func applyProgression() {
        claimReward(.domainGain)
    }

    func continueExploring() {
        currentEncounter = nil
        currentEnemy = nil
        currentOption = nil
        rewardText = ""
        battle = nil
        rewardChoices = []
        message = "Choose the next path through the ruins."
        screen = .exploration
        persist()
    }

    func saveGame() {
        persist()
    }

    func clearSave() {
        savedRegion = nil
        UserDefaults.standard.removeObject(forKey: Self.saveKey)
    }

    func claimReward(_ kind: RewardKind) {
        switch kind {
        case .domainGain:
            guard let gain = pendingDomainGain else {
                screen = .progression
                rewardChoices = []
                persist()
                return
            }
            var member = party[gain.memberIndex]
            var value = member.domains[gain.domain, default: 0]
            value = min(value + 1, 10)
            member.domains[gain.domain] = value

            if value == 10 {
                recordMastery(for: gain.memberIndex, domain: gain.domain)
                member = party[gain.memberIndex]
            }

            party[gain.memberIndex] = member
            rewardText = value == 10 ? "\(member.name) becomes Master of \(gain.domain.title)." : "\(member.name) grows in \(gain.domain.title)."
            screen = .progression
            updateEndgameIfNeeded()
        case .cardReward:
            let rewardDomain = pendingDomainGain?.domain ?? currentEnemy?.weakness ?? .scholarship
            cardStash.append(Card(effect: rewardCardEffect(for: rewardDomain, isBoss: currentEnemy?.name == bossEnemy.name)))
            rewardText = "A new card joins the stash."
            screen = .progression
        case .supplyBoost:
            supplyCharges = min(3, supplyCharges + 1)
            rewardText = "The party secures extra supplies."
            screen = .exploration
        }

        pendingDomainGain = nil
        rewardChoices = []
        persist()
    }

    private func persist() {
        guard screen != .title else {return}
        var snapshot = GameSnapshot(
            screen: screen,
            selectedMemberIndex: selectedMemberIndex,
            selectedCardIndex: selectedCardIndex,
            message: message,
            currentEncounter: currentEncounter,
            currentEnemy: currentEnemy,
            currentOption: currentOption,
            rewardText: rewardText,
            lastRoll: lastRoll,
            combatPhase: combatPhase,
            enemyHP: enemyHP,
            partyHP: partyHP,
            combatLog: combatLog,
            rewardChoices: rewardChoices,
            pendingDomainGain: pendingDomainGain,
            supplyCharges: supplyCharges,
            mapLayer: mapLayer,
            cardStash: cardStash,
            party: party
        )

        locations[mapLayer.rawValue] = position
        snapshot.exploration = progress
        snapshot.locations = locations
        snapshot.battle = battle
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
    }

    private static func loadSnapshot() -> GameSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else { return nil }
        guard let snapshot = try? JSONDecoder().decode(GameSnapshot.self, from: data),
              snapshot.screen != .title, snapshot.party.count == 3,
              snapshot.party.indices.contains(snapshot.selectedMemberIndex) else {return nil}
        return snapshot
    }

    private func restore(from snapshot: GameSnapshot) {
        screen = snapshot.screen
        selectedMemberIndex = snapshot.selectedMemberIndex
        selectedCardIndex = snapshot.selectedCardIndex
        message = snapshot.message
        currentEncounter = snapshot.currentEncounter
        currentEnemy = snapshot.currentEnemy
        currentOption = snapshot.currentOption
        rewardText = snapshot.rewardText
        lastRoll = snapshot.lastRoll
        combatPhase = snapshot.combatPhase
        enemyHP = snapshot.enemyHP
        partyHP = snapshot.partyHP
        combatLog = snapshot.combatLog
        rewardChoices = snapshot.rewardChoices
        pendingDomainGain = snapshot.pendingDomainGain
        supplyCharges = snapshot.supplyCharges
        progress = snapshot.exploration
        locations = snapshot.locations
        mapLayer = snapshot.mapLayer
        restorePosition()
        cardStash = snapshot.cardStash
        party = snapshot.party
        battle = snapshot.battle
        battle?.addItemsIfMissing()
        if screen == .combat && battle == nil {
            if let foe = currentEnemy {battle = Tactics(party,foe,supplyCharges);partyHP = 24}
            else {screen = .exploration}
        }
        updateEndgameIfNeeded()
    }

    private func prepareRewards(preferredDomain: Domain?) {
        let domain = preferredDomain ?? (activeMember.value(for: .scholarship) >= 5 ? .scholarship : .warfare)
        let isBoss = currentEnemy?.name == bossEnemy.name
        let cardTitle = isBoss ? "Take a Relic Card" : "Take a New Card"
        let supplyTitle = isBoss ? "Stock Supplies" : "Take Supplies"
        rewardChoices = [
            RewardOption(
                title: "Train \(domain.title)",
                details: "Increase the active reward domain by 1.",
                kind: .domainGain
            ),
            RewardOption(
                title: cardTitle,
                details: isBoss ? "Add a stronger tactical card to the stash." : "Add a tactical card to the stash.",
                kind: .cardReward
            ),
            RewardOption(
                title: supplyTitle,
                details: isBoss ? "Gain one supply charge and push deeper." : "Gain one supply charge.",
                kind: .supplyBoost
            )
        ]
    }

    private func rewardCardEffect(for domain: Domain, isBoss: Bool) -> CardEffect {
        if isBoss {
            switch domain {
            case .warfare: return .bladeBurst
            case .scholarship: return .arcanePulse
            case .deception: return .shadowSlip
            case .leadership: return .shieldChant
            case .enchantment: return .arcanePulse
            case .craftsmanship: return .fieldMend
            }
        }

        switch domain {
        case .warfare: return .bladeBurst
        case .scholarship: return .arcanePulse
        case .deception: return .shadowSlip
        case .leadership: return .shieldChant
        case .enchantment: return .arcanePulse
        case .craftsmanship: return .tinkersEdge
        }
    }
}
