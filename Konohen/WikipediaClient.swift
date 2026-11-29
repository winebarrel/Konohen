import CoreLocation
import Foundation

struct WikiArticle: Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let extract: String
    let latitude: Double
    let longitude: Double
    let thumbnailURL: URL?
    let pageURL: URL
    let distance: CLLocationDistance
    let category: ArticleCategory

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var formattedDistance: String {
        distance < 1000
            ? String(format: "%.0f m", distance)
            : String(format: "%.1f km", distance / 1000)
    }
}

enum WikipediaError: LocalizedError {
    case badResponse(Int)
    /// API がエラーを返した (HTTP は 200 のまま、本文に error が入る)
    case api(code: String, info: String)

    var errorDescription: String? {
        switch self {
        case .badResponse(let code):
            "Wikipediaからの応答が不正です (HTTP \(code))"
        case .api(let code, _) where code.hasSuffix("too-busy-error") || code == "maxlag":
            "Wikipediaが混雑しています。しばらくしてから再試行してください。"
        case .api(let code, let info):
            "Wikipediaがエラーを返しました: \(info) (\(code))"
        }
    }
}

/// Wikipedia の GeoSearch API で指定地点の周辺記事を取得する。
struct WikipediaClient: Sendable {
    /// 記事の言語 (ja.wikipedia.org など)
    var language: String = {
        let code = Locale.preferredLanguages.first.map { Locale(identifier: $0).language.languageCode?.identifier ?? "ja" } ?? "ja"
        return code
    }()

    /// geosearch の検索半径の上限は 10km
    var radius: Int = 10_000
    var limit: Int = 20

