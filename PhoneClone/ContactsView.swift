import SwiftUI

/// 履歴とお気に入りから自動で集めた連絡先一覧（純正風：かな見出し＋右端インデックス）
struct ContactsView: View {
    @EnvironmentObject var store: PhoneStore
    @State private var searchText = ""
    @State private var showingEditor = false
    @State private var selectedNumber: String?
    @State private var editingContact: ContactItem?

    struct ContactItem: Identifiable {
        var number: String
        var name: String
        var id: String { number }
    }

    private struct ContactSection: Identifiable {
        var key: String
        var contacts: [ContactItem]
        var id: String { key }
    }

    /// 名前の読みから、かなの行（あ・か・さ…）を求める
    private func sectionKey(for name: String) -> String {
        // シードデータの連絡先は読みを固定で対応づける
        let readings: [String: String] = [
            "母": "は", "兄": "あ", "祖母": "さ", "佐藤 健": "さ", "田中 美咲": "た",
            "めい": "ま", "ステップ横浜": "さ", "ヤマト運輸": "や", "駅前歯科": "あ",
        ]
        if let row = readings[name] { return row }
        guard let first = name.unicodeScalars.first else { return "#" }
        var value = first.value
        // カタカナ→ひらがな
        if (0x30A1...0x30F6).contains(value) { value -= 0x60 }
        if let scalar = UnicodeScalar(value) {
            let ch = Character(scalar)
            let rows: [(String, String)] = [
                ("あ", "あいうえお"), ("か", "かきくけこがぎぐげご"), ("さ", "さしすせそざじずぜぞ"),
                ("た", "たちつてとだぢづでど"), ("な", "なにぬねの"), ("は", "はひふへほばびぶべぼぱぴぷぺぽ"),
                ("ま", "まみむめも"), ("や", "やゆよ"), ("ら", "らりるれろ"), ("わ", "わをん"),
            ]
            for (row, chars) in rows where chars.contains(ch) {
                return row
            }
        }
        if first.properties.isAlphabetic, value < 0x80 {
            return String(Character(first)).uppercased()
        }
        return "#"
    }

    private var allContacts: [ContactItem] {
        var byNumber: [String: String] = [:]
        for e in store.entries where !e.name.isEmpty {
            if byNumber[e.number] == nil {
                byNumber[e.number] = e.name
            }
        }
        for f in store.favorites where !f.name.isEmpty {
            byNumber[f.number] = f.name
        }
        var list = byNumber.map { ContactItem(number: $0.key, name: $0.value) }
        if !searchText.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(searchText) || $0.number.contains(searchText)
            }
        }
        return list
    }

    private var sections: [ContactSection] {
        let order = ["あ", "か", "さ", "た", "な", "は", "ま", "や", "ら", "わ"]
            + (65...90).map { String(Character(UnicodeScalar($0))) }
            + ["#"]
        var grouped: [String: [ContactItem]] = [:]
        for c in allContacts {
            grouped[sectionKey(for: c.name), default: []].append(c)
        }
        return order.compactMap { key in
            guard var items = grouped[key] else { return nil }
            items.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            return ContactSection(key: key, contacts: items)
        }
    }

    private var indexTitles: [String] {
        ["あ", "か", "さ", "た", "な", "は", "ま", "や", "ら", "わ"]
            + (65...90).map { String(Character(UnicodeScalar($0))) }
            + ["#"]
    }

    var body: some View {
        NavigationStack {
            Group {
                if allContacts.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Text("連絡先なし")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Text("履歴に名前付きの相手がいるか、\n右上の＋から追加すると表示されます")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        List {
                            ForEach(sections) { section in
                                Section {
                                    ForEach(section.contacts) { contact in
                                        Button {
                                            selectedNumber = contact.number
                                        } label: {
                                            HStack(spacing: 12) {
                                                AvatarView(name: contact.name, number: contact.number, size: 46)
                                                Text(contact.name)
                                                    .font(.body)
                                                    .foregroundStyle(.primary)
                                                Spacer()
                                            }
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
                                        .swipeActions(edge: .trailing) {
                                            Button {
                                                editingContact = contact
                                            } label: {
                                                Label("編集", systemImage: "pencil")
                                            }
                                            .tint(.blue)
                                        }
                                    }
                                } header: {
                                    Text(section.key)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .id(section.key)
                            }
                        }
                        .listStyle(.plain)
                        .overlay(alignment: .trailing) {
                            VStack(spacing: 1) {
                                ForEach(indexTitles, id: \.self) { title in
                                    Button {
                                        withAnimation {
                                            proxy.scrollTo(title, anchor: .top)
                                        }
                                    } label: {
                                        Text(title)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(Color.blue)
                                            .frame(width: 16)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.trailing, 2)
                        }
                    }
                }
            }
            .navigationTitle("連絡先")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "検索")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingEditor = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(item: $selectedNumber) { number in
                CallDetailView(number: number)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showingEditor) {
                FavoriteEditorView(favorite: nil)
                    .environmentObject(store)
            }
            .sheet(item: $editingContact) { contact in
                ContactEditSheet(oldNumber: contact.number, initialName: contact.name)
                    .environmentObject(store)
            }
        }
    }
}
