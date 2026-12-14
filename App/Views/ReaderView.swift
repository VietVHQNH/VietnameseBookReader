import SwiftUI

struct ReaderView: View {
    let book: Book
    let chapters: [Chapter]
    @State var index: Int
    @AppStorage("readerFontSize") private var fontSize: Double = 18

    var body: some View {
        let chapter = chapters[index]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(chapter.title).font(.title2.bold())
                Text(chapter.text)
                    .font(.system(size: fontSize))
                    .lineSpacing(6)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(index)
        .navigationTitle("\(index + 1)/\(chapters.count)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button { index -= 1 } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0)
                Spacer()
                Stepper("Cỡ chữ", value: $fontSize, in: 14...32, step: 2).labelsHidden()
                Spacer()
                Button { index += 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(index == chapters.count - 1)
            }
        }
    }
}
