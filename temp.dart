List<int Function(int)> fns = [
  (x) => int.parse('${x}9'),
  (x) => x * 8,
  (x) => int.parse('${x}6'),
  (x) => int.parse(x.toRadixString(8)),
  (x) => x ~/ 10,
  (x) => x * 9,
  (x) => x ~/ 3,
  (x) => int.parse(x.toString().replaceAll('0', '5')),
  (x) => int.parse(x.toString().replaceAll('1', '9')),
];

void main() {
  Set<int> ns = {};
  /*
  for (int Function(int) fn in fns) {
    int sv = fn(0);
    for (int Function(int) fn in fns) {
      int v2 = fn(sv);
      for (int Function(int) fn in fns) {
        int v3 = fn(v2);
        ns.add(v3);
      }
    }
  }
  */
  int i = 0;
  Set sl2 = {0};
  while (true) {
    i++;
    if (i == 1000) break;
    Set<int> s2 = {};
    bool a = false;
    for (int n in sl2) {
      for (int Function(int) fn in fns) {
        int n2 = fn(n);
        if (!s2.contains(n2) && !ns.contains(n2) && n2 < 10000) {
          s2.add(n2);
          a = true;
        }
      }
    }
    sl2 = s2;
    ns.addAll(s2);
    print('${sl2.length} ${ns.length}');
    if (!a) break;
  }
  print(ns.fold<int>(0, (a, b) => a + b));
}



