import Foundation

/// Liest eine gespeicherte Liste Eintrag für Eintrag. Ein Eintrag, den diese Fassung nicht versteht (etwa eine
/// Vorlage mit einem Schritt aus einer neueren Fassung), wird übersprungen, statt die ganze Liste unlesbar zu machen.
/// `skipped` zählt die übersprungenen Einträge; der Aufrufer sichert dann die Rohdaten, bevor er neu speichert.
public enum LossyDecoder {
    private struct Element<T: Decodable>: Decodable {
        var value: T?
        init(from decoder: Decoder) throws { value = try? T(from: decoder) }
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> (items: [T], skipped: Int)? {
        guard let elements = try? JSONDecoder().decode([Element<T>].self, from: data) else { return nil }
        let items = elements.compactMap(\.value)
        return (items, elements.count - items.count)
    }
}
