import SwiftUI

struct Ruins {
    let tiles: [[Character]]
    init(_ layer: MapLayer) {
        let rows: [String]
        switch layer {
        case .outerRuins:
            rows = ["#####G#####","#..#...#..#","#R...:...T#","#TT#.:.##.#","#....:..~~#","#.T..:::~~#","#..##:.~~~#","#....:...R#","#.C:::..T.#","#TT..:...T#","###########"]
        case .floodedHall:
            rows = ["########G##","#R....#.:.#","#~~#..#.:.#","#~~#:::::.#","#~~~:~~#..#","#..::..#R.#","#.#.:~~~~~#","#C#.:..~~~#","#...::....#","#..#.:.##.#","#####B#####"]
        case .innerSanctum:
            rows = ["###########","#T...R...T#","#..#.:.#..#","#.##.:.##.#","#..:::::..#","#~~:.#.:~~#","#..:::::..#","#R.#.:.#.C#","#..#.:.#..#","#T...:...T#","#####B#####"]
        }
        tiles = rows.map { Array($0) }
    }
    func tile(_ x: Int, _ y: Int) -> Character {
        guard tiles.indices.contains(y), tiles[y].indices.contains(x) else { return "#" }
        return tiles[y][x]
    }
    func nearby(_ x: Int, _ y: Int) -> Character? {
        for (dx,dy) in [(0,-1),(0,1),(1,0),(-1,0)] {
            let t = tile(x+dx,y+dy)
            if "RCGB".contains(t) { return t }
        }
        return nil
    }
}

struct WorldView: View {
    @EnvironmentObject private var game: GameState
    private var map: Ruins { Ruins(game.mapLayer) }
    private var action: String {
        switch map.nearby(game.heroX,game.heroY) {
        case "R": return "Inspect rune"
        case "C": return "Make camp"
        case "G": return "Enter gate"
        case "B": return "Go back"
        default: return "Explore"
        }
    }
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(game.mapLayer.title).font(.headline)
                Spacer()
                Image(systemName: "heart.fill").foregroundStyle(.pink)
                Text("\(max(0,game.partyHP))/24").monospacedDigit()
            }
            GeometryReader { proxy in
                let side = min(proxy.size.width,proxy.size.height)
                let unit = side / 11
                ZStack(alignment: .topLeading) {
                    Terrain(layer: game.mapLayer)
                    HeroPixel(index: game.selectedMemberIndex)
                        .frame(width: unit,height: unit)
                        .offset(x: CGFloat(game.heroX)*unit,y: CGFloat(game.heroY)*unit)
                        .animation(.linear(duration: 0.12), value: game.heroY*11+game.heroX)
                }
                .frame(width: side,height: side)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.mint.opacity(0.4)))
                .frame(maxWidth: .infinity,maxHeight: .infinity)
                .gesture(DragGesture(minimumDistance: 12).onEnded { drag in
                    let d = drag.translation
                    if abs(d.width) > abs(d.height) { game.step(d.width > 0 ? 1 : -1,0) }
                    else { game.step(0,d.height > 0 ? 1 : -1) }
                })
            }
            Text(action == "Explore" ? "Walk beside a rune, fire or gate." : "Tap the action to interact.")
                .font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 12) {
                VStack(spacing: 2) {
                    arrow("up",0,-1)
                    HStack(spacing: 2) {
                        arrow("left",-1,0)
                        Image(systemName: "diamond.fill").foregroundStyle(.mint).frame(width: 44)
                        arrow("right",1,0)
                    }
                    arrow("down",0,1)
                }
                VStack(spacing: 4) {
                    Button { game.interact() } label: { Text(action).frame(maxWidth: .infinity,minHeight: 32) }
                        .buttonStyle(.borderedProminent).tint(.teal).disabled(action == "Explore")
                    Button { game.openCardManager() } label: { Label("Cards", systemImage: "rectangle.stack").frame(maxWidth: .infinity,minHeight: 32) }
                    Button { game.switchMember() } label: { Label(game.activeMember.name, systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity,minHeight: 32) }
                }.buttonStyle(.bordered).lineLimit(1).minimumScaleFactor(0.65)
            }.font(.subheadline.bold())
        }.padding(.horizontal,12).padding(.bottom,4).dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    private func arrow(_ name: String,_ x: Int,_ y: Int) -> some View {
        Button { game.step(x,y) } label: {
            Image(systemName: "chevron." + name).font(.title3.bold()).frame(width: 46,height: 46)
                .background(.white.opacity(0.13),in: RoundedRectangle(cornerRadius: 12))
        }.buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(Text("Move " + name))
    }
}

