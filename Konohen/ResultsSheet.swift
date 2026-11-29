import SafariServices
import SwiftUI

struct ResultsSheet: View {
    let articles: [WikiArticle]
    let isLoading: Bool
    let errorMessage: String?
    @Binding var path: [WikiArticle]
    let onRetry: () -> Void

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("周辺のWikipedia記事")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: WikiArticle.self) { article in
                    ArticleDetailView(article: article)
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView("検索中…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage {
            ContentUnavailableView {
                Label("取得に失敗しました", systemImage: "exclamationmark.triangle")
            } description: {
                Text(errorMessage)
            } actions: {
                Button("再試行", action: onRetry)
            }
        } else if articles.isEmpty {
            ContentUnavailableView(
                "記事が見つかりません",
                systemImage: "map",
                description: Text("半径10km以内に位置情報付きの記事がありません。")
            )
        } else {
            List(articles) { article in
                NavigationLink(value: article) {
                    ArticleRow(article: article)
                }
            }
            .listStyle(.plain)
        }
    }
}

private struct ArticleRow: View {
    let article: WikiArticle

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Thumbnail(url: article.thumbnailURL)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    CategoryPin(category: article.category, size: 11)
                    Text(article.title)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    Text(article.formattedDistance)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(article.extract)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct Thumbnail: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            ZStack {
                Rectangle().fill(.quaternary)
                Image(systemName: url == nil ? "doc.text" : "photo")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ArticleDetailView: View {
    let article: WikiArticle
    @State private var showSafari = false

    /// 「出典: Wikipedia「記事名」(CC BY-SA 4.0)」。ライセンスだけ下線付きのリンクにする
    private var attribution: AttributedString {
        var license = AttributedString("CC BY-SA 4.0")
        license.link = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/deed.ja")
        license.underlineStyle = .single
        return AttributedString("出典: Wikipedia「\(article.title)」 (") + license + AttributedString(")")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(article.title)
                        .font(.title2.bold())
                    Label("ピンから \(article.formattedDistance)", systemImage: "location")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let url = article.thumbnailURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 160)
                    }
                    .frame(maxWidth: .infinity, maxHeight: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Text(article.extract.isEmpty ? "概要はありません。" : article.extract)
                    .font(.body)
                    .textSelection(.enabled)

                // Wikipedia の文章は CC BY-SA 4.0 なので、出典とライセンスを示す
                Text(attribution)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .tint(.secondary) // リンクも青ではなく周りと同じ灰色にする

                Button {
                    showSafari = true
                } label: {
                    Label("Wikipediaで全文を読む", systemImage: "safari")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: article.pageURL)
            }
        }
        .fullScreenCover(isPresented: $showSafari) {
            SafariView(url: article.pageURL).ignoresSafeArea()
        }
    }
}

private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
