import SwiftUI

/// The whole app: the village fills the screen, with a few big round buttons on top.
/// Nothing is locked, nothing to read, nothing to finish.
struct WorldScreen: View {
    @StateObject private var me = ShelfState(storageKey: "figureWorlds.look")
    // Up to four friends. A look is kept when a friend goes home, for the next time.
    @StateObject private var friend0 = ShelfState(storageKey: "figureWorlds.friend", defaultLook: WorldScreen.start(.fox))
    @StateObject private var friend1 = ShelfState(storageKey: "figureWorlds.friend2", defaultLook: WorldScreen.start(.kitty))
    @StateObject private var friend2 = ShelfState(storageKey: "figureWorlds.friend3", defaultLook: WorldScreen.start(.penguin))
    @StateObject private var friend3 = ShelfState(storageKey: "figureWorlds.friend4", defaultLook: WorldScreen.start(.koala))
    /// Which of the four are here now ("0" or "0,2").
    @AppStorage("figureWorlds.friends") private var here = "0"
    @StateObject private var controls = WorldControls()
    @State private var showCharacters = false
    @State private var showActions = false
    @State private var showMap = false
    @State private var showSky = false
    @State private var tab: ChooserTab = .animals

    static func start(_ animal: Animal) -> Look {
        var look = Look()
        look.animal = animal
        return look
    }

    private var friends: [ShelfState] { [friend0, friend1, friend2, friend3] }
    private var slots: Set<Int> {
        let s = Set(here.split(separator: ",").compactMap { Int($0) }.filter { (0..<4).contains($0) })
        return s.isEmpty ? [0] : s
    }
    private var friendLooks: [Int: Look] {
        Dictionary(uniqueKeysWithValues: slots.map { ($0, friends[$0].look) })
    }

    var body: some View {
        ZStack {
            WorldView(look: me.look, friendLooks: friendLooks, actionRequest: me.actionRequest,
                      keepGoing: me.keepGoing, controls: controls)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    RoundButton(symbol: "map.fill", highlighted: showMap, label: "Map") {
                        SoundBoard.shared.ui(showMap ? .tick : .wisp)
                        withAnimation(.spring(duration: 0.3)) { showMap.toggle() }
                    }
                    RoundButton(symbol: "cloud.sun.fill", highlighted: showSky, label: "Sky and weather") {
                        SoundBoard.shared.ui(.tick)
                        withAnimation(.easeInOut(duration: 0.25)) { showSky.toggle() }
                    }
                    Spacer()
                    // Left of the speaker, so its "Hold for parents" hint stays on the screen.
                    ParentsButton()
                    SoundButton()
                }
                if showSky {
                    SkyPicker(current: controls.mood) { mood in
                        SoundBoard.shared.ui(.wisp)
                        controls.pick(mood)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                if showActions {
                    ActionBar(state: me)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Palette.panel.opacity(0.96))
                            .shadow(color: .black.opacity(0.15), radius: 6, y: 2))
                        .frame(maxWidth: 560)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                HStack(alignment: .bottom, spacing: 14) {
                    CharacterButton(animal: me.look.animal) { SoundBoard.shared.ui(.tick); showCharacters = true }
                    RoundButton(symbol: "figure.dance", highlighted: showActions, label: "Moves") {
                        SoundBoard.shared.ui(.tick)
                        withAnimation(.easeInOut(duration: 0.25)) { showActions.toggle() }
                    }
                    Spacer()
                    if controls.canUndoTidy {
                        RoundButton(symbol: "arrow.uturn.backward", label: "Put things back where they were") {
                            controls.undoTidy()
                        }
                        .transition(.scale.combined(with: .opacity))
                    }
                    RoundButton(symbol: "sparkles", label: "Tidy up") { controls.tidyUp() }
                    RoundButton(symbol: "camera.rotate", label: "Look behind the animal") { controls.recenter() }
                }
                .animation(.easeInOut(duration: 0.2), value: controls.canUndoTidy)
            }
            .padding(16)

            if showMap {
                MapPicker(current: controls.scene) { place in
                    withAnimation(.easeInOut(duration: 0.25)) { showMap = false }
                    controls.go(to: place)
                } close: {
                    withAnimation(.easeInOut(duration: 0.25)) { showMap = false }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .sheet(isPresented: $showCharacters) {
            CharacterSheet(me: me, friends: friends, here: Binding(get: { slots }, set: { new in
                here = new.sorted().map(String.init).joined(separator: ",")
            }), tab: $tab)
        }
        .onChange(of: showCharacters) { _, open in
            controls.chooserOpen = open
        }
        .onChange(of: controls.wardrobeRequest) { _, _ in
            // A wardrobe was opened: show the outfits (accessories) for his animal.
            tab = .extras
            showCharacters = true
        }
        .onAppear {
            let state = me
            controls.stopActing = { [weak state] in state?.stop() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
}

/// The map: one big picture button per place. Tap one to go there; tap outside to close.
struct MapPicker: View {
    let current: SceneKind
    let choose: (SceneKind) -> Void
    let close: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .onTapGesture { close() }
            ViewThatFits {
                HStack(spacing: 18) { tiles }
                VStack(spacing: 18) { tiles }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(120), spacing: 18), count: 4), spacing: 18) { tiles }
                    .frame(width: 534)
                // Smaller screens: two columns.
                LazyVGrid(columns: [GridItem(.fixed(120), spacing: 18), GridItem(.fixed(120), spacing: 18)], spacing: 18) { tiles }
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Palette.panel.opacity(0.97))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 4))
            .padding(24)
        }
    }

    @ViewBuilder private var tiles: some View {
        ForEach(SceneKind.allCases) { place in
            Button {
                SoundBoard.shared.ui(.glide)
                choose(place)
            } label: {
                Text(place.emoji)
                    .font(.system(size: 58))
                    .frame(width: 120, height: 120)
                    .background(Circle().fill(Color(UIColor(hex: place.sky))))
                    .overlay(Circle().stroke(place == current ? Palette.selected : Color.clear, lineWidth: 5))
            }
            .buttonStyle(SoftPressStyle())
            .accessibilityLabel(place.name)
            .accessibilityAddTraits(place == current ? .isSelected : [])
        }
    }
}