private struct Terrain: View {
    let layer: MapLayer
    var body: some View {
        Canvas { ctx, size in
            let grid = Ruins(layer)
            let u = size.width / 176
            let grass: Color = layer == .outerRuins ? Color(red:0.14,green:0.32,blue:0.26) : (layer == .floodedHall ? Color(red:0.15,green:0.27,blue:0.35) : Color(red:0.29,green:0.21,blue:0.36))
            for y in 0..<11 {
                for x in 0..<11 {
                    func box(_ a:Int,_ b:Int,_ w:Int,_ h:Int,_ color:Color) {
                        let r = CGRect(x:CGFloat(16*x+a)*u,y:CGFloat(16*y+b)*u,width:CGFloat(w)*u+0.25,height:CGFloat(h)*u+0.25)
                        ctx.fill(Path(r),with:.color(color))
                    }
                    let n = (x*13+y*7+x*y)%9
                    box(0,0,16,16,grass)
                    box(n+1,12-n,2,2,.black.opacity(0.14)); box(12-n,3+n,1,2,.mint.opacity(0.26))
                    switch grid.tile(x,y) {
                    case "#":
                        box(0,0,16,16,.black.opacity(0.62)); box(0,1,15,11,.gray.opacity(0.6))
                        box(0,1,15,2,.white.opacity(0.28)); box(0,9,15,3,.black.opacity(0.27))
                        box(2,3,n+2,2,grass); box(2,5,2,n/2,.mint.opacity(0.35))
                    case ":":
                        box(0,0,16,16,.orange.opacity(0.23));box(2,2,12,11,.yellow.opacity(0.14));box(n+2,12,4,1,.black.opacity(0.3))
                    case "~":
                        box(0,0,16,16,.indigo.opacity(0.9));box(0,0,16,13,.cyan.opacity(0.32));box(n,4,6,1,.mint);box(9-n,10,5,1,.cyan)
                    case "T":
                        box(6,10,4,6,.brown);box(1,6,14,7,.black.opacity(0.58));box(2,4,12,7,.teal);box(4,1,8,7,.green);box(5,2,4,2,.mint)
                    case "R":
                        box(1,1,14,14,.cyan.opacity(0.18));box(3,12,10,3,.black);box(5,3,6,10,.indigo)
                        for i in 0..<7 { let d = abs(i-3);box(4+d,i+3,7-2*d,1,.mint) };box(7,5,1,3,.white)
                    case "C":
                        box(1,1,14,14,.orange.opacity(0.23));box(2,12,12,3,.brown);box(4,7,9,5,.red);box(6,4,5,8,.orange);box(8,1,2,5,.orange);box(7,8,3,5,.yellow)
                    case "G", "B":
                        box(1,1,14,15,.black);box(2,2,3,14,.gray);box(11,2,3,14,.gray);box(1,1,14,3,.yellow)
                        let dir = grid.tile(x,y) == "G" ? 1 : -1
                        for i in 0...2 {box(5+i,9-i*dir,2,2,.yellow);box(10-i,9-i*dir,2,2,.yellow)}
                    default: break
                    }
                }
            }
        }
    }
}

private struct HeroPixel: View {
    let index: Int
    var body: some View {
        Canvas { ctx,size in
            let rows = [".....kkkkkk.....","....khhhhwhk....","...khhhwhhhhk...","..khhhhhhhhhhk..","..khhsssssshhk..","...kskssssksk...","...kssssssssk...","....kssssssk....","...kcccyyccck...","..kskccccccksk..","..kskccwwccksk..","...kcccyyccck...","..kcckkkkkkcck..","..kkkbbkkbbkkk..","....kkk..kkk...."]
            let palette: [Character:Color] = ["k":.black,"h":[Color.orange,.purple,.teal][index%3],"s":Color(red:1,green:0.77,blue:0.53),"c":[Color.red,.indigo,.green][index%3],"y":.yellow,"w":.white,"b":.brown]
            let u = size.width / 16
            for (y,row) in rows.enumerated() {
                for (x,key) in row.enumerated() {
                    if let color = palette[key] {
                        ctx.fill(Path(CGRect(x:CGFloat(x)*u,y:CGFloat(y)*u,width:u+0.3,height:u+0.3)),with:.color(color))
                    }
                }
            }
        }
    }
}
