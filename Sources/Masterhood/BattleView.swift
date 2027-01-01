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
private struct UnitPanel:View {
    let unit:Fighter
    var emphasis:Bool
    let intent:String
    var body:some View {
        let tint:Color = unit.hero < 0 ? .pink : .mint
        return VStack(spacing:3) {
            Text(unit.name).font(.subheadline.bold())
            if unit.hero >= 0 { HeroPixel(index:unit.hero).frame(width:44,height:44) }
            else { Image(systemName:unit.name == "Wisp" ? "flame.fill" : unit.name == "Briar" ? "leaf.fill" : "crown.fill").font(.title).frame(height:44).foregroundStyle(tint).shadow(color:tint,radius:7) }
            Text(unit.hp == 0 ? "Down" : "♥\(unit.hp)  ◆\(unit.shield)  ⚔\(unit.power)").font(.caption.bold())
            Text(intent).font(.caption2.bold()).foregroundStyle(unit.clock == 1 ? .yellow : tint)
        }.lineLimit(1).minimumScaleFactor(0.65).padding(5).frame(maxWidth:.infinity)
            .background(tint.opacity(0.14),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(emphasis ? Color.yellow : tint.opacity(0.4),lineWidth:emphasis ? 2 : 1)).opacity(unit.hp == 0 ? 0.42 : 1)
    }
}
struct BattleView:View {
    @EnvironmentObject var game:GameState
    let fight:Tactics
    @State private var choice:Int?
    @State private var swap:Int?
    private var selected:MoveCard? {
        guard let i = choice, fight.hand.indices.contains(i) else {return nil};return fight.hand[i]
    }
    private func commit(_ action:(inout Tactics)->Void) {
        var next = fight; action(&next);choice = nil;swap = nil;game.resolve(next)
    }
    private func row(_ enemy:Bool) -> some View {
        let team = enemy ? fight.foes : fight.allies
        let opponents = enemy ? fight.allies : fight.foes
        return HStack(spacing:6) {
            ForEach(team.indices,id:\.self) { i in
                let u = team[i]
                let name = fight.target(i,in:opponents).map { opponents[$0].name } ?? "—"
                let valid = selected.map { $0.friendly != enemy } ?? false
                Button {
                    if let c = choice, valid {commit { $0.play(c,on:i) }}
                    else if choice == nil && !enemy {
                        if let j = swap {commit { $0.allies.swapAt(i,j) }} else {swap = i}
                    }
                } label: {
                    UnitPanel(unit:u,emphasis:valid || (!enemy && swap == i),intent:u.hp == 0 ? "—" : "◷ \(u.clock) → \(name)")
                }.disabled(u.hp == 0 || (choice != nil && !valid))
            }
        }
    }
    var body:some View {
        VStack(spacing:9) {
            Text("BEAT \(fight.beat+1)   •   ♥ HP   ◆ Guard   ⚔ Power").font(.caption.bold())
            row(true)
            Text("Counters tick after play · foes strike first").font(.caption).foregroundStyle(.secondary)
            row(false)
            Text(selected == nil ? (swap == nil ? "Tap two heroes to swap for free, or pick a card." : "Tap another hero to exchange fronts.") : "Tap a highlighted target.").font(.caption.bold()).foregroundStyle(.yellow).multilineTextAlignment(.center)
            HStack(spacing:6) {
                ForEach(fight.hand.indices,id:\.self) { i in
                    let c = fight.hand[i]
                    Button {swap = nil;choice = choice == i ? nil : i} label:{Sigil(card:c,owner:game.party[c.owner].name,selected:choice == i)}
                }
            }.padding(.vertical,4)
            HStack {
                Button(fight.charge == 3 ? "Free draw" : "Redraw • 1") {commit { $0.cycle() }}
                Button("Wait") {commit {$0.advance("Wait")}}
                Button("Aid ×\(fight.supply)") {commit { f in
                    f.supply -= 1
                    for i in f.allies.indices where f.allies[i].hp > 0 {let heal = game.party[f.allies[i].hero].hasMastered(.craftsmanship) ? 5 : 3; f.allies[i].hp = min(8,f.allies[i].hp+heal)}
                    f.advance("Party aid")
                }}.disabled(fight.supply == 0)
            }.buttonStyle(.bordered).font(.caption.bold())
            Text("Draw \(fight.draw.count) · Spent \(fight.spent.count) · Free redraw \(fight.charge)/3").font(.caption2)
            Text(fight.log).font(.footnote).foregroundStyle(.secondary)
        }.buttonStyle(.plain).animation(.easeOut(duration:0.18),value:choice)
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
                        UnitPanel(unit:lineup.allies[k],emphasis:k == i,intent:"Every \(lineup.allies[k].period) beats")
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
                Text("Auto-strike every \(f.period) beats. Power scales with \(["Warfare","Enchantment","Deception"][i]).")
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
