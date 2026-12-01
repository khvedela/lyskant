// The glass panel: Main (the pad in miniature), Signals (integrations), Pads (devices).
import AppKit
import SwiftUI

extension RGB {
    var color: Color { Color(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255) }
    var luminance: Double { (0.299 * Double(r) + 0.587 * Double(g) + 0.114 * Double(b)) / 255 }
    var hueDegrees: Double? {
        let R = Double(r) / 255, G = Double(g) / 255, B = Double(b) / 255
        let mx = max(R, G, B), mn = min(R, G, B), d = mx - mn
        guard d > 0.05 else { return nil }
        var h: Double
        if mx == R { h = (G - B) / d } else if mx == G { h = (B - R) / d + 2 } else { h = (R - G) / d + 4 }
        h *= 60
        return h < 0 ? h + 360 : h
    }
    /// Lift very dark frames so the on-screen preview still reads as lit.
    var previewBoosted: RGB {
        let m = max(r, g, b)
        guard m > 0, m < 90 else { return self }
        return scaled(90.0 / Double(m))
    }
}

// MARK: - Window

/// Borderless transparent panel. The SwiftUI root owns the glass shape and its shadow;
/// the window tracks the content's size with its top edge pinned under the menu bar.
final class GlassPanel: NSPanel {
    static let width: CGFloat = 300
    static let margin: CGFloat = 24
    private var monitor: Any?
    private var fitGeneration = 0
    var onShow: (() -> Void)?

    init<V: View>(content: V) {
        let size = NSSize(width: Self.width + Self.margin * 2, height: 520)
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let host = NSHostingView(rootView: content)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        host.sizingOptions = []
        host.safeAreaRegions = []
        contentView = host
    }

    override var canBecomeKey: Bool { true }

    func fit(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != frame.size else { return }
        let apply = { [weak self] in
            guard let self else { return }
            let top = self.frame.maxY
            self.setFrame(NSRect(x: self.frame.minX, y: top - size.height, width: size.width, height: size.height), display: true)
        }
        fitGeneration += 1
        let gen = fitGeneration
        if size.height < frame.height && isVisible {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                if self?.fitGeneration == gen { apply() }
            }
        } else {
            apply()
        }
    }

    func show(below button: NSStatusBarButton) {
        guard let bw = button.window else { return }
        if let host = contentView {
            host.layoutSubtreeIfNeeded()
            let s = host.fittingSize
            if s.height > 0 { setContentSize(s) }
        }
        let anchor = bw.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = bw.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        var x = anchor.midX - frame.width / 2
        x = min(max(x, screen.minX - Self.margin + 8), screen.maxX - frame.width + Self.margin - 8)
        setFrameOrigin(NSPoint(x: x, y: anchor.minY - 6 - frame.height + Self.margin / 2))

        onShow?()
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            animator().alphaValue = 1
        }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismiss()
        }
    }

    func dismiss() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; animator().alphaValue = 0 }) { [weak self] in
            self?.orderOut(nil)
        }
    }

    override func cancelOperation(_ sender: Any?) { dismiss() }
}

// MARK: - Shared pieces

enum Metric {
    static let corner: CGFloat = 26
    static let pad: CGFloat = 14
    static let gap: CGFloat = 10
    static let module: CGFloat = 16
}

let springy = Animation.spring(response: 0.35, dampingFraction: 0.85)

struct Module<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: Metric.module, style: .continuous))
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

enum Page { case main, signals, pads }

// MARK: - Root

struct PanelView: View {
    @ObservedObject var pad: AppController
    let frame: FrameModel
    let onSize: (CGSize) -> Void
    @State private var zoneTarget = 0
    @State private var showHue = false

    var body: some View {
        ZStack(alignment: .top) {
            switch pad.page {
            case .main:
                main.transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            case .signals:
                SignalsPage(pad: pad, back: { pad.page = .main })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .pads:
                PadsPage(pad: pad, back: { pad.page = .main })
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(Metric.pad)
        .frame(width: GlassPanel.width)
        .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .glassEffect(.regular.tint(Color(nsColor: .windowBackgroundColor).opacity(0.6)),
                     in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: Metric.corner, style: .continuous)
                .fill(.black.opacity(0.001))
                .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
        )
        .animation(springy, value: pad.page)
        .padding(.horizontal, GlassPanel.margin)
        .padding(.top, GlassPanel.margin / 2)
        .padding(.bottom, GlassPanel.margin * 1.5)
        .fixedSize()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize($0) }
        .ignoresSafeArea()
        .tint(pad.accent.color)
    }

