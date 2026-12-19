import Foundation

enum ExportState: Equatable {
    case idle
    case exporting
    case finished(URL)
    case failed(String)
}
