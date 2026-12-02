import AppKit
import SwiftUI
import QuartzCore

enum RigArt {
    static let directory = Bundle.main.resourceURL!.appendingPathComponent("Rig")
    static func image(_ name: String) -> NSImage? {
        NSImage(contentsOf: directory.appendingPathComponent(name))
    }
}

// Positions are in the illustration's top-left coordinate system. Each joint
// owns a rigid texture and inherits only its parent's translation and rotation.
private final class Joint {
    let layer = CALayer()
    let x, y: CGFloat
    static let textures = NSCache<NSString, NSImage>()
    init(_ parent: CALayer, _ x: CGFloat, _ y: CGFloat, _ name: String? = nil,
         _ left: CGFloat = 0, _ top: CGFloat = 0) {
        self.x=x; self.y=y
        layer.position=CGPoint(x:x,y:-y)
        parent.addSublayer(layer)
        guard let name else { return }
        let key=name as NSString
        guard let image=Self.textures.object(forKey:key) ?? RigArt.image(name+".png") else { return }
        Self.textures.setObject(image,forKey:key)
        let skin=CALayer()
        skin.anchorPoint=CGPoint(x:0,y:1)
        skin.position=CGPoint(x:left,y:-top)
        skin.bounds=CGRect(origin:.zero,size:image.size)
        skin.contents=image
        layer.addSublayer(skin)
    }
    func pose(_ t:Double, _ dx:Double=0,_ dy:Double=0,_ angle:Double=0) {
        layer.position=CGPoint(x:x+dx,y:-(y+dy))
        layer.setAffineTransform(CGAffineTransform(rotationAngle:-angle * .pi/180))
    }
}

private func ease(_ x:Double)->Double { (1-cos(.pi*min(1,max(0,x))))/2 }
private func beat(_ t:Double,_ start:Double,_ peak:Double,_ hold:Double,_ end:Double)->Double {
    ease((t-start)/(peak-start))*(1-ease((t-hold)/(end-hold)))
}