struct RoundButton: View {
    let symbol: String
    var highlighted = false
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .frame(width: 60, height: 60)
                .background(Circle().fill(highlighted ? Palette.selected : Palette.panel)
                    .shadow(color: .black.opacity(0.2), radius: 4, y: 2))
                .foregroundStyle(highlighted ? Color.white : Palette.ink)
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel(label)
    }
}

struct CharacterButton: View {
    let animal: Animal
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Animals without an emoji show their little rendered picture.
            Group {
                if let emoji = animal.emoji {
                    Text(emoji).font(.system(size: 34))
                } else if let picture = animal.thumbnail {
                    Image(uiImage: picture).resizable().scaledToFit().padding(6)
                } else {
                    Text("🙂").font(.system(size: 34))
                }
            }
                .frame(width: 68, height: 68)
                .background(Circle().fill(Palette.panel).shadow(color: .black.opacity(0.2), radius: 4, y: 2))
                .overlay(Circle().stroke(Palette.selected, lineWidth: 3))
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel("Change animal")
    }
}

/// The Figure Shelf chooser, for his animal or for one of the friends. The plus invites another friend.
struct CharacterSheet: View {
    @ObservedObject var me: ShelfState
    let friends: [ShelfState]
    @Binding var here: Set<Int>
    @Binding var tab: ChooserTab
    /// Whose look is being changed: nil is his own.
    @State private var who: Int?
    @Environment(\.dismiss) private var dismiss
    /// With several friends the buttons get narrower, so the plus and the waving hand stay on the screen.
    private var narrow: Bool { here.count > 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: narrow ? 6 : 10) {
                        whoButton(me.look.animal, friend: false, selected: who == nil, label: "My animal") { who = nil }
                        ForEach(here.sorted(), id: \.self) { i in
                            FriendTile(state: friends[i]) { animal in
                                whoButton(animal, friend: true, selected: who == i, label: "Friend") { who = i }
                            }
                        }
                        if here.count < friends.count {
                            smallButton("plus", label: "Invite a friend") {
                                guard let i = friends.indices.first(where: { !here.contains($0) }) else { return }
                                SoundBoard.shared.ui(.plop)
                                withAnimation(.easeInOut(duration: 0.25)) { here.insert(i); who = i }
                            }
                        }
                        if let i = who, here.count > 1 {
                            smallButton(nil, label: "Say goodbye") {
                                SoundBoard.shared.ui(.wisp)
                                withAnimation(.easeInOut(duration: 0.25)) { here.remove(i); who = nil }
                            }
                        }
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 2)
                }
                NamesButton()
                Button { dismiss() } label: {
                    Image(systemName: "checkmark")
                        .font(.title3.weight(.bold))
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Palette.selected))
                        .foregroundStyle(.white)
                }
                .buttonStyle(SoftPressStyle())
                .accessibilityLabel("Done")
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            ScrollView {
                if let i = who {
                    ChooserPanel(state: friends[i], tab: $tab)
                } else {
                    ChooserPanel(state: me, tab: $tab)
                }
            }
        }
        .background(Palette.panel)
        .presentationDetents([.medium, .large])
    }

    /// The plus, or the waving hand (no symbol).
    private func smallButton(_ symbol: String?, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let symbol { Image(systemName: symbol).font(.title2.weight(.bold)) } else { Text("👋").font(.system(size: 28)) }
            }
            .frame(width: narrow ? 45 : 58, height: 58)
            .background(Capsule().fill(Palette.tile))
            .foregroundStyle(Palette.ink)
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel(label)
    }

    private func whoButton(_ animal: Animal, friend: Bool, selected: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 2) {
                if friend && !narrow { Text("🤝") }
                // Animals without an emoji show their little rendered picture.
                if let emoji = animal.emoji {
                    Text(emoji)
                } else if let picture = animal.thumbnail {
                    Image(uiImage: picture).resizable().scaledToFit().frame(width: 40, height: 40)
                } else {
                    Text("🙂")
                }
            }
                .font(.system(size: 30))
                .frame(width: narrow ? 45 : 92, height: 58)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(selected ? Palette.selected.opacity(0.22) : Palette.tile))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? Palette.selected : Color.clear, lineWidth: 3))
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Watches one friend's look, so the button in the row shows the new animal at once.
private struct FriendTile<Content: View>: View {
    @ObservedObject var state: ShelfState
    @ViewBuilder let content: (Animal) -> Content

    var body: some View { content(state.look.animal) }
}

// MARK: - Spoken names on / off

/// In the figure chooser: whether a calm voice says a figure's name when it is picked.
/// The speaker button turns it off too, with all other sounds.
struct NamesButton: View {
    @AppStorage(SoundBoard.namesKey) private var sayNames = true

    var body: some View {
        Button {
            sayNames.toggle()
            if !sayNames { SoundBoard.shared.hushName() }
            SoundBoard.shared.ui(.tick)
        } label: {
            Image(systemName: sayNames ? "waveform" : "waveform.slash")
                .font(.title3.weight(.semibold))
                .frame(width: 52, height: 52)
                .background(Circle().fill(Palette.tile))
                .foregroundStyle(sayNames ? Palette.ink : Palette.inkDisabled)
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel(sayNames ? "Spoken names on" : "Spoken names off")
    }
}
