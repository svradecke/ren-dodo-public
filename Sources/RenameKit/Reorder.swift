import Foundation

public extension Array {
    /// Verschiebt alle Elemente, für die `isMoved` gilt, als Block vor das Element, das jetzt an `destination` steht
    /// (`destination == count`: ans Ende). Die Reihenfolge untereinander bleibt erhalten – so arbeitet das Ziehen
    /// mit der Maus in der Liste und bei den Schritten.
    mutating func moveElements(toOffset destination: Int, where isMoved: (Element) -> Bool) {
        let split = Swift.max(0, Swift.min(destination, count))
        let moved = filter(isMoved)
        guard !moved.isEmpty else { return }
        self = self[..<split].filter { !isMoved($0) } + moved + self[split...].filter { !isMoved($0) }
    }

    /// Setzt ein Element auf den Platz eines anderen: von oben gezogen landet es dahinter, von unten davor.
    mutating func moveElement(at source: Int, ontoElementAt target: Int) {
        guard indices.contains(source), indices.contains(target), source != target else { return }
        insert(remove(at: source), at: target)
    }
}