final class ArtworkView: NSView {
    private let world=CALayer(), room=CALayer(), cast=CALayer(), pet=CALayer()
    private var joints=[String:Joint]()
    private var drops=[CALayer]()
    private var clock:Timer?
    private var current="scene", playing=false, configured=false
    private var start=CACurrentMediaTime(), jumpStart = -100.0
    var dragPet: ((NSEvent)->Void)?
    private var singleClick:DispatchWorkItem?
    override func rightMouseDown(with event:NSEvent){
        singleClick?.cancel()
        if let dragPet {dragPet(event)} else {super.rightMouseDown(with:event)}
    }
    override func acceptsFirstMouse(for event:NSEvent?)->Bool { true }
    override func mouseDown(with event:NSEvent) {
        singleClick?.cancel()
        if event.clickCount == 2 {dragPet?(event)}
        else {downEvent=event}
    }
    private var downEvent:NSEvent?
    override func mouseDragged(with event:NSEvent) {
        if let first=downEvent {downEvent=nil;dragPet?(first)}
    }
    override func mouseUp(with event:NSEvent) {
        if downEvent != nil,dragPet != nil,event.clickCount==1 {
            let click=DispatchWorkItem {[weak self] in self?.dragPet?(event)}
            singleClick=click
            DispatchQueue.main.asyncAfter(deadline:.now()+NSEvent.doubleClickInterval,execute:click)
        }
        downEvent=nil
    }
    override init(frame:NSRect) {
        super.init(frame:frame)
        wantsLayer=true
        layer?.masksToBounds=true
        layer?.addSublayer(world)
        for l in [room,cast,pet] {world.addSublayer(l)}

        room.frame=CGRect(x:0,y:-690,width:972,height:690)
        func add(_ n:String,_ parent:CALayer,_ x:CGFloat,_ y:CGFloat,_ l:CGFloat,_ t:CGFloat) {
            joints[n]=Joint(parent,x,y,n,l,t)
        }
        let torso=Joint(cast,0,0)
        joints["body"]=torso
        let body=torso.layer
        add("dress-underlay",body,0,0,-40,-81)
        add("right-leg",body,-37,5,-18,-11)
        add("left-leg",body,-16,5,-12,-10)
        add("torso",body,0,0,-46,-67)
        add("head",body,13,-58,-81,-148)
        let head=joints["head"]!.layer
        add("braid",head,72,6,-90,-8)
        add("cup-arm",body,16,-28,-66,-37)
        add("teacup",joints["cup-arm"]!.layer,-51,-23,-15,-14)
        for i in 0..<3 {
            let drop=CALayer()
            drop.bounds=CGRect(x:0,y:0,width:3+i,height:6+i)
            drop.cornerRadius=2
            drop.backgroundColor=NSColor(calibratedRed:0.51,green:0.28,blue:0.13,alpha:1).cgColor
            joints["teacup"]!.layer.addSublayer(drop)
            drops.append(drop)
        }
        add("sleeping-tail",pet,136,40,-136,-40)
        add("sleeping-cat",pet,0,0,0,0)

    }
    required init?(coder:NSCoder){nil}
    deinit {clock?.invalidate()}
    override func viewDidMoveToWindow(){
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        if let window { NotificationCenter.default.addObserver(self,selector:#selector(refresh),name:NSWindow.didChangeOcclusionStateNotification,object:window) }
        refresh()
    }
    func render(_ mode:String,playing:Bool){
        guard !configured || current != mode || self.playing != playing else {return}
        configured=true
        if mode=="jump" && current != mode {jumpStart=CACurrentMediaTime()}
        if mode=="scene" && room.contents==nil {room.contents=RigArt.image("room.jpg")}
        current=mode; self.playing=playing
        needsLayout=true
        refresh()
    }
    @objc private func refresh(){
        let visible=playing && window?.occlusionState.contains(.visible)==true && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if visible && clock==nil {
            let timer=Timer(timeInterval:1/24,repeats:true){[weak self] _ in self?.drawPose()}
            timer.tolerance=0.003
            RunLoop.main.add(timer,forMode:.common);clock=timer
        } else if !visible {clock?.invalidate();clock=nil}
        drawPose()
    }
    override func layout(){
        super.layout()
        let scene=current=="scene"
        let w:CGFloat=scene ? 972:400, h:CGFloat=scene ? 690:438
        let scale=scene ? max(bounds.width/w,bounds.height/h):min(bounds.width/w,bounds.height/h)
        CATransaction.begin();CATransaction.setDisableActions(true)
        world.setAffineTransform(CGAffineTransform(scaleX:scale,y:scale))
        world.position=CGPoint(x:bounds.midX-w*scale/2,y:bounds.midY+h*scale/2)
        room.isHidden = !scene
        cast.position=scene ? CGPoint(x:603,y:-407):CGPoint(x:193,y:-261)
        let catScale: CGFloat = scene ? 0.78 : 0.66
        pet.setAffineTransform(CGAffineTransform(scaleX:catScale,y:catScale))
        pet.position = scene ? CGPoint(x:521,y:-499) : CGPoint(x:120,y:-352)
        pet.zPosition=1
        CATransaction.commit()
    }
    private func drawPose(){
        let now=CACurrentMediaTime(), t=clock == nil ? 0:now-start
        let scene=current=="scene", phase=t.truncatingRemainder(dividingBy:36)
        let breath=(1-cos(t*2 * .pi/4.8))/2
        let sip=scene ? beat(t.truncatingRemainder(dividingBy:8),1,3,4,6.5):beat(phase,3,5.8,7.1,10)
        let spill=scene ? 0:beat(phase,19,20.5,21.2,25)
        let reach=scene ? 0:beat(phase,20.8,22.8,23.3,26)
        let rest=current=="rest" ? beat(phase,26,29,31,35):0
        let stretch=current=="rest" ? beat(phase,11,13.5,14,17):0
        let hop=clock == nil ? 0:beat(now-jumpStart,0,0.55,0.65,1.55)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        joints["body"]?.pose(t,0,-1.7*breath-12*hop,0.8*breath+5*reach-1.5*sip)
        joints["head"]?.pose(t,0,0,3*sip+6*reach+5*rest)
        joints["braid"]?.pose(t,0,0,2*breath+2*sip-3*reach)
        joints["cup-arm"]?.pose(t,0,0,17*sip-23*reach-12*spill+12*stretch)
        joints["teacup"]?.pose(t,-8*spill,36*spill,42*spill-5*sip)
        for (i,drop) in drops.enumerated() {
            let f=ease((phase-19.7-Double(i)*0.17)/1.4)
            drop.opacity=scene ? 0:Float(sin(.pi*f))
            drop.position=CGPoint(x:-10-Double(i)*2-15*f,y:4-38*f)
        }
        joints["right-leg"]?.pose(t,0,0,2*breath+8*stretch)
        joints["left-leg"]?.pose(t,0,0,-2*breath-6*stretch)
        let flick = t.truncatingRemainder(dividingBy:17)
        let tailAngle = 7*beat(flick,12,12.65,12.8,13.65)-3*beat(flick,13.65,14.2,14.3,15)
        joints["sleeping-tail"]?.pose(t,0,0,tailAngle)
        CATransaction.commit()
    }
}
struct Artwork:NSViewRepresentable {
    var mode="scene", playing=false
    var drag:((NSEvent)->Void)?=nil
    func makeNSView(context:Context)->ArtworkView {ArtworkView(frame:.zero)}
    func updateNSView(_ view:ArtworkView,context:Context){view.dragPet=drag;view.render(mode,playing:playing)}
}
