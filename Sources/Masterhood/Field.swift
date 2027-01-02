import Foundation
struct Site: Identifiable {
    let x,y: CGFloat
    let kind: String
    var id: Int { Int(x)+72*Int(y) }
    init(_ x:Int,_ y:Int,_ kind:String) {self.x = CGFloat(x)+0.5;self.y = CGFloat(y)+0.5;self.kind = kind}
    func distance(_ p:CGPoint) -> CGFloat { hypot(x-p.x,y-p.y) }
}
struct Field {
    let name:String
    let rows:[String]
    let sites:[Site]
    var crossings:[Int] {
        switch name {
        case "Vale0": return [22*72+9,21*72+34]
        case "Vale1": return [19*72+17,22*72+41]
        default: return [21*72+6,23*72+27]
        }
    }
    func clear(_ p:CGPoint) -> Bool {
        for dx in [-0.23,0.23] { for dy in [-0.16,0.16] {
            let x = Int(floor(p.x+CGFloat(dx))), y = Int(floor(p.y+CGFloat(dy)))
            guard rows.indices.contains(y), (0..<72).contains(x), [46,58,61].contains(rows[y].utf8[rows[y].utf8.index(rows[y].utf8.startIndex, offsetBy:x)]) else { return false }
        }}
        return true
    }
    func moved(_ point:CGPoint,_ delta:CGSize) -> CGPoint {
        var p = point
        let steps = max(1,Int(ceil(hypot(delta.width,delta.height)*5)))
        for _ in 0..<steps {
            let x = CGPoint(x:p.x+delta.width/CGFloat(steps),y:p.y)
            if clear(x) { p = x }
            let y = CGPoint(x:p.x,y:p.y+delta.height/CGFloat(steps))
            if clear(y) { p = y }
        }
        return p
    }
}

extension Field {
    func restored(_ saved:CGPoint?) -> CGPoint {
        if let p = saved, p.x >= 0, p.y >= 0, p.x < 72, p.y < 60, clear(p) {return p}
        return CGPoint(x:24.5,y:33.5)
    }
    // Work backwards from the destination so hints follow real crossings, not a straight line over water.
    func trail(to goal:Site) -> [Int:Int] {
        let terrain = rows.flatMap { Array($0.utf8) }
        var next = [goal.id:goal.id], queue = [goal.id], cursor = 0
        while cursor < queue.count {
            let id = queue[cursor]; cursor += 1
            for n in [id-72,id+72,id-1,id+1] where terrain.indices.contains(n) && next[n] == nil {
                guard abs(n%72-id%72) <= 1, [46,58,61].contains(terrain[n]) else {continue}
                next[n] = id; queue.append(n)
            }
        }
        return next
    }
}

struct Patrol:Identifiable {
    let home:Site
    var id:Int {home.id}
    var point:CGPoint
    var leg = 0
    var chasing = false
    init(_ site:Site) {home = site;point = CGPoint(x:site.x-2,y:site.y+1)}
    mutating func tick(_ dt:CGFloat, player:CGPoint, field:Field) -> Bool {
        let range = hypot(player.x-point.x,player.y-point.y)
        chasing = range < (chasing ? 5 : 3.5) && home.distance(player) < 5.5
        let dx:[CGFloat] = [2,2,-2,-2], dy:[CGFloat] = [1,-1,-1,1]
        let target = chasing ? player : CGPoint(x:home.x+dx[leg],y:home.y+dy[leg])
        let x = target.x-point.x,y = target.y-point.y, length = hypot(x,y)
        let step = min(1,dt*(chasing ? 3.2 : 1.45)/max(0.001,length))
        point = field.moved(point,CGSize(width:x*step,height:y*step))
        if !chasing && length < 0.1 {leg = (leg+1)%4}
        return chasing && length < 0.83 && field.clear(CGPoint(x:(point.x+player.x)/2,y:(point.y+player.y)/2))
    }
}
