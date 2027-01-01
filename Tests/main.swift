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
win.hand = [MoveCard(.arcanePulse,1,game.party[1])];win.play(0,on:1)
precondition(win.won && win.allies.allSatisfy {$0.hp == 8})
var loss = Tactics(game.party,game.bossEnemy,1)
for i in loss.allies.indices {loss.allies[i].hp = 1;loss.foes[i].clock = 1}
loss.advance("Wait");precondition(loss.lost)
print("Movement, sites, formation, save, win and loss checks passed")
