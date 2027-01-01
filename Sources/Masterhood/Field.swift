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
