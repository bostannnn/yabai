import CoreModel

internal func searchableFacetDisplayValues(
  values: [String], selectedValues: ModelStringSet, valueKey: (String) -> String,
  valueLabel: (String) -> String = { $0 }, letterKey: (String) -> String = { $0 }
) -> [String] {
  distinctBy(values + Array(selectedValues)) { textKey(valueKey($0)) }.map { value in
    let label = valueLabel(value)
    return (value: value, label: label, letterKey: letterKey(label))
  }.sorted { left, right in
    let letter = caseInsensitiveCompare(left.letterKey, right.letterKey)
    if letter != 0 { return letter < 0 }
    let label = caseInsensitiveCompare(left.label, right.label)
    if label != 0 { return label < 0 }
    return caseInsensitiveCompare(left.value, right.value) < 0
  }.map(\.value)
}
