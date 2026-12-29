import SwiftUI
import MetalKit

struct Battlefield: NSViewRepresentable {
    let renderer: Renderer
    func makeNSView(context: Context) -> GameView {
        let v = GameView(frame:.zero)
        v.renderer = renderer
        v.state = renderer.state
        v.wantsLayer = true
        v.metalLayer.device = renderer.device
        return v
    }
    func updateNSView(_ view: GameView,context: Context) {}
}

final class GameView: NSView {
    weak var state: Session?
    var renderer: Renderer?
    private var display: MetalDisplayThread?
    private var backingScale: CGFloat = 1
    private var screenRate = 60
    private var windowVisible = false
    var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    override func makeBackingLayer() -> CALayer {
        let layer = CAMetalLayer()
        layer.pixelFormat = .bgra8Unorm
        // The backdrop covers the drawable and writes alpha 1.
        layer.isOpaque = !benchmarkAlphaLayer
        layer.maximumDrawableCount = 3
        return layer
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let notifications = NotificationCenter.default
        notifications.removeObserver(self)
        display?.stop(); display = nil
        windowVisible = false
        guard let window, let renderer else { return }
        let output = MetalDisplayThread(layer: metalLayer, renderer: renderer, view: self)
        display = output
        for name in [NSWindow.didChangeScreenNotification, NSWindow.didChangeBackingPropertiesNotification,
                     NSWindow.didChangeOcclusionStateNotification] {
            notifications.addObserver(self,selector:#selector(displayStateChanged),name:name,object:window)
        }
        notifications.addObserver(self,selector:#selector(displayStateChanged),
                                  name:NSApplication.didChangeScreenParametersNotification,object:nil)
        refreshDisplayState()
        if metalLayer.drawableSize.width < 1 || metalLayer.drawableSize.height < 1 {
            metalLayer.drawableSize = CGSize(width:max(1,bounds.width*backingScale),
                                             height:max(1,bounds.height*backingScale))
        }
        if windowBenchmark { print("Battlefield layer \(metalLayer.isOpaque ? "opaque" : "with alpha compositing")") }
        output.start()
    }
    deinit { display?.stop() }

    // Read AppKit display state when it changes. The per-frame viewport
    // update can then use cached values without querying WindowServer.
    @objc private func displayStateChanged(_ notification: Notification) { refreshDisplayState() }

    private func refreshDisplayState() {
        guard let window else { return }
        backingScale = window.backingScaleFactor
        screenRate = max(30,window.screen?.maximumFramesPerSecond ?? 60)
        windowVisible = window.occlusionState.contains(.visible)
        if metalLayer.contentsScale != backingScale { metalLayer.contentsScale = backingScale }
        updateScene()
    }

    fileprivate func updateScene() {
        guard let state, windowVisible else {
            display?.capHiddenWindow()
            return
        }
        let requested = state.stopped ? 30 : state.prefs.fps
        let rate = min(requested, screenRate)
        renderer?.prepare(view:self,backing:backingScale,fps:rate)
        display?.setRate(rate)
    }
    var dragDistance: CGFloat = 0
    override var acceptsFirstResponder: Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner as? GameView === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.mouseMoved,.mouseEnteredAndExited,.inVisibleRect],owner:self,userInfo:nil))
    }
    func locate(_ event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        state?.pointerInside = true
        state?.pointer = V(Float(p.x),Float(isFlipped ? p.y : bounds.height-p.y))
    }
    override func mouseExited(with event:NSEvent) {
        state?.pointerInside = false; state?.guide.clear()
    }
    override func mouseMoved(with event:NSEvent) { locate(event) }
    override func mouseDown(with event:NSEvent) {
        locate(event); state?.click(repeatBuild:event.modifierFlags.contains(.shift))
    }
    override func rightMouseDown(with event:NSEvent) { dragDistance = 0 }
    override func rightMouseDragged(with event:NSEvent) {
        guard let s = state, !s.stopped else { return }
        dragDistance += abs(event.deltaX)+abs(event.deltaY)
        s.pan += s.camera.worldDelta(V(Float(event.deltaX),Float(event.deltaY)))
        s.clampPan()
    }
    override func otherMouseDragged(with event:NSEvent) { rightMouseDragged(with:event) }
    override func rightMouseUp(with event:NSEvent) {
        if dragDistance < 4 { state?.change(save:false) { $0.focus = nil }; state?.clear() }
    }
    override func scrollWheel(with event:NSEvent) {
        guard let s = state, !s.stopped else { return }
        locate(event); s.magnify(Float(event.scrollingDeltaY)*(event.hasPreciseScrollingDeltas ? 0.005 : 0.1))
    }
    override func magnify(with event:NSEvent) {
        guard let s = state, !s.stopped else { return }
        locate(event); s.magnify(Float(event.magnification))
    }
}

