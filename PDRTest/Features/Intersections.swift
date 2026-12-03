import SwiftUI

// MARK: - Model

/// Where a vehicle comes from.
enum Approach: CaseIterable {
    case south, west, north, east

    /// Clockwise turn of a picture drawn for a vehicle coming from the south.
    var degrees: Double {
        switch self {
        case .south: return 0
        case .west: return 90
        case .north: return 180
        case .east: return 270
        }
    }
}

enum Manoeuvre {
    case straight, left, right
    var symbol: String {
        switch self {
        case .straight: return "arrow.up"
        case .left: return "arrow.turn.up.left"
        case .right: return "arrow.turn.up.right"
        }
    }
}

enum VehicleKind { case car, tram, emergency }

struct CrossingVehicle: Identifiable {
    let id: String
    let from: Approach
    let move: Manoeuvre
    var kind: VehicleKind = .car
    var color: Color = Palette.brand
}

enum CrossingControl {
    case equal
    case mainRoad(Set<Approach>)
    case lights(green: Set<Approach>)
}

struct CrossingScenario: Identifiable {
    let id: String
    let title: String
    let control: CrossingControl
    let vehicles: [CrossingVehicle]
    /// Groups of vehicles in the order they go; a group goes together.
    let order: [[String]]
    let explanation: String
}

enum CrossingScenarios {
    static let blue = Palette.brand
    static let red = Color(hex: 0xE5484D)
    static let green = Color(hex: 0x2BA160)
    static let violet = Color(hex: 0x8E4EC6)

