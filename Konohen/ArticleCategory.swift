import SwiftUI

/// 記事の種別。Wikidata の「分類」(P31) から決める。
enum ArticleCategory: CaseIterable, Sendable {
    // 複数の分類を持つ記事は、この並び順で先に当てはまった種別にする
    case transport
    case shrineTemple
    case culture
    case hotSpring
    case nature
    case school
    case foodShopping
    case building
    case organization
    case other

    /// ピンに表示するアイコン。size はアイコンを収める枠の一辺の長さ
    @ViewBuilder
    func icon(size: CGFloat) -> some View {
        switch self {
        case .hotSpring:
            // SF Symbols に温泉がないので地図記号の ♨ を使う。
            // U+FE0E で絵文字ではなく文字として表示し、ほかのアイコンと同じ白一色にする
            Text("\u{2668}\u{FE0E}")
                .font(.system(size: size * 0.875, weight: .bold))
        default:
            Image(systemName: symbolName)
                .font(.system(size: size * 0.75))
        }
    }

    private var symbolName: String {
        switch self {
        case .transport: "tram.fill"
        case .shrineTemple: "house.lodge.fill"
        case .culture: "star.fill"
        case .hotSpring: ""
        case .nature: "leaf.fill"
        case .school: "graduationcap.fill"
        case .foodShopping: "fork.knife"
        case .building: "building.2.fill"
        case .organization: "briefcase.fill"
        case .other: "book.closed.fill"
        }
    }

    var color: Color {
        switch self {
        case .transport: .blue
        case .shrineTemple: .brown
        case .culture: .purple
        case .hotSpring: Color(red: 0.85, green: 0.62, blue: 0.10) // からし色
        case .nature: .green
        case .school: .mint
        case .foodShopping: .orange
        case .building: .teal
        case .organization: .indigo
        case .other: .gray
        }
    }

    /// 種別に対応する Wikidata の分類 (QID)
    private var classIDs: Set<String> {
        switch self {
        case .transport:
            [
                "Q55488", // 鉄道駅
                "Q55491", // 鉄道の地下駅
                "Q11670533", // 高架駅
                "Q1147171", // 乗換駅
                "Q18543139", // 中央駅
                "Q1339195", // 駅舎
                "Q2920759" // バスターミナル
            ]
        case .shrineTemple:
            [
                "Q845945", // 神社
                "Q5393308", // 仏教寺院
                "Q44539" // 神殿
            ]
        case .culture:
            [
                "Q33506", // 博物館
                "Q207694", // 美術館
                "Q24354", // 劇場
                "Q57660343", // 劇場 (舞台芸術の建物)
                "Q1060829", // コンサートホール
                "Q23413", // 城
                "Q4989906", // モニュメント
                "Q178743", // 碑
                "Q2281788", // 水族館
                "Q26959070", // 宇宙工学博物館
                "Q194195" // 遊園地
            ]
        case .hotSpring:
            [
                "Q655311", // 温泉
                "Q177380", // 熱水泉
                "Q1046648" // 銭湯
            ]
        case .nature:
            [
                "Q22698", // 公園
                "Q22746", // 都市公園
                "Q46169", // 国立公園
                "Q1107656", // 庭園
                "Q8502", // 山
                "Q4022", // 川
                "Q23397", // 湖
                "Q3253281" // 人工池
            ]
        case .school:
            [
                "Q3914", // 学校
                "Q5358913", // 日本の小学校
                "Q149566", // ミドルスクール
                "Q9826", // ハイスクール
                "Q3918", // 大学
                "Q875538", // 公立大学
                "Q902104", // 私立大学
                "Q38723", // 高等教育機関
                "Q2385804" // 教育機関
            ]
        case .foodShopping:
            [
                "Q11707", // レストラン
                "Q61906224", // 日本料理店
                "Q11315", // ショッピングセンター
                "Q216107", // 百貨店
                "Q213441", // 店
                "Q132510", // 公共市場
                "Q1348073", // 地下街
                "Q96288394", // 日本の商店街
                "Q47505416", // ケーキ店
                "Q111711407" // 和菓子店
            ]
        case .building:
            [
                "Q41176", // 建築物
                "Q11303", // 超高層建築物
                "Q1021645", // オフィスビル
                "Q27686", // ホテル
                "Q56352703", // 複合施設
                "Q1497364", // 建築複合体
                "Q1076486", // スポーツ会場
                "Q27556845", // 超高層複合施設
                "Q35054", // 郵便局
                "Q16917" // 病院
            ]
        case .organization:
            [
                "Q4830453", // 企業
                "Q783794", // 会社
                "Q891723", // 公開会社
                "Q6881511", // 事業者
                "Q43229", // 組織
                "Q163740", // 非営利団体
                "Q2085381", // 出版社
                "Q1480166", // 日本の株式会社
                "Q48748864", // 日本の法人
                "Q60997538" // 公開会社
            ]
        case .other:
            []
        }
    }

    /// Wikidata の分類 (QID) の一覧から種別を決める。
    init(classIDs: some Collection<String>) {
        let ids = Set(classIDs)
        self = Self.allCases.first { !$0.classIDs.isDisjoint(with: ids) } ?? .other
    }
}

/// 種別のアイコンを色付きの丸で囲んだピン。地図と記事一覧で使う。
struct CategoryPin: View {
    let category: ArticleCategory
    var isSelected = false
    /// アイコンを収める枠の一辺の長さ
    var size: CGFloat = 16

    var body: some View {
        category.icon(size: size)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .padding(size * 0.375)
            .background(Circle().fill(category.color))
            .overlay(Circle().stroke(isSelected ? Color.black : Color.white, lineWidth: isSelected ? 2.5 : 1.5))
            // 選択中は種別の色のまま、縁を黒く太くし、拡大して影を付ける
            .scaleEffect(isSelected ? 1.35 : 1)
            .shadow(color: .black.opacity(isSelected ? 0.35 : 0), radius: 3)
            .animation(.spring(duration: 0.25), value: isSelected)
    }
}