    func nearbyArticles(at coordinate: CLLocationCoordinate2D) async throws -> [WikiArticle] {
        var components = URLComponents(string: "https://\(language).wikipedia.org/w/api.php")!
        components.queryItems = [
            .init(name: "action", value: "query"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
            .init(name: "generator", value: "geosearch"),
            .init(name: "ggscoord", value: "\(coordinate.latitude)|\(coordinate.longitude)"),
            .init(name: "ggsradius", value: String(radius)),
            .init(name: "ggslimit", value: String(limit)),
            .init(name: "prop", value: "coordinates|pageimages|extracts|info|pageprops"),
            .init(name: "colimit", value: "max"),
            .init(name: "piprop", value: "thumbnail"),
            .init(name: "pithumbsize", value: "400"),
            .init(name: "pilimit", value: "max"),
            .init(name: "exintro", value: "1"),
            .init(name: "explaintext", value: "1"),
            .init(name: "exlimit", value: "max"),
            .init(name: "inprop", value: "url"),
            .init(name: "ppprop", value: "wikibase_item"),
        ]

        let decoded = try await fetch(QueryResponse.self, from: components.url!)
        let pages = decoded.query?.pages ?? []
        let origin = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        // 種別が取れなくても記事は表示したいので、失敗したら「その他」にする
        let classIDs = (try? await wikidataClassIDs(for: pages.compactMap { $0.pageprops?.wikibaseItem })) ?? [:]

        return pages.compactMap { page -> WikiArticle? in
            guard let coord = page.coordinates?.first,
                  let url = URL(string: page.fullurl ?? "")
            else { return nil }
            let location = CLLocation(latitude: coord.lat, longitude: coord.lon)
            return WikiArticle(
                id: page.pageid,
                title: page.title,
                extract: Self.removingLeadingCoordinates(page.extract ?? ""),
                latitude: coord.lat,
                longitude: coord.lon,
                thumbnailURL: page.thumbnail.flatMap { URL(string: $0.source) },
                pageURL: url,
                distance: origin.distance(from: location),
                category: ArticleCategory(classIDs: page.pageprops?.wikibaseItem.flatMap { classIDs[$0] } ?? [])
            )
        }
        .sorted { $0.distance < $1.distance }
    }

    /// Wikidata から各アイテムの「分類」(P31) を取得する。キーはアイテムの QID。
    private func wikidataClassIDs(for itemIDs: [String]) async throws -> [String: [String]] {
        guard !itemIDs.isEmpty else { return [:] }

        var components = URLComponents(string: "https://www.wikidata.org/w/api.php")!
        components.queryItems = [
            .init(name: "action", value: "wbgetentities"),
            .init(name: "format", value: "json"),
            .init(name: "ids", value: itemIDs.joined(separator: "|")),
            .init(name: "props", value: "claims")
        ]

        let decoded = try await fetch(EntitiesResponse.self, from: components.url!)
        return decoded.entities.mapValues { entity in
            (entity.claims?.instanceOf ?? []).compactMap { $0.mainsnak.datavalue?.value.id }
        }
    }

    /// 記事冒頭の座標だけの行 (例: 「北緯35度42分45.3秒 東経139度47分42.9秒」) を取り除く。
    /// 座標を冒頭に表示する書き方の記事では、概要のテキストにその座標が入ってしまうため。
    static func removingLeadingCoordinates(_ text: String) -> String {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        while let first = lines.first, isCoordinateLine(first) {
            lines.removeFirst()
        }
        return lines.joined(separator: "\n")
    }

    private static func isCoordinateLine(_ line: Substring) -> Bool {
        let line = line.trimmingCharacters(in: .whitespaces)
        // 日本語版: 北緯35度42分45.3秒 東経139度47分42.9秒
        let japanese = #/(北緯|南緯)[0-9.度分秒 ]+(東経|西経)[0-9.度分秒 ]+/#
        // 英語版など: 35°42′45.3″N 139°47′42.9″E
        let symbolic = #/[0-9.°′″'" ]+[NS][ ,]+[0-9.°′″'" ]+[EW]/#
        return line.wholeMatch(of: japanese) != nil || line.wholeMatch(of: symbolic) != nil
    }

    /// Wikimedia の User-Agent ポリシーに従い、アプリ名・バージョン・連絡先を入れる。
    /// https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy
    private static let userAgent: String = {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        return "Konohen/\(version) (https://github.com/winebarrel/Konohen)"
    }()

    private func fetch<T: Decodable>(_ type: T.Type, from url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw WikipediaError.badResponse(http.statusCode)
        }

        let decoder = JSONDecoder()
        // エラーを結果なしとして扱わないよう、先に error を確認する
        if let apiError = try? decoder.decode(APIErrorResponse.self, from: data).error {
            throw WikipediaError.api(code: apiError.code, info: apiError.info)
        }
        return try decoder.decode(type, from: data)
    }
}

// MARK: - API response

private struct APIErrorResponse: Decodable {
    struct APIError: Decodable {
        let code: String
        let info: String
    }

    let error: APIError?
}

private struct QueryResponse: Decodable {
    struct Query: Decodable {
        let pages: [Page]
    }

    struct Page: Decodable {
        let pageid: Int
        let title: String
        let extract: String?
        let fullurl: String?
        let coordinates: [Coordinate]?
        let thumbnail: Thumbnail?
        let pageprops: PageProps?
    }

    struct Coordinate: Decodable {
        let lat: Double
        let lon: Double
    }

    struct Thumbnail: Decodable {
        let source: String
    }

    let query: Query?
}

private struct EntitiesResponse: Decodable {
    struct Entity: Decodable {
        let claims: WikidataClaims?
    }

    struct Claim: Decodable {
        let mainsnak: Snak
    }

    struct Snak: Decodable {
        let datavalue: DataValue?
    }

    struct DataValue: Decodable {
        let value: EntityID
    }

    struct EntityID: Decodable {
        let id: String
    }

    let entities: [String: Entity]
}

private struct PageProps: Decodable {
    let wikibaseItem: String?

    enum CodingKeys: String, CodingKey {
        case wikibaseItem = "wikibase_item"
    }
}

/// 必要なのは「分類」(P31) だけなので、ほかのプロパティは読まない
private struct WikidataClaims: Decodable {
    let instanceOf: [EntitiesResponse.Claim]?

    enum CodingKeys: String, CodingKey {
        case instanceOf = "P31"
    }
}
