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
struct MoveCard: Codable {
    let effect:CardEffect
    let owner:Int
    let power:Int
    var friendly:Bool { effect == .fieldMend || effect == .shieldChant }
    var description:String {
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
    var beat = 0
    var charge = 0
    var supply:Int
    var log = "Choose a card, then tap its target."
    var won:Bool { foes.allSatisfy { $0.hp == 0 } }
    var lost:Bool { allies.allSatisfy { $0.hp == 0 } }
    init(_ party:[PartyMember],_ enemy:Enemy,_ stock:Int) {
        supply = stock
        let boss = enemy.hp > 20
        foes = [Fighter(name:"Briar",hp:boss ? 11 : 7,power:3,period:2,clock:2), Fighter(name:boss ? "Regent" : "Warden",hp:enemy.hp,power:enemy.attack,period:3,clock:3), Fighter(name:"Wisp",hp:boss ? 9 : 6,power:2,period:2,clock:1)]
        for (i,p) in party.enumerated() {
            let domain:Domain = [.warfare,.enchantment,.deception][i]
            let speed = [3,3,2][i]
            let strength = [3,2,1][i]+p.value(for:domain)/4+(p.hasMastered(domain) ? 2 : 0)
            allies.append(Fighter(name:p.name,hp:8,power:strength,period:speed,clock:speed,shield:p.hasMastered(.deception) ? 2 : 0,hero:i))
            for c in p.equippedCards {draw.append(MoveCard(c.effect,i,p))}
        }
        draw.shuffle(); refill()
    }
    mutating func refill() {
        while hand.count < 3 {
            if draw.isEmpty {draw = spent.shuffled();spent.removeAll()}
            guard let c = draw.popLast() else {break};hand.append(c)
        }
    }
    func target(_ i:Int, in team:[Fighter]) -> Int? {
        team[i].hp > 0 ? i : team.firstIndex { $0.hp > 0 }
    }
    mutating func play(_ index:Int, on i:Int) {
        guard hand.indices.contains(index), allies.indices.contains(i) else {return}
        let c = hand[index]
        guard (c.friendly ? allies[i].hp : foes[i].hp) > 0 else {return}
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
        refill(); advance(c.effect.title)
    }
    mutating func cycle() {
        spent += hand;hand.removeAll();refill()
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
                allies[j].hit(n);foes[i].clock = foes[i].period
                events.append("\(allies[j].name) took \(n) before guard")
            }
        }
        for i in allies.indices where allies[i].hp > 0 {
            allies[i].clock -= 1
            if allies[i].clock == 0, let j = target(i,in:foes) {
                let n = allies[i].power
                foes[j].hit(n);allies[i].clock = allies[i].period
                events.append("\(allies[i].name) hit \(foes[j].name) for \(n)")
            }
        }
        log = events.joined(separator:" · ")
    }
}
