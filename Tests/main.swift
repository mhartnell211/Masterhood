import Foundation
let game = GameState(loadSavedGame:false)
for field in Field.regions {
    let start = CGPoint(x:24.5,y:33.5)
    precondition(field.clear(start))
    let moved = field.moved(start, CGSize(width:0.15,height:0.11))
    precondition(moved.x > start.x && moved.y > start.y)
    for site in field.sites {precondition(field.clear(CGPoint(x:site.x,y:site.y)))}
}
var test = Tactics(game.party,game.enemy,1)
precondition(test.hand.count == 3)
test.allies.swapAt(0,2);test.advance("Wait")
precondition(test.allies[2].hp == 6 && test.allies[2].hero == 0)
let data = try JSONEncoder().encode(test)
let restored = try JSONDecoder().decode(Tactics.self,from:data)
precondition(restored.beat == 1 && restored.allies[2].hp == 6)
var win = Tactics(game.party,game.enemy,1)
win.foes.indices.forEach { win.foes[$0].hp = 1 }
win.hand = [MoveCard(.arcanePulse,1,game.party[1])];win.dropCard(0,at:5)
precondition(win.won && win.allies.allSatisfy {$0.hp == 8})
var loss = Tactics(game.party,game.bossEnemy,1)
for i in loss.allies.indices {loss.allies[i].hp = 1;loss.foes[i].clock = 1}
loss.advance("Wait");precondition(loss.lost)
print("Movement, sites, formation, save, win and loss checks passed")
var lanes = Tactics(game.party,game.enemy,1)
precondition(lanes.target(1,in:lanes.allies) == 0)
precondition((lanes.hand + lanes.draw).compactMap { $0.item }.count == 2)
var preview = lanes
preview.hand[0] = MoveCard(.shadowSlip,2,game.party[2])
preview.dropCard(0,at:2)
precondition(preview.allies[2].hp == 8 && preview.foes[2].clock == 1)
precondition(lanes.beat == 0 && lanes.hand.count == 3)
lanes.move(0,to:3)
precondition(lanes.target(1,in:lanes.allies) == 1 && lanes.beat == 0)
let movedData = try JSONEncoder().encode(lanes)
let reloaded = try JSONDecoder().decode(Tactics.self,from:movedData)
precondition(reloaded.allies[3].hero == 0)
lanes.charge = 3;lanes.cycle();precondition(lanes.beat == 0 && lanes.charge == 0)
lanes.cycle();precondition(lanes.beat == 1)
var shield = Tactics(game.party,game.enemy,1)
shield.hand = [MoveCard(.shieldChant,0,game.party[0])];shield.dropCard(0,at:2)
precondition(shield.allies[2].hp == 8 && shield.allies[2].shield == 2)
print("Lanes, delay, guard, redraw and free swaps passed")
for region in Field.regions {
    let spawn = CGPoint(x:24.5,y:33.5)
    precondition(region.restored(.zero) == spawn)
    precondition(region.sites.filter { $0.kind == "Cache" }.count == 2)
    let end = region.sites.first { $0.kind == "Gate" || $0.kind == "Boss" }!
    let trail = region.trail(to:end)
    for origin in region.sites.map({$0.id}) + [33*72+24] {
        var n = origin, remaining = trail.count
        while n != end.id {
            let point = CGPoint(x:CGFloat(n%72)+0.5,y:CGFloat(n/72)+0.5)
            precondition(region.restored(point) == point && region.clear(point))
            let next = trail[n]!
            precondition(abs(n%72-next%72)+abs(n/72-next/72) == 1 && remaining > 0)
            n = next;remaining -= 1
        }
    }
}
print("All sites connect to their gate; saved position recovery passed")
for region in Field.regions {
    for home in region.sites where home.kind == "Hoard" {
        var sentry = Patrol(home)
        for _ in 0..<600 {
            _ = sentry.tick(0.02,player:.zero,field:region)
            precondition(region.clear(sentry.point))
        }
        let contact = sentry.point;precondition(sentry.tick(0.02,player:contact,field:region))
    }
}
var record = ExplorationProgress()
let sequence = ["Amber","Blue","Rose"]
precondition(record.light("Rose",in:"vale",order:sequence) == 0)
for (i,color) in sequence.enumerated() {precondition(record.light(color,in:"vale",order:sequence) == i+1)}
record.fighting = "guard";record.finish(false);precondition(record.defeated.isEmpty)
record.fighting = "guard";record.finish(true);record.claimed.insert("guard")
let progressData = try JSONEncoder().encode(record)
let progressCopy = try JSONDecoder().decode(ExplorationProgress.self,from:progressData)
precondition(progressCopy.defeated.contains("guard") && progressCopy.claimed.contains("guard") && progressCopy.lit["vale"] == 3)
print("Patrol, contact, riddle, victory and treasure persistence passed")
func checkMenu() {
    let defaults = UserDefaults.standard, key = "masterhood.save.v2"
    let previous = defaults.data(forKey:key)
    defer { defaults.set(previous,forKey:key) }
    defaults.removeObject(forKey:key)
    let roster = GameState.candidates()
    precondition(roster.count == 6)
    for hero in roster {
        let preview = GameState.lineup(hero)
        let unit = Tactics.fighter(hero,at:preview.slot)
        let run = GameState(loadSavedGame:false)
        run.startGame(leader:hero)
        precondition(run.party.map { $0.name } == preview.party.map { $0.name })
        let fight = Tactics(run.party,run.enemy,1)
        let actual = fight.allies[run.selectedMemberIndex]
        precondition(actual.name == hero.name && actual.hp == unit.hp && actual.power == unit.power && actual.period == unit.period)
        for card in hero.equippedCards {
            let move = MoveCard(card.effect,preview.slot,hero)
            precondition(move.previewText.contains(String(move.power)))
            precondition((fight.hand + fight.draw).contains { $0.owner == preview.slot && $0.effect == move.effect && $0.power == move.power })
        }
    }
    defaults.removeObject(forKey:key)
    let fresh = GameState()
    precondition(fresh.screen == .title && fresh.savedRegion == nil)
    for _ in 0..<20 {
        let draft = GameState.draft()
        precondition(draft.count == 3 && Set(draft.map { $0.name }).count == 3)
        for hero in draft {
            fresh.startGame(leader:hero)
            precondition(fresh.activeMember.name == hero.name && Set(fresh.party.map { $0.name }).count == 3)
            fresh.saveAndExit()
            precondition(fresh.screen == .title && fresh.savedRegion != nil)
            let before = defaults.data(forKey:key)
            _ = GameState.draft();fresh.saveGame()
            precondition(defaults.data(forKey:key) == before)
            let loaded = GameState()
            precondition(loaded.screen == .title && loaded.savedRegion != nil)
            loaded.resumeGame()
            precondition(loaded.screen == .exploration && loaded.activeMember.id == hero.id)
        }
    }
}
checkMenu()
print("Title, three unique choices, safe draft and Continue passed")