    private var main: some View {
        VStack(spacing: Metric.gap) {
            Hero(pad: pad, frame: frame, zoneTarget: $zoneTarget)
            if !pad.activeSignals.isEmpty {
                NowStrip(pad: pad).transition(.opacity.combined(with: .move(edge: .top)))
            }
            PillSlider(value: $pad.brightness, range: 0.05...1, symbol: "sun.max.fill", height: 36, label: "Brightness")
            colours
            effects
            if pad.effect != .solid {
                PillSlider(value: $pad.speed, range: 0.25...3, symbol: "tortoise.fill", height: 28, label: "Speed")
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            footer
        }
        .animation(springy, value: pad.effect)
        .animation(springy, value: showHue)
        .animation(springy, value: pad.activeSignals.isEmpty)
    }

    private var colours: some View {
        Module {
            VStack(spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 12), count: 7), spacing: 12) {
                    ForEach(presets) { p in
                        Swatch(a: p.a, b: p.b, selected: pad.isSelected(p)) { zoneTarget = 0; pad.apply(p) }
                            .help(p.name)
                            .accessibilityLabel(p.name)
                    }
                    CustomSwatch(current: pad.color(forZone: zoneTarget), selected: pad.isCustom || showHue) { showHue.toggle() }
                        .help("Custom colour")
                        .accessibilityLabel("Custom colour")
                }
                if showHue {
                    HueTrack(hue: Binding(
                        get: { pad.color(forZone: zoneTarget).hueDegrees ?? 0 },
                        set: { pad.setColor(RGB.hue($0), zone: zoneTarget) }))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(12)
        }
    }

