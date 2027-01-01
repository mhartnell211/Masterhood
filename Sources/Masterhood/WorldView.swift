import SwiftUI
import Combine
struct WorldView: View {
    @EnvironmentObject var game: GameState
    @Environment(\.scenePhase) var phase
    @GestureState private var drag = CGSize.zero
    @State private var last = Date()
    @State private var stridePhase = 0.0
    @State private var atlas = false
    private let clock = Timer.publish(every:1.0/60,on:.main,in:.common).autoconnect()
    var body: some View {
        VStack(spacing:6) {
            HStack {
                Button { atlas.toggle() } label: { Label(atlas ? "Close map" : "Map",systemImage:"map.fill") }
                Spacer()
                Button("Party & Deck") { game.openCardManager() }
            }.buttonStyle(.bordered).controlSize(.large).tint(.mint).padding(.horizontal,10).zIndex(2)
            GeometryReader { g in
                scene(g.size)
            }.clipped().allowsHitTesting(false)
            HStack {
                ZStack {
                    Circle().fill(.white.opacity(0.1)).overlay(Circle().stroke(.mint.opacity(0.4)))
                    Circle().fill(.mint.gradient).frame(width:45,height:45).offset(stick)
                }.frame(width:114,height:114).contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).updating($drag) { value,state,_ in state = value.translation })
                Spacer()
                VStack(spacing:8) {
                    Button {game.switchMember()} label:{ Label(game.activeMember.name,systemImage:"arrow.left.arrow.right") }
                    Button(game.nearby?.kind ?? "Move closer") {game.interact()}
                        .buttonStyle(.borderedProminent).tint(.teal).disabled(game.nearby == nil || atlas)
                }.buttonStyle(.bordered).controlSize(.large)
            }.padding(.horizontal,22).padding(.bottom,5)
        }.onReceive(clock) { now in
            let dt = min(0.05,max(0,now.timeIntervalSince(last)))
            last = now
            guard !atlas, phase == .active, drag != .zero else { return }
            let len = hypot(stick.width,stick.height)
            guard len > 4 else { return }
            let factor = CGFloat(dt)*5.3*(len-4)/(34*len)
            game.position = game.field.moved(game.position, CGSize(width:stick.width*factor,height:stick.height*factor))
            stridePhase += dt*13
        }.onChange(of:drag) { _,v in if v == .zero {game.saveGame()} }
        .onChange(of:phase) { _,v in if v != .active {game.saveGame()} }
    }
    private var stick:CGSize {
        let f = max(1,hypot(drag.width,drag.height)/38)
        return CGSize(width:drag.width/f,height:drag.height/f)
    }
    private func scene(_ size:CGSize) -> some View {
        let u = atlas ? min(size.width/48,size.height/40) : max(size.width/10.8,size.height/18)
        let p = game.position
        let x = atlas ? (size.width-u*48)/2 : min(0,max(size.width-u*48,size.width/2-p.x*u))
        let y = atlas ? (size.height-u*40)/2 : min(0,max(size.height-u*40,size.height/2-p.y*u))
        return ZStack(alignment:.topLeading) {
            Image(game.field.name).resizable().interpolation(.none).frame(width:48*u,height:40*u).offset(x:x,y:y)
            ForEach(game.field.sites) { s in
                Marker(kind:s.kind,small:atlas).position(x:x+s.x*u,y:y+s.y*u)
            }
            Ellipse().fill(.black.opacity(0.48)).frame(width:u,height:u*0.37).position(x:x+p.x*u,y:y+p.y*u)
            HeroPixel(index:game.selectedMemberIndex).frame(width:max(17,u*1.1),height:max(17,u*1.1))
                .scaleEffect(x:drag.width < 0 ? -1 : 1,y:1)
                .position(x:x+p.x*u,y:y+p.y*u-u*0.45-CGFloat(abs(sin(stridePhase)))*3)
        }.frame(width:size.width,height:size.height,alignment:.topLeading)
        .overlay(alignment:.top) {
            Text(atlas ? "Tap Close map to return" : "\(game.mapLayer.title) · ♥ \(game.partyHP) · North ↑")
                .font(.caption.bold()).padding(7).background(.black.opacity(0.75),in:Capsule()).padding(6)
        }.overlay(alignment:.bottom) {
            if atlas { Text("Orange: duel · Mint: rune · Purple: warp").font(.caption).padding(5) }
        }
    }
}
private struct Marker:View {
    let kind:String
    let small:Bool
    var body:some View {
        let glyph = ["Rune":"diamond.fill","Duel":"flame.circle.fill","Camp":"tent.fill","Gate":"door.left.hand.open","Back":"arrow.down","Boss":"crown.fill","Warp":"sparkles"][kind] ?? "star"
        let tint:Color = kind == "Duel" || kind == "Boss" ? .orange : kind == "Rune" ? .mint : kind == "Warp" ? .purple : .yellow
        return Image(systemName:glyph).font(.system(size:small ? 9 : 22,weight:.bold)).foregroundStyle(tint).padding(small ? 2 : 7).background(.black.opacity(0.8),in:Circle()).overlay(Circle().stroke(tint)).shadow(color:tint,radius:small ? 1 : 7)
    }
}
struct HeroPixel: View {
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
