import SwiftUI
import AVFoundation

struct ContentView: View {
    @Environment(\.verticalSizeClass) private var vertical
    @EnvironmentObject private var game: GameState

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.1, green: 0.05, blue: 0.15), Color(red: 0.25, green: 0.15, blue: 0.35)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea().allowsHitTesting(false)

            VStack(spacing: vertical == .compact ? 2 : 8) {
                if game.screen != .title {
                    HStack {
                        if game.screen != .exploration && game.screen != .ending {
                            Button("‹ Map") {
                                if [.combat, .rewards].contains(game.screen) { confirmExit = true }
                                else { game.returnToMap() }
                            }
                        }
                        Spacer()
                        Button("Save & Title") { page = .home; game.saveAndExit() }
                    }
                    .buttonStyle(.bordered).controlSize(vertical == .compact ? .regular : .large).tint(.mint).padding(.horizontal).zIndex(3)
                }
                if game.screen == .exploration {
                    WorldView()
                } else if game.screen == .combat, let f = game.battle {
                    BattleView(fight:f).padding(.horizontal,10)
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            if game.screen != .combat && game.screen != .cards && (game.screen != .title || page == .home || page == .intro) {header}
                            switch game.screen {
                            case .title: titleScreen
                            case .cards: FormationView()
                            case .camp: campScreen
                            case .interaction: interactionScreen
                            case .combat: EmptyView()
                            case .rewards: rewardsScreen
                            case .progression: progressionScreen
                            case .ending: endingScreen
                            case .exploration: EmptyView()
                            }
                        }.padding()
                    }.id(game.screen.rawValue + String(describing:page))
                }
            }
        }
        .preferredColorScheme(.dark)
        .confirmationDialog("Leave this encounter and forfeit its reward?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Leave for map", role: .destructive) { game.returnToMap() }
            Button("Stay", role: .cancel) {}
        }
    }

    @State private var confirmExit = false

    private var openingArt: some View {
        Image("MoonGate").resizable().interpolation(.none).scaledToFit()
            .frame(maxWidth: 480, maxHeight: 210)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .accessibilityLabel("A hooded explorer in moonlit ruins")
    }

    private var header: some View {
        VStack(spacing: 8) {
            if game.screen == .title { openingArt }
            Text("Masterhood")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .purple.opacity(0.8), radius: 5, x: 0, y: 3)
            Text(game.screen == .title ? "The Ruins of Old Pass" : game.message)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private enum Page {case home, intro, pick, settings}
    @State private var page = Page.home
    @State private var choices:[PartyMember] = []
    @State private var selected:PartyMember?
    @State private var replaceSave = false
    @AppStorage("masterhood.trail") private var trail = false
    @AppStorage("masterhood.speed") private var speed = 1.0

    private func begin(_ hero:PartyMember) {
        page = .home
        selected = nil
        game.startGame(leader:hero)
    }
    private func choose() {
        choices = GameState.draft()
        selected = choices.first
        page = .pick
    }
    private var titleScreen:some View {
        VStack(spacing:14) {
            switch page {
            case .home:
                if let region = game.savedRegion {
                    Button("Continue · " + region) {game.resumeGame()}.buttonStyle(PrimaryButtonStyle())
                }
                Button("Start") {page = .intro}.buttonStyle(PrimaryButtonStyle())
                Button {page = .settings} label: {Label("Settings",systemImage:"gearshape").frame(maxWidth:.infinity)}
                    .buttonStyle(.bordered).controlSize(.large)
            case .intro:
                card {
                    HStack {
                        Text("The road to Old Pass").font(.title2.bold())
                        Spacer(); Button("Skip") {choose()}
                    }
                    Text("The lamps of Old Pass have gone dark. Beyond the flooded halls, the Warden guards the last gate.")
                    Text("Lead three travelers through the ruins. Follow the trails, solve riddles and battle sentries for new skills. Train each traveler to master one of six disciplines.")
                }
                Button("Choose a leader") {choose()}.buttonStyle(PrimaryButtonStyle())
            case .pick:
                Text("Choose your leader").font(.title.bold())
                Text("Tap a hero to compare automatic attacks and preview skills. Choose below when ready.").font(.subheadline).foregroundStyle(.secondary)
                ForEach(choices) { hero in heroRow(hero) }
                if let hero = selected {profile(hero)}
            case .settings:
                card {
                    Text("Settings").font(.title.bold())
                    Toggle("Show the gold trail",isOn:$trail)
                    Text("Follow a route to the next gate or boss.").font(.caption).foregroundStyle(.secondary)
                    Divider()
                    Text("Walking speed")
                    Picker("Walking speed",selection:$speed) {
                        Text("Relaxed").tag(0.75);Text("Normal").tag(1.0);Text("Fast").tag(1.25)
                    }.pickerStyle(.segmented)
                }
            }
            if page != .home {
                Button("Back to menu") {page = .home;selected = nil}.buttonStyle(.bordered).controlSize(.large)
            }
        }.confirmationDialog("Replace your saved game?",isPresented:$replaceSave,titleVisibility:.visible) {
            Button("Replace save and start",role:.destructive) {if let hero = selected {begin(hero)}}
            Button("Keep current save",role:.cancel) {}
        } message: {Text("Starting with \(selected?.name ?? "this leader") replaces your current journey. This cannot be undone.")}
    }
    private func role(_ hero:PartyMember) -> (String,String) {
        switch hero.name {
        case "Ellio": return ("Striker", "Hits hardest on automatic attacks. Shield the front line between swings. Neither skill heals lost HP.")
        case "Rowan": return ("Protector", "Gives more guard than Ellio but deals less damage. Protect a vulnerable ally before a big hit.")
        case "Lilas": return ("Healer", "Can heal, hit a group or replenish supplies. Rely on Ellio for heavy single-target damage.")
        case "Iris": return ("Battle mage", "Combines group damage with healing and hits harder automatically than Lilas. Gives up the supply skill.")
        case "Guide": return ("Disruptor", "Attacks often and can delay a dangerous enemy. Starts with one skill and room to equip another.")
        default: return ("Field engineer", "Trades some automatic damage for supplies and control. Delay an attacker to buy time for a heal.")
        }
    }
    private func heroRow(_ hero:PartyMember) -> some View {
        let unit = Tactics.fighter(hero,at:GameState.lineup(hero).slot)
        let active = selected?.id == hero.id
        return Button {selected = hero} label: {
            HStack(spacing:10) {
                HeroPixel(index:HeroPixel.portrait(hero.name)).frame(width:42,height:42)
                VStack(alignment:.leading,spacing:4) {
                    Text(hero.name + " · " + role(hero).0).bold()
                    Text("\(unit.hp) HP  ·  \(unit.power) damage every \(unit.period) turns").font(.subheadline).monospacedDigit()
                }
                Spacer(minLength:0)
                Image(systemName:active ? "checkmark.circle.fill" : "circle").foregroundStyle(active ? Color.mint : Color.secondary)
            }.multilineTextAlignment(.leading).padding(12)
                .background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
                .overlay(RoundedRectangle(cornerRadius:16).stroke(active ? Color.mint : Color.clear,lineWidth:2))
        }.buttonStyle(.plain).accessibilityValue(active ? "Previewing" : "Preview")
    }
    private func profile(_ hero:PartyMember) -> some View {
        let lineup = GameState.lineup(hero)
        let names = lineup.party.filter {$0.id != hero.id}.map { $0.name }.joined(separator:" and ")
        return VStack(spacing:14) {
            card {
                Text("Leading with " + hero.name).font(.title3.bold())
                Text(role(hero).1)
                Text("Companions: " + names).font(.subheadline.bold()).foregroundStyle(.mint)
                Divider()
                Text("Starting skills · \(hero.equippedCards.count)/\(hero.cardSlots) equipped").font(.headline)
                Text("Play one ready skill before automatic attacks. Each play costs one turn.").font(.subheadline).foregroundStyle(.secondary)
                ForEach(hero.equippedCards) { skill in
                    let move = MoveCard(skill.effect,lineup.slot,hero)
                    VStack(alignment:.leading,spacing:4) {
                        Text(skill.effect.title).bold().foregroundStyle(.mint)
                        Text(move.previewText).font(.subheadline)
                    }.padding(.vertical,3)
                }
            }
            card {
                Text("Domain levels").font(.headline)
                Text("Your active hero adds the matching level to encounter rolls. You can switch heroes while exploring.").font(.subheadline)
                ForEach(Domain.allCases) { domain in
                    HStack {
                        Text(domain.title);Spacer()
                        Text("\(hero.value(for:domain))/10").monospacedDigit().bold()
                    }.font(.subheadline)
                }
            }
            Button("Choose " + hero.name) {
                if game.hasSaveData {replaceSave = true} else {begin(hero)}
            }.buttonStyle(PrimaryButtonStyle())
        }.fixedSize(horizontal:false,vertical:true)
    }

    private var campScreen: some View {
        VStack(spacing: 14) {
            card {
                Text("Camp")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text("Spend supplies to train a domain or recover the party before pushing deeper.")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 15, design: .rounded))
            }

            partyRow

            card {
                let member = game.party[game.selectedMemberIndex]
                Text(member.name)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                if let mastery = game.masterySummary(for: member) {
                    Text(mastery)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text("Supplies: \(game.supplyCharges)")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
                Text("Party HP: \(game.partyHP)")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                ForEach(Domain.allCases) { domain in
                    Button {
                        game.trainAtCamp(domain)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Train \(domain.title)")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                            Text("Improve the active member's \(domain.title.lowercased()) by 1.")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(ChoiceButtonStyle())
                    .disabled(game.supplyCharges == 0)
                }
            }

            Button("Rest Party") {
                game.restAtCamp()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(game.supplyCharges == 0)

            HStack(spacing: 10) {
                Button("Back to Explore") {
                    game.continueExploring()
                }
                .buttonStyle(PrimaryButtonStyle())

                Button("Next Member") {
                    game.switchMember()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var interactionScreen: some View {
        VStack(spacing: 14) {
            if let encounter = game.currentEncounter {
                card {
                    Text(encounter.title)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(encounter.flavor)
                        .foregroundStyle(.secondary)
                        .font(.system(size: 15, design: .rounded))
                        .padding(.top, 4)
                }

                ForEach(encounter.options) { option in
                    Button {
                        game.chooseOption(option)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(option.title)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                            Text("\(option.domain.title) vs \(option.difficulty) | \(option.domain.shortBlurb)")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(ChoiceButtonStyle())
                }
            }
        }
    }

    private var rewardsScreen: some View {
        VStack(spacing: 14) {
            card {
                Text("Resolution")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(game.rewardText)
                    .font(.system(size: 16, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                Text("Roll: \(game.lastRoll)")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }

            VStack(spacing: 10) {
                ForEach(game.rewardChoices) { choice in
                    Button {
                        game.claimReward(choice.kind)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(choice.title)
                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                            Text(choice.details)
                                .font(.system(size: 13, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(ChoiceButtonStyle())
                }
            }

            Button("Skip to Progression") {
                game.applyProgression()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var progressionScreen: some View {
        VStack(spacing: 14) {
            card {
                Text("Progression")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text("The party gets stronger and closer to Masterhood.")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 15, design: .rounded))
            }

            ForEach(game.party.indices, id: \.self) { index in
                let member = game.party[index]
                card {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(member.name)
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                            if let master = member.masterDomain {
                                Text("Master of \(master.title)")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                Text("\(master.masteryTitle): \(master.masteryBlurb)")
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("No Master domain yet")
                                    .font(.system(size: 14, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }

                    Text("Card Slots: \(member.cardSlots) | Equipped: \(member.equippedCards.count)")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(.secondary)

                    if !member.equippedCards.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(member.equippedCards) { card in
                                Text("- \(card.effect.title) - \(card.effect.domain.title)")
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                        ForEach(Domain.allCases) { domain in
                            let value = member.value(for: domain)
                            Text("\(domain.title): \(value)")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(value == 10 ? Color.green.opacity(0.18) : Color.white.opacity(0.55))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
            }

            Button("Continue Exploring") {
                game.continueExploring()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var endingScreen: some View {
        VStack(spacing: 14) {
            card {
                Text("Masterhood Achieved")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                Text("Every domain in the party has been mastered.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(game.message)
                    .font(.system(size: 16, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }

            ForEach(game.party) { member in
                card {
                    Text(member.name)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    let names = member.masteredDomains.map { $0.title }.sorted().joined(separator: ", ")
                    Text("Mastered: " + names)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

            Button("Begin New Run") {
                game.saveAndExit();page = .intro
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var partyRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(game.party.indices, id: \.self) { index in
                    let member = game.party[index]
                    VStack(alignment: .leading, spacing: 4) {
                        Text(member.name)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text(index == game.selectedMemberIndex ? "Active" : "Reserve")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(minWidth: 120, alignment: .leading)
                    .background(index == game.selectedMemberIndex ? Color.black.opacity(0.08) : Color.white.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }

    @ViewBuilder
    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: 5)
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(red: 0.17, green: 0.21, blue: 0.27))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(red: 0.17, green: 0.21, blue: 0.27))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.black.opacity(0.08), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

private struct ChoiceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(14)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.2), radius: 6)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
