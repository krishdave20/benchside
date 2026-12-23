import SwiftUI

/// The bench with Erlen on it, and a shelf of things to put on him or in him. Everything on the shelf
/// can be dragged, and a tap does the same thing.
struct ErlenScene: View {
    let said: Reply
    let reactions: Int
    let react: (Reply) -> Void
    @State private var play = BenchPlay()
    @State private var width: CGFloat = 350
    @AppStorage(FlaskOutfit.key) private var outfit = FlaskOutfit.none
    @AppStorage(FlaskLiquid.key) private var liquid = FlaskLiquid.copperSulfate
    @Environment(\.staysStill) private var staysStill

    private var layout: BenchLayout { BenchLayout(width: width) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            furniture
            ForEach(FlaskLiquid.allCases) { bottle($0) }
            flask
            gear(.labCoat)
            gear(.goggles)
            gear(.partyHat)
            ForEach(FlaskLiquid.allCases) { dropper($0) }
            if play.isDropFalling { FallingDrop(color: play.pouring?.color ?? liquid.color, layout: layout) }
            pad
        }
        .frame(maxWidth: .infinity, minHeight: BenchLayout.height, maxHeight: BenchLayout.height, alignment: .topLeading)
        .background {
            GeometryReader { box in
                Color.clear.onChange(of: box.size.width, initial: true) { _, now in width = now }
            }
        }
        // Places are counted from the left, whichever way the phone's language runs.
        .environment(\.layoutDirection, .leftToRight)
        .onDisappear { if let left = play.stop() { liquid = left } }
    }

    // MARK: Bench and shelf

    private var furniture: some View {
        ZStack(alignment: .topLeading) {
            plank(height: BenchLayout.benchHeight)
                .padding(.horizontal, -SettingsStyle.margin)
                .offset(y: BenchLayout.benchTop)
            plank(height: 12).offset(y: BenchLayout.shelfTop)
            Circle()
                .fill(Look.agar)
                .overlay { Circle().stroke(Look.ink, lineWidth: 2) }
                .frame(width: 11, height: 11)
                .position(x: layout.hook.midX, y: layout.hook.midY - 27)
        }
        .accessibilityHidden(true)
    }

    private func plank(height: CGFloat) -> some View {
        Look.agar
            .frame(height: height)
            .overlay { Rectangle().stroke(Look.ink, lineWidth: Look.line) }
    }

    private func bottle(_ choice: FlaskLiquid) -> some View {
        let slot = layout.slot(.dropper(choice))
        return DropperBottle(color: choice.color)
            .background(alignment: .bottom) {
                // The one in use stands on a swipe of highlighter.
                if choice == liquid { Capsule().fill(Look.highlighter).frame(width: slot.width - 4, height: 16).offset(y: -2) }
            }
            .position(x: slot.midX, y: BenchLayout.shelfTop - DropperBottle.size.height / 2)
            .accessibilityHidden(true)
    }

    // MARK: Erlen

    private var flask: some View {
        // What he wears is drawn by `gear`, so that it can come off.
        Labware(kind: .flask, mood: said.mood, outfit: FlaskOutfit.none, stir: play.stir)
            .modifier(OnErlen(move: said.move, plays: reactions, lean: play.lean, layout: layout))
            .accessibilityElement()
            .accessibilityLabel(Copy.text("meet.poke", FlaskName.current))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { poke() }
            .accessibilityAction(named: Copy.text("meet.swirl")) { if !staysStill { play.swirlOnce() } }
    }

    private func gear(_ item: FlaskOutfit) -> some View {
        let isWorn = item == outfit && !play.isHolding(.gear(item))
        let place = play.place(of: item, isWorn: isWorn, in: layout)
        let isAside = isWorn && item == .partyHat && play.isDropperOut
        return GearDrawing(gear: item, scale: BenchLayout.scale, isHung: !isWorn)
            .rotationEffect(.degrees(isAside ? 38 : 0))
            .scaleEffect(place.scale)
            .position(
                x: place.center.x - layout.flaskFrame.minX + (isAside ? 58 : 0), y: place.center.y - layout.flaskFrame.minY)
            // Only what he wears moves along with him.
            .modifier(OnErlen(
                move: said.move, plays: isWorn ? reactions : nil, lean: isWorn ? play.lean : 0, layout: layout))
            .animation(staysStill ? nil : .spring(duration: 0.35, bounce: 0.3), value: place.kind)
            .animation(staysStill ? nil : .spring(duration: 0.3), value: isAside)
            .zIndex(play.isHolding(.gear(item)) ? 1 : 0)
            .modifier(OnShelf(
                label: Copy.text("look.outfit.\(item.rawValue)"), isChosen: item == outfit, frame: layout.slot(.gear(item))
            ) { toggle(item) })
    }

    private func dropper(_ choice: FlaskLiquid) -> some View {
        let center = play.center(of: choice, in: layout)
        return Dropper(color: choice.color)
            .position(center)
            .animation(staysStill || play.isHolding(.dropper(choice)) ? nil : .spring(duration: 0.35, bounce: 0.15), value: center)
            .zIndex(play.isHolding(.dropper(choice)) ? 1 : 0)
            .modifier(OnShelf(
                label: Copy.text(
                    "meet.liquid", Copy.text("look.liquid.\(choice.rawValue)"), Copy.text("look.liquid.\(choice.rawValue).color")),
                isChosen: choice == liquid, frame: layout.slot(.dropper(choice))
            ) { pour(choice, flies: true) })
    }

    // MARK: Touch

    private var pad: some View {
        DragPad(
            isTouchable: { layout.tapTarget(at: $0) != nil || layout.dragTarget(at: $0, wearing: outfit) != nil },
            begin: { start, speed in
                let target = layout.dragTarget(at: start, wearing: outfit)
                // Up and down on Erlen scrolls the page. Only a sideways drag swirls him.
                if target == .flask, staysStill || abs(speed.dx) < abs(speed.dy) * 1.2 { return false }
                return play.pickUp(target, wearing: outfit)
            },
            move: { moved in
                if let choice = play.drag(moved, in: layout) { pour(choice, flies: false) }
            },
            end: { finished in
                guard let dropped = play.letGo(in: layout) else { return }
                if finished { wear(dropped.isOnErlen ? dropped.item : .none) }
            },
            tap: { point in
                switch layout.tapTarget(at: point) {
                case .flask: poke()
                case .thing(.gear(let item)): toggle(item)
                case .thing(.dropper(let choice)): pour(choice, flies: true)
                case nil: break
                }
            })
            .accessibilityHidden(true)
    }

    // MARK: What happens

    private func poke() {
        react(Reply.poke(play.pokes, filledWith: liquid))
        play.pokes += 1
    }

    private func toggle(_ item: FlaskOutfit) { wear(item == outfit ? .none : item) }

    private func wear(_ item: FlaskOutfit) {
        // Dropped where it already was, so nothing happened.
        guard item != outfit else { return }
        outfit = item
        react(Reply.wearing(item))
    }

    private func pour(_ choice: FlaskLiquid, flies: Bool) {
        guard !staysStill else {
            liquid = choice
            return react(Reply.filled(with: choice))
        }
        play.pour(choice, flies: flies, over: liquid.color) {
            liquid = choice
            react(Reply.filled(with: choice))
        }
    }
}

