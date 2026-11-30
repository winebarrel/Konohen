# この辺 - Konohen [![Build](https://github.com/winebarrel/Konohen/actions/workflows/build.yml/badge.svg)](https://github.com/winebarrel/Konohen/actions/workflows/build.yml) [![AI Generated](https://img.shields.io/badge/AI%20Generated-Claude-orange?logo=anthropic)](https://claude.ai/claude-code)

[![](https://github.com/user-attachments/assets/e5fdb92f-a996-476f-8bb0-aa05c2b7d447)](https://apps.apple.com/jp/app/simpleresize/id6840592756)

地図を長押しすると、その周辺にあるWikipediaの記事を表示するiOSアプリです。散歩中や旅先で「この辺に何がある？」と思ったときに、近くの駅、寺社、公園、建物などの記事をすぐに読めます。

![](https://github.com/user-attachments/assets/c410efe7-988c-4a0e-9fa2-f5f07aa92a30) ![](https://github.com/user-attachments/assets/3a06e515-9a67-458e-93b8-6f2225a6f0c3)

## 主な機能

- 起動すると現在地を表示します。位置情報が使えないときは東京駅を表示します。
- 地図を長押しすると、その地点から半径10km以内にある記事を、近い順に最大20件表示します。
- 記事は種別ごとにアイコンと色を分けて、地図上にピンで表示します。種別は交通、寺社、文化、温泉、自然・公園、学校、飲食・買い物、建物、企業・団体、その他の10種類です。
- 一覧から記事を選ぶと、概要とサムネイルを表示し、地図をその場所へ移動します。
- 記事の全文はアプリ内のSafariで読めます。共有もできます。
- 記事の言語は、端末で優先している言語に合わせます。

## 動作環境

- iOS 18.0以降
- 開発はXcode 27.2で行っています。

## ビルド

```sh
git clone https://github.com/winebarrel/Konohen.git
cd Konohen
open Konohen.xcodeproj
```

Xcodeで `Konohen` スキームを選んで実行してください。実機で動かす場合は、Signing & Capabilitiesで自分の開発チームを選んでください。

## しくみ

- 周辺の記事は、Wikipediaの [GeoSearch API](https://www.mediawiki.org/wiki/Extension:GeoData#list=geosearch) で取得しています。
- 種別は、記事に対応するWikidataの項目の「分類」（[P31](https://www.wikidata.org/wiki/Property:P31)）から決めています。分類と種別の対応は `Konohen/ArticleCategory.swift` にあります。

## プライバシー

- 現在地は、地図に表示するためだけに使います。
- 地図を長押しした地点の座標は、記事を検索するためにWikipediaに送ります。現在地そのものは送りません。
- アプリ自体は、データを収集したり保存したりしません。

## ライセンス

アプリのソースコードは [CC0 1.0](LICENSE) です。

アプリが表示する記事の内容は、Wikipediaの各記事のライセンス（[CC BY-SA](https://creativecommons.org/licenses/by-sa/4.0/deed.ja)）に従います。
