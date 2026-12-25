/// What to search for, from text another app shared ("Dune (2021) - IMDb https://www.imdb.com/title/tt1160419/",
/// a TMDB link, "Watch Severance on Apple TV+", a bare title).
class SharedQuery {
  final String query;
  final int? year;
  final String? kind; // movie or show when the text says so
  const SharedQuery(this.query, {this.year, this.kind});
  @override
  String toString() => '$query${year != null ? ' ($year)' : ''}${kind != null ? ' [$kind]' : ''}';
}

final _url = RegExp(r'https?://\S+');
final _tmdb = RegExp(r'themoviedb\.org/(movie|tv)/\d+(?:-([a-z0-9-]+))?');
final _year = RegExp(r'\((?:\D*)((?:19|20)\d\d)(?:[^)]*)\)');
final _noise = RegExp(
  r'\s*(?:[-|–—:]\s*(?:IMDb|Rotten Tomatoes|Letterboxd|Wikipedia|Netflix|Prime Video|Apple TV\+?|Disney\+|Trakt|JustWatch|Spotify|YouTube).*$'
  r'|^(?:watch|check out|have you seen|i(?:\x27m| am) watching)\s+'
  r'|\s+on\s+(?:Netflix|Prime Video|Apple TV\+?|Disney\+|Max|Hulu|Spotify|YouTube).*$'
  r'|\s*(?:TV Series|TV Mini Series|Mini-?series)\b)',
  caseSensitive: false,
);

SharedQuery? guessQuery(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  String? kind;
  final tm = _tmdb.firstMatch(t);
  if (RegExp(r'\b(?:tv series|mini-?series|tv show|season \d)', caseSensitive: false).hasMatch(t)) kind = 'show';
  if (tm != null) kind = tm.group(1) == 'tv' ? 'show' : 'movie';
  var rest = t.replaceAll(_url, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (rest.isEmpty && tm?.group(2) != null) rest = tm!.group(2)!.replaceAll('-', ' ');
  if (rest.isEmpty) return null;
  int? year;
  final y = _year.firstMatch(rest);
  if (y != null) {
    year = int.parse(y.group(1)!);
    rest = rest.substring(0, y.start) + rest.substring(y.end);
  }
  for (var i = 0; i < 3; i++) {
    rest = rest.replaceAll(_noise, '').trim();
  }
  rest = rest.replaceAll(RegExp(r'^["“‘\x27]+|["”’\x27.!?,;:]+$'), '').trim();
  if (rest.isEmpty) return null;
  if (rest.length > 120) rest = rest.substring(0, 120);
  return SharedQuery(rest, year: year, kind: kind);
}
