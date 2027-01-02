import Foundation
struct Fighter: Codable {
    var name:String
    var hp:Int
    var power:Int
    var period:Int
    var clock:Int
    var shield = 0
    var hero = -1
    mutating func hit(_ n:Int) {
        hp = max(0,hp-max(0,n-shield))
        shield = max(0,shield-n)
    }
}
enum LaneItem:String,Codable,CaseIterable {
    case ember = "Ember Jar", wall = "Stone Ward"
}
struct MoveCard: Codable {
    var item:LaneItem?
    var title:String {item?.rawValue ?? effect.title}
    init(item:LaneItem) {
        self.item = item; owner = -1; power = 2
        effect = item == .ember ? .arcanePulse : .shieldChant
    }
    let effect:CardEffect
    let owner:Int
    let power:Int
    var friendly:Bool { effect == .fieldMend || effect == .shieldChant }
    var previewText:String {
        switch effect {
        case .bladeBurst: return "Deal \(power) damage to one enemy. Finish a threat before it attacks."
        case .shieldChant: return "Give one ally \(power) guard to absorb incoming damage. Protect the front line even at full health."
        case .fieldMend: return "Restore up to \(power) HP to a standing ally. Heal a wounded fighter before the next hit."
        case .shadowSlip: return "Deal \(power) damage and delay one enemy’s attack by a turn. Use it when their timer is at 1."
        case .arcanePulse: return "Deal \(power) damage to every enemy. Clear weakened foes in both lanes at once."
        case .tinkersEdge: return "Deal \(power) damage and gain 1 supply, up to 3. Restock for party healing while attacking."
        }
    }
    var description:String {
        if let item {return item == .ember ? "2 to each foe" : "+2 guard each"}
        switch effect {
        case .shieldChant: return "+\(power) guard"
        case .fieldMend: return "Heal \(power)"
        case .shadowSlip: return "\(power) hit · delay 1"
        case .arcanePulse: return "\(power) to all"
        case .tinkersEdge: return "\(power) hit · +1 supply"
        case .bladeBurst: return "\(power) hit"
        }
    }
    init(_ e:CardEffect,_ index:Int,_ member:PartyMember) {
        effect = e; owner = index
        let bonus = member.value(for:e.domain)/3 + (member.hasMastered(e.domain) ? 2 : 0)
        switch e {
        case .bladeBurst: power = 4+bonus
        case .shieldChant,.fieldMend: power = 4+bonus
        case .shadowSlip,.tinkersEdge: power = 2+bonus
        case .arcanePulse: power = 1+bonus
        }
    }
}
struct Tactics: Codable {
    var allies:[Fighter] = []
    var foes:[Fighter] = []
    var draw:[MoveCard] = []
    var hand:[MoveCard] = []
    var spent:[MoveCard] = []
    // Slots 0/1 are the first lane, 2/3 the second. Even slots stand in front.
    static let vacancy = Fighter(name:"",hp:0,power:0,period:1,clock:0)
    mutating func move(_ source:Int,to destination:Int) {
        guard allies.indices.contains(source), allies[source].hp > 0, (0..<4).contains(destination) else {return}
        if allies.count == 3 { allies.append(Self.vacancy) }
        allies.swapAt(source,destination)
    }
    var beat = 0
    var charge = 0
    var supply:Int
    var log = "Choose a card, then tap its target."
    var won:Bool { foes.allSatisfy { $0.hp == 0 } }
    var lost:Bool { allies.allSatisfy { $0.hp == 0 } }
    static func fighter(_ p:PartyMember,at i:Int) -> Fighter {
        let domain:Domain = [.warfare,.enchantment,.deception][i]
        let speed = [3,3,2][i]
        let strength = [3,2,1][i]+p.value(for:domain)/4+(p.hasMastered(domain) ? 2 : 0)
        return Fighter(name:p.name,hp:8,power:strength,period:speed,clock:speed,shield:p.hasMastered(.deception) ? 2 : 0,hero:i)
    }
    init(_ party:[PartyMember],_ enemy:Enemy,_ stock:Int) {
        supply = stock
        let boss = enemy.hp > 20
        foes = [Fighter(name:"Briar",hp:boss ? 11 : 7,power:3,period:2,clock:2), Fighter(name:boss ? "Regent" : "Warden",hp:enemy.hp,power:enemy.attack,period:3,clock:3), Fighter(name:"Wisp",hp:boss ? 9 : 6,power:2,period:2,clock:1)]
        for (i,p) in party.enumerated() {
            allies.append(Self.fighter(p,at:i))
            for c in p.equippedCards {draw.append(MoveCard(c.effect,i,p))}
        }
        addItemsIfMissing()
        refill()
    }
    mutating func addItemsIfMissing() {
        let existing = (draw + hand + spent).compactMap { $0.item }
        let missing = LaneItem.allCases.filter { !existing.contains($0) }
        if !missing.isEmpty {
            draw += missing.map {MoveCard(item:$0)}
            draw.shuffle()
        }
    }
    mutating func refill() {
        while hand.count < 3 {
            if draw.isEmpty {draw = spent.shuffled();spent.removeAll()}
            guard let c = draw.popLast() else {break};hand.append(c)
        }
    }
    func target(_ i:Int, in team:[Fighter]) -> Int? {
        let front = i < 2 ? 0 : 2
        return [front,front+1,2-front,3-front].first { team.indices.contains($0) && team[$0].hp > 0 }
    }
    // 0...3 are hero slots, 4...7 enemy slots, 8 and 9 the two lane surfaces.
    func legal(_ index:Int, drop:Int) -> Bool {
        guard !won, !lost, hand.indices.contains(index) else {return false}
        let c = hand[index]
        if let item = c.item {
            guard (8...9).contains(drop) else {return false}
            let side = item == .ember ? foes : allies
            return side.indices.contains { $0/2 == drop-8 && side[$0].hp > 0 }
        }
        guard (0..<8).contains(drop), let caster = allies.firstIndex(where: {$0.hero == c.owner && $0.hp > 0}) else {return false}
        if c.friendly {
            return allies.indices.contains(drop) && allies[drop].hp > 0 && (c.effect != .fieldMend || allies[drop].hp < 8)
        }
        if drop == caster {return target(caster,in:foes) != nil}
        return foes.indices.contains(drop-4) && foes[drop-4].hp > 0
    }
    mutating func dropCard(_ index:Int, at drop:Int) {
        guard legal(index,drop:drop) else {return}
        let c = hand[index]
        let i:Int
        if let item = c.item {
            let lane = drop-8
            spent.append(hand.remove(at:index))
            if item == .ember {
                for j in foes.indices where j/2 == lane && foes[j].hp > 0 {foes[j].hit(c.power)}
            } else {
                for j in allies.indices where j/2 == lane && allies[j].hp > 0 {allies[j].shield += c.power}
            }
            advance(c.title);return
        }
        if c.friendly {i = drop}
        else if drop >= 4 {i = drop-4}
        else if let auto = target(drop,in:foes) {i = auto}
        else {return}
        spent.append(hand.remove(at:index))
        switch c.effect {
        case .fieldMend: allies[i].hp = min(8,allies[i].hp+c.power)
        case .shieldChant: allies[i].shield += c.power
        case .arcanePulse: for k in foes.indices {foes[k].hit(c.power)}
        default:
            foes[i].hit(c.power)
            if c.effect == .shadowSlip {foes[i].clock += 1}
            if c.effect == .tinkersEdge {supply = min(3,supply+1)}
        }
        advance(c.effect.title)

    }
    mutating func cycle() {
        let old = hand
        hand.removeAll();refill()
        spent += old;refill()
        if charge < 3 {advance("Redraw")} else {log = "Free redraw"}
        charge = 0
    }
    mutating func advance(_ action:String) {
        beat += 1;charge = min(3,charge+1)
        var events = [action]
        for i in foes.indices where foes[i].hp > 0 {
            foes[i].clock -= 1
            if foes[i].clock == 0, let j = target(i,in:allies) {
                let n = foes[i].power
                let before = allies[j].hp
                allies[j].hit(n);foes[i].clock = foes[i].period
                events.append("\(foes[i].name) → \(allies[j].name) −\(before-allies[j].hp)")
            }
        }
        for i in allies.indices where allies[i].hp > 0 {
            allies[i].clock -= 1
            if allies[i].clock == 0, let j = target(i,in:foes) {
                let n = allies[i].power
                let before = foes[j].hp
                foes[j].hit(n);allies[i].clock = allies[i].period
                events.append("\(allies[i].name) → \(foes[j].name) −\(before-foes[j].hp)")
            }
        }
        let standing = Set(allies.filter { $0.hp > 0 }.map { $0.hero })
        hand.removeAll { $0.item == nil && !standing.contains($0.owner) }
        draw.removeAll { $0.item == nil && !standing.contains($0.owner) }
        spent.removeAll { $0.item == nil && !standing.contains($0.owner) }
        if !won && !lost { refill() }
        log = events.joined(separator:" · ")
    }
}
