import Foundation
struct Site: Identifiable {
    let x,y: CGFloat
    let kind: String
    var id: Int { Int(x)+48*Int(y) }
    init(_ x:Int,_ y:Int,_ kind:String) {self.x = CGFloat(x)+0.5;self.y = CGFloat(y)+0.5;self.kind = kind}
    func distance(_ p:CGPoint) -> CGFloat { hypot(x-p.x,y-p.y) }
}
struct Field {
    let name:String
    let rows:[String]
    let sites:[Site]
    var crossings:[Int] {
        switch name {
        case "Vale0": return [22*48+9,21*48+34]
        case "Vale1": return [19*48+17,22*48+41]
        default: return [21*48+6,23*48+27]
        }
    }
    func clear(_ p:CGPoint) -> Bool {
        for dx in [-0.23,0.23] { for dy in [-0.16,0.16] {
            let x = Int(floor(p.x+CGFloat(dx))), y = Int(floor(p.y+CGFloat(dy)))
            guard rows.indices.contains(y), (0..<48).contains(x), [46,58,61].contains(rows[y].utf8[rows[y].utf8.index(rows[y].utf8.startIndex, offsetBy:x)]) else { return false }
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
        if let p = saved, p.x >= 0, p.y >= 0, p.x < 48, p.y < 40, clear(p) {return p}
        return CGPoint(x:24.5,y:33.5)
    }
    // Work backwards from the destination so hints follow real crossings, not a straight line over water.
    func trail(to goal:Site) -> [Int:Int] {
        let terrain = rows.flatMap { Array($0.utf8) }
        var next = [goal.id:goal.id], queue = [goal.id], cursor = 0
        while cursor < queue.count {
            let id = queue[cursor]; cursor += 1
            for n in [id-48,id+48,id-1,id+1] where terrain.indices.contains(n) && next[n] == nil {
                guard abs(n%48-id%48) <= 1, [46,58,61].contains(terrain[n]) else {continue}
                next[n] = id; queue.append(n)
            }
        }
        return next
    }
}