    private var effects: some View {
        HStack(spacing: 8) {
            ForEach(Effect.allCases) { e in
                let on = pad.effect == e
                Button { pad.isOn = true; pad.effect = e } label: {
                    VStack(spacing: 4) {
                        Image(systemName: e.symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(on ? pad.accent.color : .secondary)
                            .frame(height: 18)
                        Text(e.label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(on ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(.primary.opacity(on ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(e.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button { pad.page = .signals } label: {
                HStack(spacing: 6) {
                    Image(systemName: "dot.radiowaves.left.and.right").font(.system(size: 11, weight: .medium))
                    Text("Signals").font(.system(size: 11, weight: .medium))
                    Text("\(pad.enabled.count)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(.primary.opacity(0.1), in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Signals, \(pad.enabled.count) on")

            if pad.timerEnd != nil {
                Button { pad.stopTimer() } label: {
                    Label("Stop focus", systemImage: "stop.fill").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                if pad.timerEnd == nil {
                    Menu("Focus Timer") {
                        ForEach([15, 25, 50], id: \.self) { m in Button("\(m) minutes") { pad.startTimer(minutes: Double(m)) } }
                    }
                } else {
                    Button("Stop Focus Timer") { pad.stopTimer() }
                }
                Toggle("Quiet Hours", isOn: $pad.quietHours)
                Divider()
                Button("Pads & Supported Models…") { pad.page = .pads }
                Toggle("Open at Login", isOn: Binding(get: { pad.launchAtLogin }, set: { pad.launchAtLogin = $0 }))
                Divider()
                Button("Quit Lyskant") { NSApp.terminate(nil) }.keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 15))
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .foregroundStyle(.secondary)
            .accessibilityLabel("More")
        }
        .frame(height: 28)
        .padding(.horizontal, 2)
    }
}

// MARK: - Now strip

struct NowStrip: View {
    @ObservedObject var pad: AppController
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(pad.activeSignals.prefix(6)) { s in
                    Button { pad.dismiss(s) } label: {
                        HStack(spacing: 6) {
                            Circle().fill(s.color.color).frame(width: 7, height: 7)
                            Text(s.title).font(.system(size: 11)).lineLimit(1)
                            Image(systemName: "xmark").font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                    .help("Dismiss")
                    .accessibilityLabel("\(s.title), dismiss")
                }
            }
        }
        .frame(height: 24)
    }
}

// MARK: - Hero: the pad in miniature

struct Hero: View {
    @ObservedObject var pad: AppController
    @ObservedObject var frame: FrameModel
    @Binding var zoneTarget: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Module {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pad.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(pad.statusText)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                            .animation(.easeOut(duration: 0.2), value: pad.statusText)
                    }
                    Spacer(minLength: 8)
                    PowerButton(on: pad.isOn, tint: pad.accent) { pad.isOn.toggle() }
                }
                Spacer(minLength: 14)
                mat.frame(height: 64).padding(.horizontal, 12)
                Spacer(minLength: 10)
                Text(zoneHint)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .animation(.easeOut(duration: 0.2), value: zoneTarget)
            }
            .padding(14)
            .frame(height: 172)
        }
    }

    private var zoneHint: String {
        if pad.pads.isEmpty { return "Plug in a supported pad to start" }
        if pad.layout == .single { return "This pad has one lighting zone" }
        let (a, b) = pad.layout.names
        switch zoneTarget {
        case 1: return "Editing the \(a) edge · click again to link"
        case 2: return "Editing the \(b) edge · click again to link"
        default: return "Click the \(a) or \(b) to colour one edge"
        }
    }

    private var vertical: Bool { pad.layout == .bottomTop }

    private var lit: [RGB] {
        if reduceMotion && pad.activeSignals.isEmpty {
            let n = max(frame.zones.count, 1)
            return pad.isOn ? [RGB].split(pad.zone1, pad.zone2, zones: n).map { $0.scaled(pad.brightness) } : Array(repeating: .off, count: n)
        }
        return frame.zones
    }

    private func rim(_ zs: [RGB]) -> LinearGradient {
        let cs = zs.map { $0.previewBoosted.color }
        // Zone 1 sits at the start point: left, or the bottom edge on pads lit top/bottom.
        let (from, to): (UnitPoint, UnitPoint) = vertical ? (.bottom, .top) : (.leading, .trailing)
        guard cs.count > 1 else { return LinearGradient(colors: [cs.first ?? .clear, cs.first ?? .clear], startPoint: from, endPoint: to) }
        if cs.count == 2 {
            return LinearGradient(stops: [.init(color: cs[0], location: 0), .init(color: cs[0], location: 0.42),
                                          .init(color: cs[1], location: 0.58), .init(color: cs[1], location: 1)],
                                  startPoint: from, endPoint: to)
        }
        return LinearGradient(stops: cs.enumerated().map { .init(color: $1, location: Double($0) / Double(cs.count - 1)) },
                              startPoint: from, endPoint: to)
    }

    private var mat: some View {
        let zs = lit
        let off = zs.allSatisfy { max($0.r, $0.g, $0.b) == 0 }
        let gradient = rim(zs)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return GeometryReader { g in
            ZStack {
                shape.stroke(gradient, lineWidth: 6).blur(radius: 10).opacity(off ? 0 : 0.85)
                shape.fill(Color(white: 0.07))
                    .overlay(shape.fill(LinearGradient(colors: [.white.opacity(0.06), .clear], startPoint: .top, endPoint: .bottom)))
                shape.strokeBorder(off ? AnyShapeStyle(Color.white.opacity(0.12)) : AnyShapeStyle(gradient), lineWidth: off ? 0.5 : 2.5)
                if zoneTarget != 0 {
                    let align: Alignment = vertical ? (zoneTarget == 1 ? .bottom : .top) : (zoneTarget == 1 ? .leading : .trailing)
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.8), lineWidth: 1.25)
                        .padding(-4)
                        .mask(alignment: align) {
                            Rectangle().frame(width: vertical ? nil : g.size.width / 2 + 4,
                                              height: vertical ? g.size.height / 2 + 4 : nil)
                        }
                        .transition(.opacity)
                }
                if pad.layout != .single {
                    let (a, b) = pad.layout.names
                    let first = Color.clear.contentShape(Rectangle())
                        .onTapGesture { zoneTarget = zoneTarget == 1 ? 0 : 1 }
                        .accessibilityLabel(a.capitalized).accessibilityAddTraits(.isButton)
                    let second = Color.clear.contentShape(Rectangle())
                        .onTapGesture { zoneTarget = zoneTarget == 2 ? 0 : 2 }
                        .accessibilityLabel(b.capitalized).accessibilityAddTraits(.isButton)
                    if vertical {
                        VStack(spacing: 0) { second; first }
                    } else {
                        HStack(spacing: 0) { first; second }
                    }
                }
            }
            .animation(.easeOut(duration: 0.4), value: off)
            .animation(.easeOut(duration: 0.2), value: zoneTarget)
        }
    }
}

struct PowerButton: View {
    let on: Bool, tint: RGB, action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "power")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(on ? (tint.luminance > 0.6 ? Color.black.opacity(0.75) : .white) : .secondary)
                .frame(width: 28, height: 28)
                .background(on ? AnyShapeStyle(tint.color) : AnyShapeStyle(.primary.opacity(0.1)), in: Circle())
                .contentShape(Circle())
                .animation(.easeOut(duration: 0.25), value: on)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Power")
        .accessibilityValue(on ? "On" : "Off")
    }
}

// MARK: - Signals page

struct PageHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(.primary.opacity(0.08), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Back")
            .keyboardShortcut(.leftArrow, modifiers: [.command])
            Text(title).font(.system(size: 13, weight: .semibold))
            Spacer()
        }
    }
}

