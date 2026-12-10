List<T> sortByDate<T>(
  Iterable<T> values, {
  required DateTime? Function(T value) dateOf,
  required bool newestFirst,
}) {
  final indexed = <({int index, T value})>[];
  var index = 0;
  for (final value in values) {
    indexed.add((index: index++, value: value));
  }

  indexed.sort((first, second) {
    final firstDate = dateOf(first.value);
    final secondDate = dateOf(second.value);
    if (firstDate == null) {
      return secondDate == null ? first.index.compareTo(second.index) : 1;
    }
    if (secondDate == null) return -1;

    final comparison = firstDate.compareTo(secondDate);
    if (comparison == 0) return first.index.compareTo(second.index);
    return newestFirst ? -comparison : comparison;
  });
  return indexed.map((entry) => entry.value).toList();
}
