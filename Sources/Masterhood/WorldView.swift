import SwiftUI
import Combine
struct WorldView: View {
    @EnvironmentObject var game: GameState
    @Environment(\.scenePhase) var phase
    @GestureState private var drag = CGSize.zero
    @State private var last = Date()
    @State private var stridePhase = 0.0
    @State private var showRiddle = false
    @State private var missed = false
    @State private var atlas = false
    @State private var route:[Int:Int] = [:]
    @AppStorage("masterhood.trail") private var guide = false
    @AppStorage("masterhood.speed") private var speed = 1.0
    @State private var walk:CGFloat = 0
    private var destination:String {
        switch game.mapLayer {
        case .outerRuins: return "Sun Arch"
        case .floodedHall: return "Tide Lock"
        case .innerSanctum: return "Warden"
        }
    }
    private var action:String {
        guard let s = game.nearby else {return "Explore"}
        if game.opened(s) {return "Collected"}
        switch s.kind {
        case "Cache": return game.supplyCharges < 3 ? "+1 Supply" : "Pack full"
        case "Gate": return "Enter " + destination
        case "Boss": return "Face Warden"
        case "Local": return "Talk to " + game.localName
        case "Amber","Blue","Rose": return "Riddle"
        case "Hoard","Vault": return "Open chest"
        case "Warp": return "Take portal"
        case "Rune": return "Read rune"
        case "Camp": return "Rest at camp"
        default: return "Go back"
        }
    }
    private var steps:[Int] {
        var id = Int(game.position.x) + 72*Int(game.position.y)
        var path:[Int] = []
        while let next = route[id], next != id, path.count < (atlas ? 4320 : 5) {
            path.append(next);id = next
        }
        return path
    }
    private let clock = Timer.publish(every:1.0/60,on:.main,in:.common).autoconnect()
    @Environment(\.verticalSizeClass) private var vertical
    private var navigation:some View {
            HStack {
                Button { atlas.toggle() } label: { Label(atlas ? "Close map" : "Map",systemImage:"map.fill") }
                Button {guide.toggle()} label: {Image(systemName:guide ? "location.fill" : "location.slash")}.accessibilityLabel("Toggle trail")
                Spacer()
                Button("Party & Deck") { game.openCardManager() }
            }.buttonStyle(.bordered).controlSize(vertical == .compact ? .regular : .large).tint(.mint).padding(.horizontal,10).zIndex(2)
    }
    private var controls:some View {
            HStack {
                ZStack {
                    Circle().fill(.white.opacity(0.1)).overlay(Circle().stroke(.mint.opacity(0.4)))
                    Circle().fill(.mint.gradient).frame(width:45,height:45).offset(stick)
                }.frame(width:114,height:114).contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).updating($drag) { value,state,_ in state = CGSize(width:value.location.x-57,height:value.location.y-57) })
                Spacer()
                VStack(spacing:8) {
                    Button {game.switchMember()} label:{ Label(game.activeMember.name,systemImage:"arrow.left.arrow.right") }
                    Button(action) {
                        let kind = game.nearby?.kind ?? ""
                        if kind == "Local" || game.order.contains(kind) || (kind == "Vault" && game.lights < 3) {
                            missed = false; showRiddle = true
                        } else {game.interact()}
                    }
                        .buttonStyle(.borderedProminent).tint(.teal).disabled(game.nearby == nil || atlas || action == "Collected" || action == "Pack full").lineLimit(1).minimumScaleFactor(0.7)
                }.buttonStyle(.bordered).controlSize(.large)
            }.padding(.horizontal,22).padding(.bottom,5)
    }
    var body:some View {
        VStack(spacing:4) {
            navigation
            GeometryReader { g in
                scene(g.size).frame(width:g.size.width,height:g.size.height,alignment:.topLeading).clipped().allowsHitTesting(false)
            }.overlay(alignment:.bottom) {
                if vertical == .compact && !atlas {controls}
            }
            if vertical != .compact {controls}
        }.onChange(of:game.mapLayer,initial:true) { _,_ in
            game.resetGuards()
            if let goal = game.field.sites.first(where: {$0.kind == "Boss" || $0.kind == "Gate"}) {route = game.field.trail(to:goal)}
        }.onReceive(clock) { now in
            let dt = min(0.05,max(0,now.timeIntervalSince(last)))
            last = now
            guard !showRiddle, !atlas, phase == .active, game.dialogue == nil, game.screen == .exploration else { return }
            walk += CGFloat(dt)*9
            game.tickGuards(CGFloat(dt))
            guard drag != .zero else { return }
            let len = hypot(stick.width,stick.height)
            guard len > 4 else { return }
            let factor = CGFloat(dt)*CGFloat(speed)*6.2*(len-4)/(34*len)
            game.position = game.field.moved(game.position, CGSize(width:stick.width*factor,height:stick.height*factor))
            stridePhase += dt*13
        }.onChange(of:drag) { _,v in if v == .zero {game.saveGame()} }
        .sheet(isPresented:$showRiddle) { riddleMenu }
        .alert(game.nearby?.kind == "Local" ? game.localName : game.mapLayer.title, isPresented: Binding(get:{game.dialogue != nil},set:{ if !$0 {game.dialogue = nil} })) {
            Button("Continue") {game.dialogue = nil}
        } message: {Text(game.dialogue ?? "")}
        .onChange(of:phase) { _,v in if v != .active {game.saveGame()} }
    }
    private var riddleMenu:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    Image("Story" + game.localName).resizable().frame(width:80,height:80)
                    Text(game.riddle).font(.title3).fixedSize(horizontal:false,vertical:true)
                    if game.lights == 3 {
                        Label("Solved",systemImage:"checkmark.circle.fill").foregroundStyle(.mint)
                        if let vault = game.field.sites.first(where: {$0.kind == "Vault"}) {
                            Text(game.opened(vault) ? "Treasure collected." : "The chest between the lamps is unlocked.")
                        }
                    } else {
                        Text("Choose color \(game.lights+1) of 3").font(.headline)
                        if missed {Text("Not quite. Try again from the first clue.").foregroundStyle(.orange)}
                        ForEach(["Amber","Blue","Rose"],id:\.self) { color in
                            Button {
                                let region = game.field.name, order = game.order
                                missed = game.progress.light(color,in:region,order:order) == 0
                                game.saveGame()
                            } label: {
                                HStack {
                                    Image("Story"+color).resizable().frame(width:44,height:44)
                                    Text(color);Spacer()
                                }.padding(.horizontal,10).frame(minHeight:52)
                            }.buttonStyle(.bordered)
                        }
                    }
                }.padding().multilineTextAlignment(.center)
            }.navigationTitle("\(game.localName)’s riddle").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.confirmationAction) {Button("Done") {showRiddle = false}}}
        }
    }
    private var stick:CGSize {
        let f = max(1,hypot(drag.width,drag.height)/38)
        return CGSize(width:drag.width/f,height:drag.height/f)
    }
    @ViewBuilder private func landmark(_ site:Site,_ unit:CGFloat) -> some View {
        if site.kind == "Local" {
            VStack(spacing:1) {
                Text(game.localName).font(.caption.bold()).padding(.horizontal,6).background(.black.opacity(0.8),in:Capsule())
                Image("Story"+game.localName).resizable().frame(width:unit*1.55,height:unit*1.55)
            }.offset(y:-10)
        } else if game.order.contains(site.kind) {
            let lit = game.order.prefix(game.lights).contains(site.kind)
            let tint:Color = site.kind == "Amber" ? .yellow : site.kind == "Rose" ? .pink : .blue
            Image("Story"+site.kind).resizable().frame(width:unit*1.4,height:unit*1.7)
                .brightness(lit ? 0.18 : 0).shadow(color:lit ? tint : .clear,radius:12)
                .overlay(alignment:.top) {if lit {Circle().fill(.white).frame(width:7,height:7)}}
        } else {
            let sprite = spriteName(site)
            let scale:CGFloat = ["TrailGate","TrailBoss","TrailSluice"].contains(sprite) ? 2.7 : 1.65
            Image(sprite).resizable().interpolation(.none).frame(width:unit*scale,height:unit*scale)
        }
    }
    private func spriteName(_ s:Site) -> String {
        if s.kind == "Gate" && game.mapLayer == .floodedHall {return "TrailSluice"}
        if s.kind == "Hoard" || s.kind == "Vault" {return "TrailCache"}
        return "Trail"+s.kind
    }
    private func actors(_ u:CGFloat,_ x:CGFloat,_ y:CGFloat) -> some View {
        ZStack(alignment:.topLeading) {
            Color.clear.frame(width:1,height:1)
            ForEach(game.field.sites) { s in
                if !game.opened(s) {
                    landmark(s,u).position(x:x+s.x*u,y:y+s.y*u-u*0.42)
                }
            }
            ForEach(game.patrols) { guardUnit in
                let step = sin(walk)
                Image(step > 0 ? "StoryGuardA" : "StoryGuardB").resizable()
                    .frame(width:u*1.55,height:u*1.55)
                    .shadow(color:guardUnit.chasing ? .red : .black.opacity(0.4),radius:5)
                    .position(x:x+guardUnit.point.x*u,y:y+guardUnit.point.y*u-u*0.52-abs(step)*3)
            }
        }.frame(width:u*72,height:u*60,alignment:.topLeading)
    }
    private func scene(_ size:CGSize) -> some View {
        let u = atlas ? min(size.width/72,size.height/60) : (vertical == .compact ? max(size.width/23,size.height/10) : max(size.width/11.5,size.height/19))
        let p = game.position
        let x = atlas ? (size.width-u*72)/2 : min(0,max(size.width-u*72,size.width/2-p.x*u))
        let y = atlas ? (size.height-u*60)/2 : min(0,max(size.height-u*60,size.height*0.56-p.y*u))
        return ZStack(alignment:.topLeading) {
            Image(game.field.name).resizable().interpolation(.none).frame(width:72*u,height:60*u).offset(x:x,y:y)
            if guide {
                ForEach(steps,id:\.self) { cell in
                    Circle().fill(.yellow).frame(width:atlas ? 3 : 5,height:atlas ? 3 : 5).shadow(color:.black,radius:2)
                        .position(x:x+(CGFloat(cell%72)+0.5)*u,y:y+(CGFloat(cell/72)+0.5)*u)
                }
            }
            if !atlas {
                ForEach(game.field.crossings,id:\.self) { cell in
                    Image("TrailBridge").resizable().interpolation(.none).frame(width:u*2,height:u*2)
                        .position(x:x+(CGFloat(cell%72)+0.5)*u,y:y+CGFloat(cell/72)*u)
                }
            }
            if !atlas {actors(u,x,y)}
            Ellipse().fill(.black.opacity(0.48)).frame(width:u,height:u*0.37).position(x:x+p.x*u,y:y+p.y*u)
            HeroPixel(index:HeroPixel.portrait(game.activeMember.name)).frame(width:max(17,u*1.1),height:max(17,u*1.1))
                .scaleEffect(x:drag.width < 0 ? -1 : 1,y:1)
                .position(x:x+p.x*u,y:y+p.y*u-u*0.45-CGFloat(abs(sin(stridePhase)))*3)
        }.frame(width:size.width,height:size.height,alignment:.topLeading)
        .overlay(alignment:.top) {
            Text(atlas ? "Tap Close map to return" : "\(game.mapLayer.title) · ♥ \(game.partyHP) · ⚕ \(game.supplyCharges)/3")
                .font(.caption.bold()).padding(7).background(.black.opacity(0.75),in:Capsule()).padding(6)
        }.overlay(alignment:.bottom) {
            if atlas { Text("Trail button toggles directions").font(.caption).padding(5) }
            else if guide {Text("Gold trail → " + destination).font(.caption.bold()).padding(7).background(.black.opacity(0.78),in:Capsule()).padding(4)}
        }
    }
}
struct HeroPixel: View {
    static func portrait(_ name:String) -> Int {
        ["Ellio","Lilas","Guide","Rowan","Iris","Flint"].firstIndex(of:name) ?? 0
    }
    let index: Int
    var body: some View {
        Canvas { ctx,size in
            let rows = [".....kkkkkk.....","....khhhhwhk....","...khhhwhhhhk...","..khhhhhhhhhhk..","..khhsssssshhk..","...kskssssksk...","...kssssssssk...","....kssssssk....","...kcccyyccck...","..kskccccccksk..","..kskccwwccksk..","...kcccyyccck...","..kcckkkkkkcck..","..kkkbbkkbbkkk..","....kkk..kkk...."]
            let palette: [Character:Color] = ["k":.black,"h":[Color.orange,.purple,.teal,.red,.cyan,.yellow][index%6],"s":Color(red:1,green:0.77,blue:0.53),"c":[Color.red,.indigo,.green,.brown,.blue,.gray][index%6],"y":.yellow,"w":.white,"b":.brown]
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
