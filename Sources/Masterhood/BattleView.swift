import SwiftUI
private struct Sigil:View {
    let card:MoveCard
    let owner:String
    var selected = false
    var body:some View {
        let tint:Color = [.orange,.cyan,.mint][card.owner]
        let symbols:[CardEffect:String] = [.bladeBurst:"bolt.fill",.shieldChant:"shield.fill",.shadowSlip:"moon.stars.fill",.fieldMend:"heart.fill",.arcanePulse:"sparkles",.tinkersEdge:"gearshape.fill"]
        return VStack(spacing:4) {
            Text(owner.uppercased()).font(.caption2.bold()).foregroundStyle(tint)
            Image(systemName:symbols[card.effect] ?? "star").font(.title).foregroundStyle(tint).shadow(color:tint,radius:6)
            Text(card.effect.title).font(.caption.bold())
            Text(card.description).font(.caption2).foregroundStyle(.white.opacity(0.85))
        }.lineLimit(1).minimumScaleFactor(0.6).padding(5).frame(maxWidth:.infinity,minHeight:104)
            .background(LinearGradient(colors:[tint.opacity(0.32),.black.opacity(0.6)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? .yellow : tint.opacity(0.6),lineWidth:selected ? 3 : 1))
            .offset(y:selected ? -5 : 0)
    }
}
private struct HeroCard:View {
    let unit:Fighter
    let member:PartyMember
    let ready:[CardEffect]
    let focused:Bool
    var body:some View {
        let tint:Color = [Color.orange,.purple,.mint][unit.hero]
        return VStack(spacing:3) {
            Text(unit.name).font(.headline.bold())
            HeroPixel(index:HeroPixel.portrait(unit.name)).frame(width:43,height:43).shadow(color:tint,radius:6)
            Text("♥ \(unit.hp)   ⚔ \(unit.power)   ◆ \(unit.shield)").font(.caption.bold())
            Text(unit.hp == 0 ? "Down" : unit.clock == 1 ? "Attacks now" : "In \(unit.clock) turns").font(.caption2.bold()).foregroundStyle(.yellow)
            Divider()
            ForEach(member.equippedCards) { c in
                let active = ready.contains(c.effect)
                Text((active ? "● " : "") + c.effect.title).font(.caption2.bold()).foregroundStyle(active ? .white : .white.opacity(0.55))
            }
            if member.equippedCards.isEmpty {Text("Auto only").font(.caption2)}
            Spacer(minLength:0)
        }.lineLimit(1).minimumScaleFactor(0.6).padding(5).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[tint.opacity(0.5),.black.opacity(0.85)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).stroke(focused ? .yellow : tint,lineWidth:focused ? 3 : 1))
            .contentShape(Rectangle()).opacity(unit.hp == 0 ? 0.48 : 1)
    }
}
struct BattleView:View {
    @State private var focus:Int?
    @EnvironmentObject var game:GameState
    let fight:Tactics
    @State private var choice:Int?
    @State private var moving:Int?
    @State private var pending:Tactics?
    @State private var help = false
    private var card:MoveCard? {
        guard let n = choice, fight.hand.indices.contains(n) else {return nil}
        return fight.hand[n]
    }
    private var instruction:String {
        if let c = card {
            if c.effect == .shadowSlip && fight.beat == 0 {return "Tap Wisp to delay its attack."}
            return c.friendly ? "Tap a gold hero to help them." : "Tap a gold enemy to preview the hit."
        }
        if moving != nil {return "Tap a gold position to move for free."}
        if fight.beat == 0, let first = fight.hand.first, first.effect == .shadowSlip {return "Tap \(game.party[first.owner].name), then Shadow Slip to stop Wisp."}
        return fight.hand.isEmpty ? "No cards equipped. Wait to let your heroes attack." : "Tap a hero. ● means a skill is ready."
    }
    private var forecast:String {
        var f = fight; f.advance("Next")
        return f.log == "Next" ? "No automatic attacks this turn" : f.log
    }
    private func clear() {choice = nil;moving = nil;pending = nil;focus = nil}
    private func preview(_ action:(inout Tactics)->Void) {
        var next = fight;action(&next);pending = next
    }
    private func tap(_ index:Int,_ enemy:Bool) {
        if let c = choice {preview {$0.play(c,on:index)};return}
        guard !enemy else {return}
        if let from = moving {
            if index != from {var next = fight;next.move(from,to:index);game.resolve(next)}
            clear()
        } else {focus = index}
    }
    private func slot(_ index:Int,_ enemy:Bool) -> some View {
        let team = enemy ? fight.foes : fight.allies
        let unit = team.indices.contains(index) ? team[index] : Tactics.vacancy
        let alive = unit.hp > 0
        let valid = card.map { $0.friendly != enemy && alive } ?? (!enemy && (alive || moving != nil))
        let glow = valid && (moving != nil || card != nil)
        let tint:Color = enemy ? .pink : .mint
        let attackers = enemy ? fight.allies : fight.foes
        let threatened = alive && attackers.indices.contains { n in
            attackers[n].hp > 0 && attackers[n].clock == 1 && fight.target(n,in:team) == index
        }
        let outline:Color = glow ? .yellow : threatened ? .orange : tint.opacity(0.55)
        let symbol = unit.name == "Wisp" ? "flame.fill" : unit.name == "Briar" ? "leaf.fill" : "crown.fill"
        return Button { tap(index,enemy) } label: {
            VStack(spacing:2) {
                if alive {
                    Text(unit.name).font(.caption.bold())
                    if enemy {Image(systemName:symbol).foregroundStyle(tint).frame(height:26)}
                    else {HeroPixel(index:HeroPixel.portrait(unit.name)).frame(width:26,height:26)}
                    Text("♥ \(unit.hp)  ⚔ \(unit.power)" + (unit.shield > 0 ? " ◆\(unit.shield)" : "")).font(.caption.bold()).monospacedDigit()
                    Text(unit.clock == 1 ? "Hits now" : "In \(unit.clock)").font(.caption2.bold()).monospacedDigit()
                        .foregroundStyle(unit.clock == 1 ? Color.black : tint)
                        .padding(.horizontal,6).background(unit.clock == 1 ? Color.yellow : Color.clear,in:Capsule())
                } else {Text(glow ? "Move here" : "—").font(.caption)}
            }.lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth:.infinity,minHeight:88)
            .background(.black.opacity(alive ? 0.74 : 0.25),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(outline,lineWidth:glow || threatened ? 2 : 1))
            .overlay(alignment:.trailing) {
                if threatened && !glow {Image(systemName:"scope").font(.caption.bold()).foregroundStyle(.orange).padding(3).background(.black,in:Circle())}
            }
            .contentShape(Rectangle())
        }.disabled(!valid || pending != nil).opacity(card != nil && !valid ? 0.55 : 1)
    }
    private func lane(_ n:Int) -> some View {
        HStack(spacing:4) {
            slot(n+1,false);slot(n,false)
            Image(systemName:"arrow.left.arrow.right").font(.caption2)
            slot(n,true);slot(n+1,true)
        }
    }
    private var board:some View {
        VStack(spacing:6) {
            HStack {
                Text("YOUR PARTY").foregroundStyle(.mint);Spacer();Text("Turn \(fight.beat+1)");Spacer();Text("ENEMIES").foregroundStyle(.pink)
            }.font(.caption.bold())
            HStack(spacing:0) {
                Text("Rear").frame(maxWidth:.infinity);Text("Front").frame(maxWidth:.infinity)
                Spacer().frame(width:20)
                Text("Front").frame(maxWidth:.infinity);Text("Rear").frame(maxWidth:.infinity)
            }.font(.caption2.bold()).foregroundStyle(.secondary)
            VStack(spacing:8) {lane(0);lane(2)}.padding(6).background {
                Image(game.field.name).resizable().scaledToFill().overlay(.black.opacity(0.32))
            }.clipShape(RoundedRectangle(cornerRadius:16))
            Text(forecast).font(.caption.bold()).foregroundStyle(.yellow).multilineTextAlignment(.center)

        }.frame(maxWidth:.infinity)
    }
    private var hand:some View {
        HStack(spacing:6) {
            ForEach(game.party.indices,id:\.self) { hero in
                if let index = fight.allies.firstIndex(where: {$0.hero == hero}) {
                    let u = fight.allies[index]
                    let ready = fight.hand.filter {$0.owner == hero}.map { $0.effect }
                    Button {focus = index} label: {
                        HeroCard(unit:u,member:game.party[hero],ready:ready,focused:focus == index || (fight.beat == 0 && ready.contains(.shadowSlip)))
                    }.disabled(u.hp == 0)
                }
            }
        }.frame(height:(game.party.map { $0.equippedCards.count }.max() ?? 0) > 3 ? 208 : 174)
    }
    private func skills(_ index:Int) -> some View {
        let u = fight.allies[index]
        let available = fight.hand.indices.filter {fight.hand[$0].owner == u.hero}
        return VStack(spacing:6) {
            Text(u.name + " · Choose a skill").font(.headline)
            if available.isEmpty { Text("No skill ready. Redraw or move this hero.").font(.caption) }
            ForEach(available,id:\.self) { n in
                let c = fight.hand[n]
                Button {choice = n;focus = nil} label:{
                    HStack {Text(c.effect.title).bold();Spacer();Text(c.description)}.font(.subheadline).frame(maxWidth:.infinity,minHeight:32)
                }.buttonStyle(.borderedProminent).tint(.teal)
            }
            Button("Move \(u.name) · Free") {moving = index;focus = nil}.buttonStyle(.bordered)
        }
    }
    private var controls:some View {
        HStack {
            if choice != nil || moving != nil || focus != nil { Button("Cancel") {clear()} }
            else {
                Button(fight.charge == 3 ? "Free redraw" : "Redraw") {preview { $0.cycle() }}.disabled(fight.hand.isEmpty)
                Button("Wait") {preview { $0.advance("Wait") }}
                Button("Aid ×\(fight.supply)") {preview { f in
                    f.supply -= 1
                    for i in f.allies.indices where f.allies[i].hp > 0 {
                        let heal = game.party[f.allies[i].hero].hasMastered(.craftsmanship) ? 5 : 3
                        f.allies[i].hp = min(8,f.allies[i].hp+heal)
                    }
                    f.advance("Party aid")
                }}.disabled(fight.supply == 0)
            }
            Button("Help") {help = true}
        }.buttonStyle(.bordered).font(.caption.bold()).frame(minHeight:44)
    }
    private func summary(_ next:Tactics) -> String {
        var lines:[String] = []
        for (old,new) in [(fight.allies,next.allies),(fight.foes,next.foes)] {
            for (a,b) in zip(old,new) where a.hp > 0 {
                if a.hp != b.hp { lines.append("\(a.name): \(a.hp) → \(b.hp) HP") }
                if a.shield != b.shield { lines.append("\(a.name): \(a.shield) → \(b.shield) guard") }
                if b.clock > a.clock-1 && a.clock > 1 && b.hp > 0 {lines.append("\(a.name) delayed")}
            }
        }
        if next.won {lines.append("Victory")};if next.lost {lines.append("Defeat")}
        if lines.isEmpty {lines.append(next.beat == fight.beat ? "Replace hand without spending a turn" : "No health lost this turn")}
        return lines.joined(separator:"  ·  ")
    }
    var body:some View {
        VStack(spacing:5) {
            ScrollView {board}
            if let next = pending {
                Text(next.log.components(separatedBy:" · ").first ?? "Preview").font(.headline)
                Text(summary(next)).multilineTextAlignment(.center).font(.subheadline)
                HStack {
                    Button("Cancel") {clear()}.buttonStyle(.bordered)
                    Button(next.beat == fight.beat ? "Draw free" : "Play • 1 turn") {clear();game.resolve(next)}.buttonStyle(.borderedProminent).tint(.teal)
                }.controlSize(.large)
            } else {
                if let index = focus {skills(index)}
                else {
                    Text(instruction).font(.subheadline.bold()).multilineTextAlignment(.center)
                    if choice == nil && moving == nil {hand}
                    else if let c = card {Text(c.effect.title + " · " + c.description).foregroundStyle(.mint)}
                }
                controls
            }
        }.buttonStyle(.plain).dynamicTypeSize(...DynamicTypeSize.large)
        .sheet(isPresented:$help) {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if fight.beat > 0 {Text("Last turn").font(.headline);Text(fight.log)}
                    Label("Expected target before your move",systemImage:"scope").foregroundStyle(.orange)
                    Text("How to fight").font(.title.bold())
                    Text("1. Tap a hero, choose a ready skill (●), then tap a gold target. Check the result and confirm. Cancel costs nothing.")
                    Text("2. Your card resolves first. Then every timer drops by one. Hits now means the unit attacks this turn. Enemies act before heroes.")
                    Text("3. Front fighters protect the rear from automatic attacks. If a lane empties, attacks cross over. Tap a hero, Move, then another position to move for free.")
                    Text("♥ Health • ⚔ Attack • ◆ Guard absorbs damage. Defeat all enemies before your party falls.")
                    Text("Ready skills refresh when all are spent. Redraw costs a turn until charged (\(fight.charge)/3). Wait advances timers. Aid spends one supply to heal standing heroes.")
                    Button("Back to battle") {help = false}.buttonStyle(.borderedProminent)
                }.padding()
            }.preferredColorScheme(.dark)
        }
    }
}
struct FormationView:View {
    @EnvironmentObject var game:GameState
    @State private var tab = "Stats"
    @State private var inspect:Card?
    private let columns = Array(repeating:GridItem(.flexible(),spacing:6),count:3)
    var body:some View {
        let i = game.selectedMemberIndex
        let p = game.activeMember
        let lineup = Tactics(game.party,game.enemy,0)
        return VStack(spacing:12) {
            Text("War council").font(.title.bold())
            HStack(spacing:6) {
                ForEach(game.party.indices,id:\.self) { k in
                    Button { game.selectedMemberIndex = k;game.saveGame() } label:{
                        HeroCard(unit:lineup.allies[k],member:game.party[k],ready:game.party[k].equippedCards.map { $0.effect },focused:k == i).frame(height:210)
                    }
                }
            }
            Picker("Hero details",selection:$tab) {
                ForEach(["Stats","Skills","Deck","Items"],id:\.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented)
            switch tab {
            case "Stats":
                let f = lineup.allies[i]
                Text(p.name + " · " + ["Vanguard","Arcanist","Scout"][i]).font(.title2.bold())
                HStack {
                    stat("Opening HP",8);stat("Power",f.power);stat("Guard",f.shield);stat("Slots",p.cardSlots)
                }
                Text("Auto-strike every \(f.period) turns. Power scales with \(["Warfare","Enchantment","Deception"][i]).")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach(Domain.allCases) { d in
                    HStack {
                        Text(d.title);Spacer()
                        if p.hasMastered(d) {Image(systemName:"seal.fill").foregroundStyle(.yellow)}
                        Text("\(p.value(for:d))/10").monospacedDigit()
                    }
                    ProgressView(value:Double(p.value(for:d)),total:10).tint(.mint)
                }
            case "Skills":
                Text("Select a domain to see its mastery bonus.").font(.caption)
                ForEach(Domain.allCases) { d in
                    DisclosureGroup {
                        VStack(alignment:.leading,spacing:6) {
                            Text(d.shortBlurb)
                            Text(d.masteryTitle).bold().foregroundStyle(.yellow)
                            Text(d.masteryBlurb)
                            ForEach(CardEffect.allCases.filter { $0.domain == d }) { e in
                                Text(e.title + " · " + MoveCard(e,i,p).description).foregroundStyle(.mint)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading).font(.subheadline)
                    } label: {
                        Text(d.title);Spacer();Text(p.hasMastered(d) ? "Master" : "\(p.value(for:d))/10")
                    }.padding(12).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                }
            case "Deck":
                Text("\(p.name) · \(p.equippedCards.count)/\(p.cardSlots) equipped").font(.headline)
                Text("Tap a card to inspect. Equipped cards from all heroes form one hand pool.").font(.caption)
                cards(p.equippedCards,p,i)
                Text("Shared deck · \(game.party.flatMap { $0.equippedCards }.count) cards").font(.headline)
                Text("Reserve · \(game.cardStash.count)")
                cards(game.cardStash,p,i)
            default:
                Label("Shared supplies ×\(game.supplyCharges)",systemImage:"bag.fill").font(.headline)
                Text("Party HP \(game.partyHP)/24")
                Text("Spend one supply at camp to train a domain or rest. In battle, Aid heals each standing hero by 3 (+2 for a crafting master) and advances a beat.").font(.subheadline)
                ForEach(CardEffect.allCases) { e in
                    let count = game.cardStash.filter { $0.effect == e }.count
                    let owners = game.party.filter { hero in hero.equippedCards.contains { $0.effect == e } }.map { $0.name }
                    VStack(alignment:.leading) {
                        Text(e.title).bold()
                        Text("Reserve ×\(count) · " + (owners.isEmpty ? "Not equipped" : owners.joined(separator:", "))).font(.caption)
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(10).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                }
                Button("Manage deck") {tab = "Deck"}.buttonStyle(.borderedProminent)
            }
        }.buttonStyle(.plain).sheet(item:$inspect) { c in
            let equipped = p.equippedCards.contains(c)
            let move = MoveCard(c.effect,i,p)
            VStack(spacing:14) {
                Text(c.effect.title).font(.title.bold())
                Text(p.name + " · " + c.effect.domain.title)
                Text(move.description).font(.headline).foregroundStyle(.mint)
                Text(c.effect.blurb).multilineTextAlignment(.center)
                if !equipped && p.equippedCards.count >= p.cardSlots { Text("Stow a card first.") }
                Button(equipped ? "Stow in reserve" : "Equip to " + p.name) {
                    if equipped {game.unequipCard(c)} else {game.equipCard(c)}
                    inspect = nil
                }.buttonStyle(.borderedProminent).disabled(!equipped && p.equippedCards.count >= p.cardSlots)
                Button("Close") {inspect = nil}
            }.padding().presentationDetents([.medium,.large]).preferredColorScheme(.dark)
        }
    }
    private func stat(_ name:String,_ value:Int) -> some View {
        VStack { Text("\(value)").font(.title.bold());Text(name).font(.caption2) }.frame(maxWidth:.infinity)
    }
    private func cards(_ list:[Card],_ p:PartyMember,_ i:Int) -> some View {
        LazyVGrid(columns:columns) {
            ForEach(list) { c in
                Button { inspect = c } label: {Sigil(card:MoveCard(c.effect,i,p),owner:p.name)}
            }
        }
    }
}