struct SignalsPage: View {
    @ObservedObject var pad: AppController
    let back: () -> Void

    var body: some View {
        VStack(spacing: Metric.gap) {
            PageHeader(title: "Signals", back: back)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    permissionBanners
                    ForEach(Integration.Group.allCases, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.rawValue)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.leading, 4)
                            Module {
                                VStack(spacing: 0) {
                                    let items = Integration.all.filter { $0.group == group }
                                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                                        SignalRow(pad: pad, item: item)
                                        if i < items.count - 1 { Divider().padding(.leading, 46).opacity(0.5) }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    Text("Colour tells you who, the pattern tells you what: a pulse means done, breathing means it's waiting on you, a flash means an error, and a fill means time. Click any icon to preview.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
            }
            .frame(height: 430)
        }
    }

    @ViewBuilder private var permissionBanners: some View {
        let needsAX = Integration.all.contains { $0.needs == .accessibility && pad.isEnabled($0.id) }
        if needsAX && !pad.badgeTrusted {
            Banner(symbol: "hand.raised.fill",
                   text: "Allow Accessibility so Lyskant can read unread counts from the Dock. Nothing else is read.",
                   action: "Allow…") { pad.openAccessibilitySettings() }
        }
        if pad.isEnabled(.calendar) && !pad.calendarAuthorized {
            Banner(symbol: "calendar", text: "Allow Calendar access to light up before meetings.",
                   action: "Allow…") { pad.setEnabled(.calendar, true) }
        }
    }
}

struct Banner: View {
    let symbol: String, text: String, action: String, perform: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(.orange).frame(width: 18)
            Text(text).font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(action, action: perform)
                .controlSize(.small)
                .buttonStyle(.bordered)
        }
        .padding(12)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SignalRow: View {
    @ObservedObject var pad: AppController
    let item: Integration
    @State private var copied = false

    var body: some View {
        let on = pad.isEnabled(item.id)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button { pad.test(item.id) } label: {
                    Image(systemName: item.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(item.color.luminance > 0.7 ? Color.primary : item.color.color)
                        .frame(width: 28, height: 28)
                        .background(item.color.color.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .help("Preview on the pad")
                .accessibilityLabel("Preview \(item.name)")

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name).font(.system(size: 12, weight: .medium))
                    Text(item.detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Toggle(item.name, isOn: Binding(get: { on }, set: { pad.setEnabled(item.id, $0) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.mini)
                    .tint(item.color.luminance > 0.7 ? Color.green : item.color.color)
            }
            if on && item.id == .onAir {
                Toggle("Count the microphone too", isOn: $pad.includeMic)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .padding(.leading, 38)
            }
            if on && item.id == .localAPI {
                HStack(spacing: 6) {
                    Text("curl -H 'X-Lyskant: 1' -d 'name=ci&color=red&pattern=flash' localhost:47811/signal")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .textSelection(.enabled)
                    Button(copied ? "Copied" : "Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString("curl -H 'X-Lyskant: 1' -d 'name=ci&color=red&pattern=flash' localhost:47811/signal", forType: .string)
                        copied = true
                    }
                    .controlSize(.mini)
                }
                .padding(.leading, 38)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}

// MARK: - Pads page

struct PadsPage: View {
    @ObservedObject var pad: AppController
    let back: () -> Void

    var body: some View {
        VStack(spacing: Metric.gap) {
            PageHeader(title: "Pads", back: back)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    section("Connected") {
                        if pad.pads.isEmpty {
                            Text("No supported pad is plugged in.")
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                        } else {
                            ForEach(pad.pads) { p in
                                let spec = DeviceRegistry.all.first { $0.name == p.name }
                                row(spec?.model ?? p.name,
                                    "\(spec?.brand ?? "") · \(p.zones) lighting zone\(p.zones == 1 ? "" : "s")",
                                    p.support, connected: true)
                            }
                        }
                    }
                    let brands = Dictionary(grouping: DeviceRegistry.all, by: \.brand).sorted { $0.key < $1.key }
                    ForEach(brands, id: \.key) { brand, specs in
                        section(brand) {
                            ForEach(Array(specs.enumerated()), id: \.offset) { _, s in
                                row(s.model, "\(s.zones) zone\(s.zones == 1 ? "" : "s")", s.support, connected: false)
                            }
                        }
                    }
                    Text("Verified models have been tested with Lyskant. Untested models use lighting protocols documented by the open-source OpenRGB project; they should work, but haven't been tried on real hardware yet. Every pad in a mix is driven at once.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
            }
            .frame(height: 430)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            Module { VStack(spacing: 0) { content() }.padding(.vertical, 2) }
        }
    }

    private func row(_ name: String, _ detail: String, _ support: Support, connected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: connected ? "checkmark.circle.fill" : "rectangle.roundedtop")
                .font(.system(size: 13))
                .foregroundStyle(connected ? Color.green : Color.secondary)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Text(detail).font(.system(size: 10.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            Text(support.rawValue)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(support == .verified ? Color.green : Color.secondary)
                .padding(.horizontal, 7)
                .frame(height: 18)
                .background((support == .verified ? Color.green : Color.primary).opacity(0.12), in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}

// MARK: - Controls

/// Control Center–style pill: the fill is the value, no thumb.
struct PillSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let symbol: String
    let height: CGFloat
    let label: String

    var body: some View {
        GeometryReader { g in
            let frac = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let fillW = max(height, g.size.width * frac)
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.08))
                Capsule().fill(.white.opacity(0.9)).frame(width: fillW)
                Image(systemName: symbol)
                    .font(.system(size: height * 0.36, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.55))
                    .frame(width: height, height: height)
            }
            .contentShape(Capsule())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let f = min(max(v.location.x / g.size.width, 0), 1)
                value = range.lowerBound + f * (range.upperBound - range.lowerBound)
            })
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(((value - range.lowerBound) / (range.upperBound - range.lowerBound)) * 100)) percent")
        .accessibilityAdjustableAction { dir in
            let step = (range.upperBound - range.lowerBound) / 10
            value = min(max(value + (dir == .increment ? step : -step), range.lowerBound), range.upperBound)
        }
    }
}

struct Swatch: View {
    let a: RGB, b: RGB, selected: Bool, action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(LinearGradient(stops: [
                        .init(color: a.color, location: 0), .init(color: a.color, location: 0.5),
                        .init(color: b.color, location: 0.5), .init(color: b.color, location: 1),
                    ], startPoint: .leading, endPoint: .trailing))
                    .overlay(Circle().strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
                    .padding(selected ? 4 : 0)
                Circle()
                    .strokeBorder(Color.primary.opacity(0.9), lineWidth: 2)
                    .scaleEffect(selected ? 1 : 0.8)
                    .opacity(selected ? 1 : 0)
            }
            .frame(width: 24, height: 24)
            .contentShape(Circle())
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: selected)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct CustomSwatch: View {
    let current: RGB, selected: Bool, action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(
                    AngularGradient(colors: stride(from: 0.0, through: 1.0, by: 1 / 12)
                        .map { Color(hue: $0, saturation: 0.9, brightness: 1) }, center: .center),
                    lineWidth: 3)
                Circle().fill(current.color).padding(6)
            }
            .frame(width: 24, height: 24)
            .scaleEffect(selected ? 1.06 : 1)
            .contentShape(Circle())
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: selected)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct HueTrack: View {
    @Binding var hue: Double
    private let knob: CGFloat = 18

    var body: some View {
        GeometryReader { g in
            let track = g.size.width - knob
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(
                        colors: stride(from: 0.0, through: 1.0, by: 1 / 12).map { Color(hue: $0, saturation: 0.95, brightness: 1) },
                        startPoint: .leading, endPoint: .trailing))
                    .frame(height: 12)
                Circle()
                    .fill(Color(hue: hue / 360, saturation: 0.95, brightness: 1))
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                    .frame(width: knob, height: knob)
                    .offset(x: track * hue / 360)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                hue = min(max((v.location.x - knob / 2) / track, 0), 0.999) * 360
            })
        }
        .frame(height: knob)
        .accessibilityElement()
        .accessibilityLabel("Hue")
        .accessibilityValue("\(Int(hue)) degrees")
        .accessibilityAdjustableAction { dir in
            hue = (hue + (dir == .increment ? 15 : -15) + 360).truncatingRemainder(dividingBy: 360)
        }
    }
}
