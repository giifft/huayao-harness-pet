import AppKit

// MARK: - 透明置顶窗口

final class PetWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless],
                   backing: .buffered,
                   defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isMovableByWindowBackground = false
        ignoresMouseEvents = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
    }
}

// MARK: - 场景视图

final class PetSceneView: NSView {
    var pose: PetPose? { didSet { needsDisplay = true } }
    var feedbackPose: PetPose? { didSet { needsDisplay = true } }
    var mirrored = false { didSet { needsDisplay = true } }
    var activity: AgentState = .idle {
        didSet {
            if activity != oldValue { resumeStatusPoses() }
        }
    }
    var lowBalance = false
    private var showsManualPose = false

    // 显示参数
    var portraitSide: CGFloat = 300
    private let statusSpace: CGFloat = 30
    // 顶部留给气泡：需容纳 3 行中文（约 20pt/行）+ 名字 + 内边距 + 尖角

    private var dragOrigin: NSPoint?
    private var windowOrigin: NSPoint?
    private var didDrag = false
    private var hopTimer: Timer?
    private var hopOffset: CGFloat = 0

    var onClick: (() -> Void)?
    var onDragEnded: (() -> Void)?
    var onZoom: ((CGFloat) -> Void)?
    var hitTestAlpha: Bool = true

    // MARK: 布局

    var renderedPose: PetPose? { showsManualPose ? pose : feedbackPose ?? pose }

    func showManualPose(_ pose: PetPose?) {
        showsManualPose = true
        self.pose = pose
    }

    func resumeStatusPoses() {
        showsManualPose = false
        needsDisplay = true
    }

    private var restingPoseFrame: NSRect {
        NSRect(x: (bounds.width - portraitSide) / 2,
               y: statusSpace, width: portraitSide, height: portraitSide)
    }

    var poseFrame: NSRect { restingPoseFrame.offsetBy(dx: 0, dy: hopOffset) }

    var visiblePortraitFrame: NSRect? {
        guard let pose = renderedPose else { return nil }
        let frame = restingPoseFrame
        let visible = pose.visibleBounds
        let rect = NSRect(x: frame.minX + visible.minX * frame.width,
                          y: frame.minY + visible.minY * frame.height,
                          width: visible.width * frame.width, height: visible.height * frame.height)
        return rect.applying(poseTransform(frame))
    }

    var petalFrame: NSRect {
        guard let visible = visiblePortraitFrame else { return .zero }
        let width = min(bounds.width, max(240, visible.width + 28))
        let top = min(bounds.maxY, visible.maxY + BubbleLayout.portraitHeadroom)
        return NSRect(x: visible.midX - width / 2, y: statusSpace,
                      width: width, height: top - statusSpace).intersection(bounds)
    }

    private var portraitBaseline: CGFloat {
        poseFrame.minY + portraitSide * (128.0 / 1728.0)
    }

    private func poseTransform(_ frame: NSRect) -> CGAffineTransform {
        let reflect: CGFloat = mirrored && pose?.kind != .duo ? -1 : 1
        return CGAffineTransform(a: reflect, b: 0, c: 0, d: 1,
                                 tx: frame.midX * (1 - reflect), ty: 0)
    }

    func desiredSize() -> NSSize {
        NSSize(width: max(portraitSide + 28, 240), height: portraitSide + BubbleLayout.portraitHeadroom + statusSpace)
    }

    // MARK: 绘制

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        guard let pose = renderedPose else { return }
        let f = poseFrame
        // 地面阴影
        let shadowW = f.width * 0.62
        let shadowH: CGFloat = 9
        let sx = f.midX - shadowW / 2
        let sy = portraitBaseline - 2
        ctx.saveGState()
        let colors = [NSColor.black.withAlphaComponent(0.16).cgColor,
                      NSColor.black.withAlphaComponent(0).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: colors, locations: [0, 1]) {
            ctx.saveGState()
            ctx.translateBy(x: sx + shadowW / 2, y: sy + shadowH / 2)
            ctx.scaleBy(x: 1, y: shadowH / shadowW * 2)
            ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0,
                                   endCenter: .zero, endRadius: shadowW / 2, options: [])
            ctx.restoreGState()
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.concatenate(poseTransform(f))
        ctx.draw(pose.cgImage, in: f)
        ctx.restoreGState()
    }

    // MARK: 命中测试（按像素透明度）

    override func hitTest(_ point: NSPoint) -> NSView? {
        // point 在父视图坐标（此处即窗口内容坐标，因为本视图铺满）
        guard bounds.contains(point) else { return nil }
        guard hitTestAlpha else { return self }
        return containsOpaquePixel(at: point) ? self : nil
    }

    private func containsOpaquePixel(at point: NSPoint) -> Bool {
        let frame = poseFrame
        guard let pose = renderedPose else { return false }
        let imagePoint = point.applying(poseTransform(frame).inverted())
        guard frame.contains(imagePoint) else { return false }
        return pose.isOpaque(atNormalized: NSPoint(x: (imagePoint.x - frame.minX) / frame.width,
                                                   y: (imagePoint.y - frame.minY) / frame.height))
    }

    // MARK: 拖拽与点击

    private func hopOnClick() {
        guard hopTimer == nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let startedAt = ProcessInfo.processInfo.systemUptime
        let duration = 0.3
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let progress = (ProcessInfo.processInfo.systemUptime - startedAt) / duration
            if progress >= 1 {
                self.hopOffset = 0
                self.hopTimer = nil
                timer.invalidate()
            } else {
                self.hopOffset = CGFloat(5 * sin(.pi * progress))
            }
            self.needsDisplay = true
        }
        hopTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    override func mouseDown(with event: NSEvent) {
        didDrag = false
        dragOrigin = NSEvent.mouseLocation
        windowOrigin = window?.frame.origin
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragOrigin, let wo = windowOrigin, let win = window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - start.x
        let dy = now.y - start.y
        if !didDrag && hypot(dx, dy) > 3 {
            didDrag = true
        }
        guard didDrag else { return }
        win.setFrameOrigin(NSPoint(x: wo.x + dx, y: wo.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        defer { dragOrigin = nil; windowOrigin = nil }
        if didDrag {
            didDrag = false
            onDragEnded?()
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if containsOpaquePixel(at: point) {
            hopOnClick()
            onClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = menu else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: 滚轮缩放

    override func scrollWheel(with event: NSEvent) {
        guard event.modifierFlags.contains(.command) else {
            super.scrollWheel(with: event)
            return
        }
        guard event.scrollingDeltaY != 0 else { return }
        onZoom?(event.scrollingDeltaY > 0 ? 0.04 : -0.04)
    }
}