/// Puts a drawing where the flask stands, and moves it the way the flask moves.
private struct OnErlen: ViewModifier {
    let move: Move
    /// Nil for something that is not on him.
    let plays: Int?
    let lean: Double
    let layout: BenchLayout
    @State private var count = 0

    func body(content: Content) -> some View {
        content
            .frame(width: BenchLayout.flask.width, height: BenchLayout.flask.height)
            .moves(move, on: count)
            .rotationEffect(.degrees(lean), anchor: .bottom)
            .offset(x: layout.flaskFrame.minX, y: layout.flaskFrame.minY)
            // Putting something on also changes this from nil, so it hops along from the start.
            .onChange(of: plays) { _, now in if now != nil { count += 1 } }
    }
}

/// What VoiceOver, Switch Control and Voice Control see of a thing on the shelf.
private struct OnShelf: ViewModifier {
    let label: String
    let isChosen: Bool
    let frame: CGRect
    let use: () -> Void

    func body(content: Content) -> some View {
        content.accessibilityHidden(true).overlay(alignment: .topLeading) {
            Color.clear
                .frame(width: frame.width, height: frame.height)
                .accessibilityElement()
                .accessibilityLabel(label)
                .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { use() }
                .offset(x: frame.minX, y: frame.minY)
        }
    }
}

private struct FallingDrop: View {
    let color: Color
    let layout: BenchLayout
    @State private var hasFallen = false

    var body: some View {
        Circle()
            .fill(color)
            .overlay { Circle().stroke(Look.ink, lineWidth: 2) }
            .frame(width: 11, height: 14)
            .position(x: layout.neck.x, y: hasFallen ? layout.liquidTop : layout.neck.y - 6)
            .onAppear { withAnimation(.easeIn(duration: BenchPlay.fall)) { hasFallen = true } }
            .accessibilityHidden(true)
    }
}
