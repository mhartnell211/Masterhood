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
private struct BoardRects:PreferenceKey {
    static var defaultValue:[Int:CGRect] {[:]}
    static func reduce(value:inout [Int:CGRect],nextValue:()->[Int:CGRect]) {
        value.merge(nextValue()) {_,new in new}
    }
}
struct BattleView:View {
    @EnvironmentObject var game:GameState
    let fight:Tactics
    @State private var choice:Int?
    @State private var moving:Int?
    @State private var rects:[Int:CGRect] = [:]
    @GestureState private var finger:CGPoint?
    @State private var help = false
    @State private var notice = ""
    private var card:MoveCard? {
        guard let i = choice, fight.hand.indices.contains(i) else {return nil}
        return fight.hand[i]
    }
    private func measure(_ id:Int) -> some View {
        GeometryReader { geo in
            Color.clear.preference(key:BoardRects.self,value:[id:geo.frame(in:.named("table"))])
        }
    }
    private func accepts(_ id:Int) -> Bool {
        if let n = choice {return fight.legal(n,drop:id)}
        return moving != nil && id < 4 && moving != id
    }
    private func clear() {choice = nil; moving = nil; notice = ""}
    private func commit(_ action:(inout Tactics)->Void) {
        var next = fight; action(&next);clear();game.resolve(next)
    }
    private func hit(_ id:Int) {
        if let n = choice {
            guard accepts(id) else {notice = "Invalid target · no turn spent";return}
            commit {$0.dropCard(n,at:id)}
        } else if id < 4 {
            if let from = moving {commit {$0.move(from,to:id)}}
            else if fight.allies.indices.contains(id),fight.allies[id].hp > 0 {moving = id;notice = ""}
        }
    }
    private func drag(_ n:Int) -> some Gesture {
        DragGesture(minimumDistance:5,coordinateSpace:.named("table"))
            .updating($finger) {value,state,_ in state = value.location}
            .onChanged { _ in moving = nil;choice = n;notice = "" }
            .onEnded { value in
                guard let zone = rects.first(where:{fight.legal(n,drop:$0.key) && $0.value.contains(value.location)}) else {
                    clear();notice = "No play · drop on a highlighted target";return
                }
                commit {$0.dropCard(n,at:zone.key)}
            }
    }
    private func border(_ id:Int) -> Color {
        guard accepts(id) else {return .white.opacity(0.2)}
        if let point = finger,rects[id]?.contains(point) == true {return .white}
        return .yellow
    }
    private func slot(_ id:Int,short:Bool) -> some View {
        let enemy = id >= 4
        let team = enemy ? fight.foes : fight.allies
        let i = id%4
        let unit = team.indices.contains(i) ? team[i] : Tactics.vacancy
        let tint:Color = enemy ? .pink : .mint
        let art = unit.name == "Wisp" ? "flame.fill" : unit.name == "Briar" ? "leaf.fill" : "crown.fill"
        return Button {hit(id)} label: {
            VStack(spacing:2) {
                if unit.hp > 0 {
                    Text(unit.name).font(.caption.bold()).foregroundStyle(tint)
                    if enemy {Image(systemName:art).foregroundStyle(tint).font(.title3).frame(height:short ? 20 : 36)}
                    else {HeroPixel(index:HeroPixel.portrait(unit.name)).frame(width:short ? 20 : 36,height:short ? 20 : 36)}
                    Text("♥\(unit.hp) ⚔\(unit.power)" + (unit.shield > 0 ? " ◆\(unit.shield)" : "")).font(.caption.bold())
                    Text(unit.clock == 1 ? "Hits now" : "In \(unit.clock)").font(.caption2.bold()).foregroundStyle(unit.clock == 1 ? Color.yellow : Color.white)
                    if !short && !enemy {
                        Text(game.party[unit.hero].equippedCards.map { $0.effect.title }.joined(separator:" · ")).font(.caption2).lineLimit(2).foregroundStyle(.mint)
                    }
                } else {Text(accepts(id) ? "Move here" : "—")}
            }.lineLimit(1).minimumScaleFactor(0.65).monospacedDigit().frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(LinearGradient(colors:[tint.opacity(unit.hp > 0 ? 0.32 : 0.05),.black.opacity(0.88)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(moving == id ? .mint : border(id),lineWidth:accepts(id) ? 3 : 1)).contentShape(Rectangle())
        }.background(measure(id))
    }
    private func row(_ n:Int,short:Bool) -> some View {
        let id = n/2+8
        return HStack(spacing:4) {
            slot(n+1,short:short);slot(n,short:short)
            Image(systemName:"arrow.left.arrow.right").font(.caption2)
            slot(n+4,short:short);slot(n+5,short:short)
        }.padding(4).background(measure(id)).overlay {
            if card?.item != nil {
                RoundedRectangle(cornerRadius:14).stroke(border(id),lineWidth:3).background(accepts(id) ? Color.yellow.opacity(0.1) : Color.black.opacity(0.4))
                    .contentShape(Rectangle()).onTapGesture {hit(id)}
            }
        }
    }
    private var hint:String {
        if !notice.isEmpty {return notice}
        if moving != nil {return "Tap another friendly slot to move for free"}
        guard let c = card else {return "Turn \(fight.beat+1) · Drag a card or tap a hero to move"}
        if c.item != nil {return "Drop anywhere in a gold lane · " + c.description}
        if c.effect == .fieldMend {return "Choose a wounded ally · " + c.description}
        if c.friendly {return "Choose a living ally · " + c.description}
        return "Drop on \(game.party[c.owner].name) for auto-target or aim at a foe"
    }
    private func face(_ c:MoveCard,active:Bool) -> some View {
        let tint:Color = c.item != nil ? .orange : c.friendly ? .mint : .cyan
        let icons:[CardEffect:String] = [.bladeBurst:"bolt.fill",.fieldMend:"heart.fill",.shieldChant:"shield.fill",.shadowSlip:"moon.fill",.arcanePulse:"sparkles",.tinkersEdge:"gearshape.fill"]
        let art = c.item == .ember ? "flame.fill" : c.item == .wall ? "shield.lefthalf.filled" : icons[c.effect] ?? "sparkles"
        return VStack(spacing:3) {
            Text(c.item == nil ? "SKILL · " + game.party[c.owner].name : "ITEM · LANE").font(.caption2.bold()).foregroundStyle(tint)
            Image(systemName:art).font(.title3).foregroundStyle(tint)
            Text(c.title).font(.subheadline.bold())
            Text(c.description).font(.caption.bold())
        }.lineLimit(1).minimumScaleFactor(0.6).padding(4).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:[tint.opacity(0.42),.black.opacity(0.95)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(active ? Color.yellow : tint,lineWidth:active ? 3 : 1)).contentShape(Rectangle())
    }
    private var hand:some View {
        HStack(spacing:7) {
            ForEach(fight.hand.indices,id:\.self) { n in
                face(fight.hand[n],active:choice == n)
                    .onTapGesture {notice = "";moving = nil;choice = choice == n ? nil : n}
                    .simultaneousGesture(drag(n))
                    .accessibilityAddTraits(.isButton)
            }
        }
    }
    private func aid() {
        commit { f in
            f.supply -= 1
            for i in f.allies.indices where f.allies[i].hp > 0 {
                let heal = game.party[f.allies[i].hero].hasMastered(.craftsmanship) ? 5 : 3
                f.allies[i].hp = min(8,f.allies[i].hp+heal)
            }
            f.advance("Party aid")
        }
    }
    private func controls(_ wide:Bool) -> some View {
        let layout = wide ? AnyLayout(VStackLayout(spacing:5)) : AnyLayout(HStackLayout(spacing:4))
        return layout {
            if choice != nil || moving != nil {Button("Cancel") {clear()}}
            else {
                Button(fight.charge == 3 ? "Free draw" : "Redraw \(fight.charge)/3") {commit {$0.cycle()}}
                Button("Wait") {commit {$0.advance("Wait")}}
                Button("Aid ×\(fight.supply)") {aid()}.disabled(fight.supply == 0)
            }
            Button("Help") {help = true}
        }.buttonStyle(.bordered).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
    }
    private func board(_ short:Bool) -> some View {
        VStack(spacing:2) {row(0,short:short); row(2,short:short)}
            .background {Image(game.field.name).resizable().scaledToFill().overlay(.black.opacity(0.64))}
            .clipShape(RoundedRectangle(cornerRadius:14))
    }
    var body:some View {
        GeometryReader { g in
            let wide = g.size.width > g.size.height
            let short = g.size.height < 480
            let layout = wide ? AnyLayout(HStackLayout(spacing:7)) : AnyLayout(VStackLayout(spacing:6))
            layout {
                VStack(spacing:4) {
                    Text(hint).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(.yellow)
                    board(short)
                    hand.frame(height:wide ? min(106,g.size.height*0.30) : 120)
                }
                controls(wide).frame(width:wide ? 105 : nil,height:wide ? nil : 44)
            }.frame(width:g.size.width,height:g.size.height)
            .overlay(alignment:.topLeading) {
                if let pt = finger,let c = card {
                    face(c,active:true).frame(width:105,height:98).background(.black,in:RoundedRectangle(cornerRadius:12)).shadow(radius:6).position(x:pt.x,y:pt.y-58).allowsHitTesting(false)
                }
            }.coordinateSpace(name:"table").onPreferenceChange(BoardRects.self) {rects = $0}
            .onChange(of:g.size) {_,_ in clear()}
        }.buttonStyle(.plain).dynamicTypeSize(...DynamicTypeSize.large)
        .sheet(isPresented:$help) {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Text("Playing your hand").font(.title.bold())
                    Text("Drag a skill to a gold character or tap the card and then its target. The named hero must be alive. Attack through that hero to hit the opposing front, or choose an enemy directly. Mend needs missing health.")
                    Text("Orange items target a whole row. Ember Jar hits each foe for 2. Stone Ward gives every standing ally there 2 guard. Neither needs a hero to cast it.")
                    Text("Cards resolve first. Timers then tick down and enemies strike before heroes. Tap two friendly positions to swap for free. Front fighters protect the rear from automatic attacks.")
                    Text("Draw one after playing. Redrawing costs one turn until fully charged. Aid spends one supply to heal the party. Wait advances timers.")
                    Text("Draw \(fight.draw.count) · Spent \(fight.spent.count)")
                    if fight.beat > 0 {Text(fight.log)}
                    Button("Back to battle") {help = false}.buttonStyle(.borderedProminent)
                }.padding()
            }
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