    static let all: [CrossingScenario] = [
        CrossingScenario(id: "s1", title: "Перешкода справа", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .east, move: .straight, color: red)],
                         order: [["B"], ["A"]],
                         explanation: "Перехрестя рівнозначних доріг: дають дорогу тим, хто наближається справа (п. 16.12). Для А автомобіль Б праворуч, тому першим їде Б."),
        CrossingScenario(id: "s2", title: "Поворот ліворуч", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .left, color: red)],
                         order: [["A"], ["B"]],
                         explanation: "Повертаючи ліворуч, водій дає дорогу зустрічним, які їдуть прямо або праворуч (п. 16.13). Б чекає, поки проїде А."),
        CrossingScenario(id: "s3", title: "Ліворуч проти праворуч", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .left, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .right, color: red)],
                         order: [["B"], ["A"]],
                         explanation: "А повертає ліворуч і має пропустити зустрічний автомобіль, що повертає праворуч (п. 16.13). Першим їде Б."),
        CrossingScenario(id: "s4", title: "Три автомобілі", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .west, move: .straight, color: red),
                                    CrossingVehicle(id: "C", from: .east, move: .straight, color: green)],
                         order: [["C"], ["A"], ["B"]],
                         explanation: "Праворуч від В нікого немає — він їде першим. Потім А (праворуч від нього вже вільно), останнім Б, для якого А був перешкодою справа (п. 16.12)."),
        CrossingScenario(id: "s5", title: "Головна дорога", control: .mainRoad([.south, .north]),
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .east, move: .straight, color: red)],
                         order: [["A"], ["B"]],
                         explanation: "Б стоїть перед знаком «Дати дорогу» на другорядній дорозі й пропускає А, що їде головною, хоча А для нього ліворуч (п. 16.11)."),
        CrossingScenario(id: "s6", title: "Двоє на головній", control: .mainRoad([.south, .north]),
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .straight, color: red),
                                    CrossingVehicle(id: "C", from: .east, move: .right, color: green)],
                         order: [["A", "B"], ["C"]],
                         explanation: "А і Б на головній дорозі їдуть прямо назустріч одне одному, їхні шляхи не перетинаються — рушають одночасно. В з другорядної дороги чекає (п. 16.11)."),
        CrossingScenario(id: "s7", title: "Поворот на головній", control: .mainRoad([.south, .north]),
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .left, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .straight, color: red),
                                    CrossingVehicle(id: "C", from: .west, move: .right, color: green)],
                         order: [["B"], ["A"], ["C"]],
                         explanation: "Між собою водії на головній дорозі роз'їжджаються як на рівнозначній: А повертає ліворуч і пропускає зустрічного Б, що їде прямо (п. 16.13). В на другорядній дорозі їде останнім (п. 16.11)."),
        CrossingScenario(id: "s8", title: "Двоє на другорядній", control: .mainRoad([.east, .west]),
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .left, color: red),
                                    CrossingVehicle(id: "C", from: .east, move: .straight, color: green)],
                         order: [["C"], ["A"], ["B"]],
                         explanation: "Першим їде В головною дорогою (п. 16.11). Далі А і Б на другорядній: Б повертає ліворуч і пропускає зустрічного А (п. 16.13)."),
        CrossingScenario(id: "s9", title: "Трамвай", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "T", from: .west, move: .straight, kind: .tram, color: Color(hex: 0xE8A317))],
                         order: [["T"], ["A"]],
                         explanation: "На перехресті рівнозначних доріг трамвай має перевагу перед нерейковими транспортними засобами незалежно від напрямку руху (п. 16.12), навіть коли він ліворуч."),
        CrossingScenario(id: "s10", title: "Спецтранспорт", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .west, move: .straight, color: red),
                                    CrossingVehicle(id: "S", from: .east, move: .straight, kind: .emergency, color: .white)],
                         order: [["S"], ["A"], ["B"]],
                         explanation: "Автомобілю з увімкненими синім маячком і звуковим сигналом дають дорогу всі (п. 3.2). Потім А, а Б пропускає А, який для нього праворуч (п. 16.12)."),
        CrossingScenario(id: "s11", title: "Зелений світлофор", control: .lights(green: [.south, .north]),
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .left, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .straight, color: red)],
                         order: [["B"], ["A"]],
                         explanation: "Обом горить зелений. Повертаючи ліворуч на зелений, водій пропускає зустрічні транспортні засоби, що їдуть прямо або праворуч (п. 16.6). Першим їде Б."),
        CrossingScenario(id: "s12", title: "Ліворуч після всіх", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .left, color: blue),
                                    CrossingVehicle(id: "B", from: .east, move: .straight, color: red),
                                    CrossingVehicle(id: "C", from: .north, move: .straight, color: green)],
                         order: [["C"], ["B"], ["A"]],
                         explanation: "Праворуч від В нікого немає — він їде першим. Б пропускає В, який для нього праворуч, і їде другим (п. 16.12). А повертає ліворуч: пропускає Б, що праворуч (п. 16.12), і зустрічного В, що їде прямо (п. 16.13), тому їде останнім."),
        CrossingScenario(id: "s13", title: "Ланцюжок пріоритетів", control: .equal,
                         vehicles: [CrossingVehicle(id: "A", from: .south, move: .straight, color: blue),
                                    CrossingVehicle(id: "B", from: .north, move: .right, color: red),
                                    CrossingVehicle(id: "C", from: .east, move: .straight, color: green)],
                         order: [["B"], ["C"], ["A"]],
                         explanation: "Праворуч від Б вільно — він повертає першим. В пропускає Б, який для нього праворуч, а потім їде сам. А чекає на В, бо В праворуч від нього (п. 16.12)."),
    ]
}

private func letter(_ id: String) -> String {
    switch id {
    case "A": return "А"
    case "B": return "Б"
    case "C": return "В"
    case "T": return "Т"
    case "S": return "С"
    default: return id
    }
}

// MARK: - List

struct IntersectionsView: View {
    @AppStorage("crossings.done") private var doneRaw = ""

    private var done: Set<String> { Set(doneRaw.split(separator: ",").map(String.init)) }