// Keep the display deadline independent from AppKit and SwiftUI layout.
private final class MetalDisplayThread: NSObject, CAMetalDisplayLinkDelegate {
    let layer: CAMetalLayer
    let renderer: Renderer
    private let lock = NSLock()
    private var runLoop: CFRunLoop?
    private weak var view: GameView?
    private var stopped = false
    private var rate = 60
    private var updatePending = false
    private var visible = true

    init(layer: CAMetalLayer, renderer: Renderer, view: GameView) {
        self.layer = layer
        self.renderer = renderer
        self.view = view
    }

    func start() {
        let thread = Thread { [self] in
            let loop = CFRunLoopGetCurrent()!
            guard lock.withLock({
                guard !stopped else { return false }
                runLoop = loop
                return true
            }) else { return }
            let link = CAMetalDisplayLink(metalLayer: layer)
            link.delegate = self
            link.preferredFrameLatency = 2
            link.add(to: .current, forMode: .default)
            CFRunLoopRun()
            link.invalidate()
        }
        thread.name = "VOIDWARD Metal Display"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    func stop() {
        let loop = lock.withLock {
            stopped = true
            return runLoop
        }
        if let loop {
            CFRunLoopPerformBlock(loop, CFRunLoopMode.defaultMode.rawValue) { CFRunLoopStop(loop) }
            CFRunLoopWakeUp(loop)
        }
    }

    func capHiddenWindow() { lock.withLock { visible = false; rate = 15 } }
    func setRate(_ value: Int) { lock.withLock { visible = true; rate = value } }

    func metalDisplayLink(_ link: CAMetalDisplayLink, needsUpdate update: CAMetalDisplayLink.Update) {
        autoreleasepool {
            let target = update.targetPresentationTimestamp
            let index = renderer.benchmarkTrace?.begin(callback:CACurrentMediaTime(),deadline:update.targetTimestamp,target:target)
            let (displayRate, shouldDraw, shouldUpdate) = lock.withLock {
                let enqueue = !stopped && !updatePending
                if enqueue { updatePending = true }
                return (rate, visible && !stopped, enqueue)
            }
            if link.preferredFrameRateRange.preferred != Float(displayRate) {
                let fps = Float(displayRate)
                link.preferredFrameRateRange = CAFrameRateRange(minimum:fps,maximum:fps,preferred:fps)
            }

            // A blocked main thread coalesces viewport updates. The display
            // thread advances the game regardless of when AppKit can reply.
            if shouldUpdate {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.lock.withLock { self.updatePending = false }
                    self.view?.updateScene()
                }
            }
            if shouldDraw { renderer.draw(update.drawable,target:target,traceIndex:index) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let s = Session()
    var window: NSWindow!
    var monitor: Any?
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let device = MTLCreateSystemDefaultDevice() else { return fail("VOIDWARD requires a Metal GPU.") }
        let renderer: Renderer
        do { renderer = try Renderer(device,s) } catch { return fail("Metal startup failed. \(error)") }
        if let trace = renderer.benchmarkTrace { s.beginWindowBenchmark(trace) }
        else { s.load(); s.sound = Sound(); s.sound?.update(s.prefs,active:true) }
        makeMenu()
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width:1280,height:800)
        let size = NSSize(width:min(1380,screen.width*0.92),height:min(870,screen.height*0.91))
        window = NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.delegate = self; window.title = "VOIDWARD"; window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true; window.backgroundColor = .black
        window.appearance = NSAppearance(named:.darkAqua)
        window.contentView = NSHostingView(rootView:Interface(s:s,renderer:renderer).ignoresSafeArea())
        window.contentMinSize = NSSize(width:1040,height:680); window.center()
        if !windowBenchmark { window.setFrameAutosaveName("VOIDWARD.station") }
        window.acceptsMouseMovedEvents = true; window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]) { [weak self] event in
            self?.key(event) == true ? nil : event
        }
    }
    func fail(_ reason:String) {
        let alert = NSAlert(); alert.messageText = "Unable to open VOIDWARD"; alert.informativeText = reason
        alert.runModal(); NSApp.terminate(nil)
    }
    func windowDidResignKey(_ notification: Notification) {
        // A key-up can be delivered to another app after switching away.
        s.keys.removeAll()
        s.pointerInside = false
        s.guide.clear()
    }
    func key(_ event:NSEvent) -> Bool {
        let code = event.keyCode
        if event.type == .keyUp { s.keys.remove(code); return false }
        if event.modifierFlags.contains(.command) { return false }
        if code == 53 { if !event.isARepeat { s.back() }; return true }
        guard let g = s.game, !s.stopped, window.isKeyWindow else { return false }
        if (123...126).contains(code) { s.keys.insert(code); return true }
        if event.isARepeat { return true }
        let ch = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if let i = [18,19,20,21,23,22,26,28,25,29,27,24,33,30,42,41].firstIndex(of:Int(code)) {
            if i < 4 && event.modifierFlags.contains(.shift) { s.change { $0.divert(i) } }
            else { s.choose(i) }
        } else if let i = powerKeys.firstIndex(of:ch.uppercased()) { s.choose(i+weapons.count) }
        else if code == 36 { s.launch() }
        else if code == 49 && !g.mission.pain { s.speed = s.speed == 0 ? 1 : 0 }
        else if code == 115 || ch == "c" { s.home() }
        else if ch == "u" { s.upgradeAll() }
        else if ch == "i" { s.panel = .records }
        else if ch == "f" { s.change(save:false) { $0.focus = nil } }
        else { return false }
        return true
    }
    func makeMenu() {
        let menu = NSMenu()
        func group(_ title:String) -> NSMenu {
            let item = NSMenuItem(); menu.addItem(item)
            let m = NSMenu(title:title); item.submenu = m; return m
        }
        let app = group("VOIDWARD")
        app.addItem(withTitle:"About VOIDWARD",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(withTitle:"Settings…",action:#selector(settings),keyEquivalent:",").target = self
        app.addItem(.separator())
        app.addItem(withTitle:"Hide VOIDWARD",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Quit VOIDWARD",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = group("Edit")
        for (name,selector) in [("Cut","cut:"),("Copy","copy:"),("Paste","paste:"),("Select All","selectAll:")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(selector),keyEquivalent:["Cut":"x","Copy":"c","Paste":"v","Select All":"a"][name]!)
        }
        let window = group("Window")
        window.addItem(withTitle:"Minimize",action:#selector(NSWindow.miniaturize(_:)),keyEquivalent:"m")
        window.addItem(withTitle:"Zoom",action:#selector(NSWindow.zoom(_:)),keyEquivalent:"")
        window.addItem(withTitle:"Enter Full Screen",action:#selector(NSWindow.toggleFullScreen(_:)),keyEquivalent:"f").keyEquivalentModifierMask = [.command,.control]
        NSApp.windowsMenu = window
        let help = group("Help")
        help.addItem(withTitle:"Field Guide",action:#selector(guide),keyEquivalent:"?").target = self
        NSApp.mainMenu = menu
    }
    @objc func settings() { s.panel = .settings }
    @objc func guide() { s.panel = .manual }
    func applicationWillResignActive(_ notification: Notification) {
        s.keys.removeAll(); s.sound?.update(s.prefs,active:false)
        if !windowBenchmark && s.game != nil && !s.stopped { s.panel = .pause }
        s.save()
    }
    func applicationDidBecomeActive(_ notification: Notification) { s.sound?.update(s.prefs,active:true) }
    func windowDidMiniaturize(_ notification:Notification) {
        if s.game != nil && !s.stopped { s.panel = .pause; s.save() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification:Notification) { s.save(); s.flushSaves() }
}
