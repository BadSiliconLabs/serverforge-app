import 'package:flutter_test/flutter_test.dart';
import 'package:serverforge_app/src/share.dart';

void main() {
  String g(String t) => guessQuery(t).toString();
  test('what other apps share becomes a search', () {
    expect(g('Dune (2021) - IMDb https://www.imdb.com/title/tt1160419/?ref_=ext_shr'), 'Dune (2021)');
    expect(g('Severance (TV Series 2022– ) - IMDb\nhttps://m.imdb.com/title/tt11280740/'), 'Severance (2022) [show]');
    expect(g('https://www.themoviedb.org/movie/438631-dune'), 'dune [movie]');
    expect(g('https://www.themoviedb.org/tv/95396-severance?language=en'), 'severance [show]');
    expect(g('Check out "The Bear" on Disney+ https://disneyplus.com/x'), 'The Bear');
    expect(g('Watch Severance on Apple TV+ https://tv.apple.com/show/x'), 'Severance');
    expect(g('Blade Runner 2049'), 'Blade Runner 2049');
    expect(g('Interstellar (2014) | Letterboxd'), 'Interstellar (2014)');
  });
  test('nothing to search for', () {
    expect(guessQuery(''), isNull);
    expect(guessQuery('https://www.imdb.com/title/tt1160419/'), isNull);
  });
}