    var body: some View {
        List {
            Section {
                Text("Торкайтеся транспортних засобів у тому порядку, в якому вони мають проїхати перехрестя. Якщо кілька можуть їхати одночасно — торкніться всіх.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Розв'язано \(done.count) з \(CrossingScenarios.all.count)").font(.headline)
            }
            Section {
                ForEach(Array(CrossingScenarios.all.enumerated()), id: \.element.id) { index, scenario in
                    NavigationLink {
                        CrossingGameView(startIndex: index, onSolved: markSolved)
                    } label: {
                        HStack {
                            Text("\(index + 1).").monospacedDigit().foregroundStyle(.secondary)
                            Text(scenario.title)
                            Spacer()
                            if done.contains(scenario.id) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.green)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Перехрестя")
    }

    private func markSolved(_ id: String) {
        var set = done
        set.insert(id)
        doneRaw = set.sorted().joined(separator: ",")
    }
}

// MARK: - Game

struct CrossingGameView: View {
    let startIndex: Int
    let onSolved: (String) -> Void

    @State private var index = 0
    @State private var gone: Set<String> = []
    @State private var step = 0
    @State private var wrong: String?
    @State private var mistakes = 0
    @State private var message: String?

    private var scenario: CrossingScenario { CrossingScenarios.all[index] }
    private var solved: Bool { step >= scenario.order.count }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("\(index + 1) з \(CrossingScenarios.all.count) · \(scenario.title)")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    controlLabel
                }
                CrossingBoard(scenario: scenario, gone: gone, wrong: wrong) { tap($0) }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 420)
                    .id(scenario.id)

                if solved {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(mistakes == 0 ? "Правильно з першої спроби!" : "Розв'язано", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(Palette.green)
                        Text(scenario.explanation).fixedSize(horizontal: false, vertical: true)
                    }
                    .card()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    HStack(spacing: 12) {
                        Button("Ще раз") { load(index) }.buttonStyle(SecondaryButtonStyle())
                        if index + 1 < CrossingScenarios.all.count {
                            Button("Далі") { load(index + 1) }.buttonStyle(PrimaryButtonStyle())
                        }
                    }
                } else {
                    Text(message ?? "Хто проїжджає перехрестя першим?")
                        .font(.subheadline)
                        .foregroundStyle(message == nil ? Color.secondary : Palette.red)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .animation(.easeInOut, value: message)
                }
                legend
            }
            .padding()
        }
        .background(Palette.background)
        .navigationTitle("Перехрестя")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load(startIndex) }
    }

    @ViewBuilder
    private var controlLabel: some View {
        switch scenario.control {
        case .equal: Text("Рівнозначні").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        case .mainRoad: Text("Головна дорога").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        case .lights: Text("Світлофор").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Пунктирна стрілка — куди їде транспорт", systemImage: "arrow.turn.up.right")
            HStack(spacing: 6) {
                MainRoadSignShape().fill(Palette.yellow).frame(width: 14, height: 14)
                Text("Головна дорога")
                GiveWaySignShape().fill(.white).overlay(GiveWaySignShape().stroke(Palette.red, lineWidth: 2))
                    .frame(width: 14, height: 13).padding(.leading, 8)
                Text("Дати дорогу")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load(_ i: Int) {
        withAnimation(.easeInOut(duration: 0.25)) {
            index = i
            gone = []
            step = 0
            wrong = nil
            mistakes = 0
            message = nil
        }
    }

    private func tap(_ id: String) {
        guard !solved, !gone.contains(id) else { return }
        let group = scenario.order[step]
        if group.contains(id) {
            Haptics.tap()
            message = nil
            withAnimation(.easeIn(duration: 0.9)) { _ = gone.insert(id) }
            if group.allSatisfy({ gone.contains($0) }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation(.spring) { step += 1 }
                    if step >= scenario.order.count {
                        Haptics.success()
                        onSolved(scenario.id)
                        AppAnalytics.log("crossing_solved", ["id": scenario.id, "mistakes": mistakes])
                    }
                }
            }
        } else {
            Haptics.error()
            mistakes += 1
            message = "\(letter(id)) має пропустити інших. Подумайте, хто тут головний."
            withAnimation(.default) { wrong = id }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { withAnimation { wrong = nil } }
        }
    }
}

// MARK: - Board

struct CrossingBoard: View {
    let scenario: CrossingScenario
    let gone: Set<String>
    let wrong: String?
    let onTap: (String) -> Void

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let road = side * 0.34
            ZStack {
                Canvas { ctx, size in
                    drawRoads(ctx, side: side, road: road)
                    for vehicle in scenario.vehicles where vehicle.kind == .tram {
                        drawRails(ctx, along: vehicle.from, side: side, road: road)
                    }
                    for vehicle in scenario.vehicles where !gone.contains(vehicle.id) {
                        drawPath(ctx, for: vehicle, side: side, road: road)
                    }
                }
                ForEach(Approach.allCases, id: \.self) { approach in
                    controlMark(for: approach, side: side, road: road)
                }
                ForEach(scenario.vehicles) { vehicle in
                    vehicleView(vehicle, side: side, road: road)
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    /// A point given relative to a driver coming from `approach`: x to the driver's right, y behind.
    private func point(_ approach: Approach, x: CGFloat, y: CGFloat, side: CGFloat) -> CGPoint {
        let c = side / 2
        switch approach {
        case .south: return CGPoint(x: c + x, y: c + y)
        case .west: return CGPoint(x: c - y, y: c + x)
        case .north: return CGPoint(x: c - x, y: c - y)
        case .east: return CGPoint(x: c + y, y: c - x)
        }
    }

    private func drawRoads(_ ctx: GraphicsContext, side: CGFloat, road: CGFloat) {
        let c = side / 2
        ctx.fill(Path(CGRect(x: 0, y: 0, width: side, height: side)), with: .color(Color(light: 0xCFE3C3, dark: 0x22301E)))
        let asphalt = Color(light: 0x5B6170, dark: 0x3A3F4A)
        ctx.fill(Path(CGRect(x: c - road / 2, y: 0, width: road, height: side)), with: .color(asphalt))
        ctx.fill(Path(CGRect(x: 0, y: c - road / 2, width: side, height: road)), with: .color(asphalt))
        var dashes = Path()
        dashes.move(to: CGPoint(x: c, y: 0)); dashes.addLine(to: CGPoint(x: c, y: c - road / 2))
        dashes.move(to: CGPoint(x: c, y: c + road / 2)); dashes.addLine(to: CGPoint(x: c, y: side))
        dashes.move(to: CGPoint(x: 0, y: c)); dashes.addLine(to: CGPoint(x: c - road / 2, y: c))
        dashes.move(to: CGPoint(x: c + road / 2, y: c)); dashes.addLine(to: CGPoint(x: side, y: c))
        ctx.stroke(dashes, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2, dash: [10, 8]))
    }

    /// Tram tracks across the whole crossing on the tram's road.
    private func drawRails(_ ctx: GraphicsContext, along approach: Approach, side: CGFloat, road: CGFloat) {
        var rails = Path()
        for laneX in [road / 4, -road / 4] {
            for offset in [-road * 0.07, road * 0.07] {
                rails.move(to: point(approach, x: laneX + offset, y: side, side: side))
                rails.addLine(to: point(approach, x: laneX + offset, y: -side, side: side))
            }
        }
        ctx.stroke(rails, with: .color(Color(hex: 0xB8BCC6)), lineWidth: 2)
    }

    /// Where a vehicle will go: a line from its front through the crossing, with an arrowhead.
    private func drawPath(_ ctx: GraphicsContext, for v: CrossingVehicle, side: CGFloat, road: CGFloat) {
        let lane = road / 4
        let start = point(v.from, x: lane, y: road / 2 + 2, side: side)
        let end: CGPoint
        let control: CGPoint
        switch v.move {
        case .straight:
            end = point(v.from, x: lane, y: -road / 2 - road * 0.45, side: side)
            control = point(v.from, x: lane, y: 0, side: side)
        case .left:
            end = point(v.from, x: -road / 2 - road * 0.45, y: -road / 4, side: side)
            control = point(v.from, x: lane, y: -road / 4, side: side)
        case .right:
            end = point(v.from, x: road / 2 + road * 0.45, y: road / 4, side: side)
            control = point(v.from, x: lane, y: road / 4, side: side)
        }
        var path = Path()
        path.move(to: start)
        path.addQuadCurve(to: end, control: control)
        let color = v.kind == .emergency ? Color.white : v.color
        ctx.stroke(path, with: .color(.black.opacity(0.35)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [9, 6]))
        // Arrowhead along the last part of the curve.
        let dx = end.x - control.x, dy = end.y - control.y
        let len = max(0.001, sqrt(dx * dx + dy * dy))
        let ux = dx / len, uy = dy / len
        let size = road * 0.16
        var head = Path()
        head.move(to: CGPoint(x: end.x + ux * size * 0.4, y: end.y + uy * size * 0.4))
        head.addLine(to: CGPoint(x: end.x - ux * size * 0.6 - uy * size * 0.6, y: end.y - uy * size * 0.6 + ux * size * 0.6))
        head.addLine(to: CGPoint(x: end.x - ux * size * 0.6 + uy * size * 0.6, y: end.y - uy * size * 0.6 - ux * size * 0.6))
        head.closeSubpath()
        ctx.fill(head, with: .color(color))
        ctx.stroke(head, with: .color(.black.opacity(0.35)), lineWidth: 1)
    }

    @ViewBuilder
    private func controlMark(for approach: Approach, side: CGFloat, road: CGFloat) -> some View {
        let p = point(approach, x: road / 2 + 16, y: road / 2 + 20, side: side)
        switch scenario.control {
        case .equal:
            EmptyView()
        case .mainRoad(let main):
            if main.contains(approach) {
                MainRoadSignShape().fill(Palette.yellow)
                    .overlay(MainRoadSignShape().stroke(.white, lineWidth: 2))
                    .frame(width: 20, height: 20)
                    .position(p)
            } else {
                GiveWaySignShape().fill(.white)
                    .overlay(GiveWaySignShape().stroke(Palette.red, lineWidth: 3))
                    .frame(width: 22, height: 19)
                    .position(p)
            }
        case .lights(let green):
            VStack(spacing: 2) {
                Circle().fill(green.contains(approach) ? Color.gray.opacity(0.4) : Color.red).frame(width: 7, height: 7)
                Circle().fill(Color.gray.opacity(0.4)).frame(width: 7, height: 7)
                Circle().fill(green.contains(approach) ? Color.green : Color.gray.opacity(0.4)).frame(width: 7, height: 7)
            }
            .padding(3)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 4))
            .position(p)
        }
    }

    private func vehicleView(_ v: CrossingVehicle, side: CGFloat, road: CGFloat) -> some View {
        let width = road * 0.3
        let length = v.kind == .tram ? road * 0.95 : road * 0.5
        let lane = v.kind == .tram ? road * 0.25 : road / 4
        let isGone = gone.contains(v.id)
        let start = point(v.from, x: lane, y: road / 2 + length / 2 + 10, side: side)
        let end: CGPoint
        let turn: Double
        switch v.move {
        case .straight:
            end = point(v.from, x: lane, y: -side * 0.75, side: side); turn = 0
        case .left:
            end = point(v.from, x: -side * 0.75, y: -road / 4, side: side); turn = -90
        case .right:
            end = point(v.from, x: side * 0.75, y: road / 4, side: side); turn = 90
        }
        let position = isGone ? end : start
        return Button { onTap(v.id) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: width * 0.3, style: .continuous)
                    .fill(v.color)
                    .overlay(RoundedRectangle(cornerRadius: width * 0.3, style: .continuous)
                        .stroke(wrong == v.id ? Palette.red : .black.opacity(0.35), lineWidth: wrong == v.id ? 3 : 1))
                    .frame(width: width, height: length)
                if v.kind == .emergency {
                    HStack(spacing: 2) {
                        Capsule().fill(Color.blue).frame(width: width * 0.3, height: 5)
                        Capsule().fill(Color.red).frame(width: width * 0.3, height: 5)
                    }
                    .offset(y: -length * 0.12)
                }
                // Windscreen marks the front of the vehicle.
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                    .frame(width: width * 0.7, height: max(4, length * 0.12))
                    .offset(y: -length * 0.3)
            }
            .rotationEffect(.degrees(v.from.degrees + (isGone ? turn : 0)))
            .overlay(alignment: .center) {
                Text(letter(v.id))
                    .font(.system(size: width * 0.42, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(width: width * 0.62, height: width * 0.62)
                    .background(.white, in: Circle())
                    .opacity(isGone ? 0 : 1)
            }
            .modifier(ShakeEffect(amount: wrong == v.id ? 1 : 0))
        }
        .buttonStyle(.plain)
        .frame(width: max(width, length) + 10, height: max(width, length) + 10)
        .contentShape(Rectangle())
        .position(position)
        .opacity(isGone ? 0 : 1)
        .accessibilityLabel("Транспорт \(letter(v.id))")
        .disabled(isGone)
    }
}

struct MainRoadSignShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

struct GiveWaySignShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
