/// Kommazahl mit fester Stellenzahl, deutsch geschrieben.
String komma(num v, [int stellen = 1]) => v.toStringAsFixed(stellen).replaceAll('.', ',');
