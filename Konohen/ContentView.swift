import CoreLocation
import MapKit
import SwiftUI

struct ContentView: View {
    private static let initialSpan = MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)

    // 現在地が取れるまでは東京駅を表示する
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 35.6812, longitude: 139.7671), // 東京駅
            span: initialSpan
        )
    )
    @State private var tappedCoordinate: CLLocationCoordinate2D?
    @State private var articles: [WikiArticle] = []
    @State private var path: [WikiArticle] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSheet = false
    /// 地図上で選択中の記事の ID。MapKit は選択中のピンを一番上に表示する
    @State private var selectedArticleID: WikiArticle.ID?
    @State private var sheetDetent: PresentationDetent = .fraction(0.35)
    /// 地図に今表示されている範囲 (ズームの大きさを保つために使う)
    @State private var visibleRegion: MKCoordinateRegion?
    @State private var searchTask: Task<Void, Never>?
    @State private var locationManager = CLLocationManager()

    private let client = WikipediaClient()

    var body: some View {
        MapReader { proxy in
            Map(position: $position, selection: $selectedArticleID) {
                UserAnnotation()

                if let tappedCoordinate {
                    Annotation("", coordinate: tappedCoordinate, anchor: .bottom) {
                        Image(systemName: "mappin")
                            .font(.title)
                            .foregroundStyle(.red)
                            .shadow(radius: 2)
                    }
                    .annotationTitles(.hidden)
                }

                ForEach(articles) { article in
                    Annotation(article.title, coordinate: article.coordinate) {
                        CategoryPin(category: article.category, isSelected: path.last == article)
                    }
                    .tag(article.id)
                }
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                visibleRegion = context.region
            }
            .mapControls {
                MapUserLocationButton()
                MapCompass()
                MapScaleView()
            }
            // 1 回のタップは記事のピンの選択に使うので、周辺の検索は長押しにする
            .gesture(LongPressLocationGesture { point in
                if let coordinate = proxy.convert(point, from: .local) {
                    search(at: coordinate)
                }
            })
        }
        .overlay(alignment: .bottom) {
            if !showSheet {
                Text("地図を長押しすると周辺のWikipedia記事を表示します")
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 48)
            }
        }
        .sheet(isPresented: $showSheet) {
            ResultsSheet(
                articles: articles,
                isLoading: isLoading,
                errorMessage: errorMessage,
                path: $path,
                onRetry: { tappedCoordinate.map(search(at:)) }
            )
            .presentationDetents([.fraction(0.35), .medium, .large], selection: $sheetDetent)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            .presentationContentInteraction(.scrolls)
        }
        .onChange(of: selectedArticleID) { _, id in
            // ピンがタップされたら記事を開く
            if let id, path.last?.id != id, let article = articles.first(where: { $0.id == id }) {
                open(article)
            }
        }
        .onChange(of: path) { _, newPath in
            // 一覧から選んだときも、そのピンを選択中にして一番上に表示する
            selectedArticleID = newPath.last?.id
            if let article = newPath.last {
                withAnimation {
                    position = .region(regionShowing(article.coordinate))
                }
            }
        }
        .onAppear {
            locationManager.requestWhenInUseAuthorization()
        }
        .task {
            await moveToInitialUserLocation()
        }
    }

    /// 起動後に最初の現在地が取れたら、地図をそこへ移動する。
    /// それまでにユーザーが地図を動かすか長押しで検索していたら移動しない。
    private func moveToInitialUserLocation() async {
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied || update.authorizationDeniedGlobally {
                    return
                }
                guard let location = update.location else { continue }
                if !position.positionedByUser && tappedCoordinate == nil {
                    withAnimation {
                        position = .region(MKCoordinateRegion(center: location.coordinate, span: Self.initialSpan))
                    }
                }
                return
            }
        } catch {
            // 現在地が取れない場合は東京駅のままにする
        }
    }

    /// シートで隠れていない上側の中央に coordinate が来る表示範囲を返す。
    /// 地図の中心に置くとシートの裏に隠れてしまうので、隠れる高さの半分だけ中心を南へずらす。
    private func regionShowing(_ coordinate: CLLocationCoordinate2D) -> MKCoordinateRegion {
        let span = visibleRegion?.span ?? Self.initialSpan
        let coveredFraction: Double = switch sheetDetent {
        case .fraction(0.35): 0.35
        case .medium: 0.5
        default: 0 // .large では地図がほぼ見えないので、ずらさない
        }
        let center = CLLocationCoordinate2D(
            latitude: coordinate.latitude - span.latitudeDelta * coveredFraction / 2,
            longitude: coordinate.longitude
        )
        return MKCoordinateRegion(center: center, span: span)
    }

    private func open(_ article: WikiArticle) {
        path = [article]
        showSheet = true
    }

    private func search(at coordinate: CLLocationCoordinate2D) {
        searchTask?.cancel()
        tappedCoordinate = coordinate
        path = []
        isLoading = true
        errorMessage = nil
        showSheet = true

        searchTask = Task {
            do {
                let result = try await client.nearbyArticles(at: coordinate)
                guard !Task.isCancelled else { return }
                articles = result
            } catch {
                guard !Task.isCancelled else { return }
                articles = []
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}

#Preview {
    ContentView()
}