var board = Tactics(game.party,game.enemy,1)
board.hand = [MoveCard(item:.ember),MoveCard(item:.wall),MoveCard(.fieldMend,1,game.party[1])]
precondition(!board.legal(2,drop:1))
board.allies[1].hp = 6
precondition(board.legal(2,drop:1) && !board.legal(2,drop:5))
board.dropCard(0,at:4)
precondition(board.beat == 0 && board.hand.count == 3)
let before = board.foes.map { $0.hp }
board.dropCard(0,at:8)
precondition(board.beat == 1 && board.hand.count == 3 && board.foes.map { $0.hp } == [before[0]-2,before[1]-2,before[2]])
board.dropCard(0,at:9)
precondition(board.allies[2].shield == 2 && board.allies[0].shield == 0)
var legacy = Tactics(game.party,game.enemy,0)
legacy.hand.removeAll { $0.item != nil };legacy.draw.removeAll { $0.item != nil }
let legacyData = try JSONEncoder().encode(legacy)
var migrated = try JSONDecoder().decode(Tactics.self,from:legacyData)
migrated.addItemsIfMissing();migrated.addItemsIfMissing()
precondition(migrated.draw.compactMap { $0.item }.count == 2)
migrated.hand = [MoveCard(.bladeBurst,0,game.party[0])]
precondition(migrated.legal(0,drop:0) && !migrated.legal(0,drop:1))
migrated.allies[0].hp = 0
precondition(!migrated.legal(0,drop:4))
print("Lane effects, legal targets, replacement draws and item migration passed")
