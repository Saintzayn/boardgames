import 'app_state.dart';

/// Short rules, one paragraph per entry.
List<(String, String)> rulesFor(String id) => switch (id) {
  'chess' => [
    (tx('Amaç', 'Goal'), tx('Rakibin şahını mat et.', "Checkmate the other player's king.")),
    (
      tx('Özel hamleler', 'Special moves'),
      tx(
        'Rok için şahı iki kare yana oynat. Geçerken alma ve piyon terfisi vardır.',
        'To castle, move the king two squares sideways. En passant and promotion are included.',
      ),
    ),
    (
      tx('Beraberlik', 'Draws'),
      tx(
        'Pat, üç kez tekrar, 50 hamle kuralı, yetersiz taş veya anlaşma.',
        'Stalemate, threefold repetition, the 50-move rule, too few pieces, or agreement.',
      ),
    ),
  ],
  'checkers' => [
    (
      tx('Hareket', 'Moving'),
      tx(
        'Taşlar bir kare ileri ya da yana gider. Çapraz hareket yoktur.',
        'Men move one square forwards or sideways. Nothing moves diagonally.',
      ),
    ),
    (
      tx('Taş yeme', 'Capturing'),
      tx(
        'Yemek zorunludur ve en çok taşı yiyen yolu seçmelisin. Yenen taş hemen kalkar.',
        'Capturing is mandatory, and you must take the largest number possible. Taken pieces are removed at once.',
      ),
    ),
    (
      tx('Dama', 'Kings'),
      tx(
        'Son sıraya ulaşan taş dama olur; düz çizgide istediği kadar gider ve uzaktan yer.',
        'A man that reaches the last row becomes a king: it moves any distance in a straight line and captures from afar.',
      ),
    ),
    (
      tx('Bitiş', 'Ending'),
      tx('Taşı biten ya da hamlesi kalmayan kaybeder.', 'You lose when you have no pieces or no moves left.'),
    ),
  ],
  _ => [
    (tx('Amaç', 'Goal'), tx('Kendi sıranda 10 puana ulaş.', 'Reach 10 points on your turn.')),
    (
      tx('Puanlar', 'Points'),
      tx(
        'Köy 1, şehir 2, en uzun yol (en az 5) 2, en büyük ordu (en az 3 şövalye) 2, zafer kartı 1.',
        'Settlement 1, city 2, longest road (at least 5) 2, largest army (at least 3 knights) 2, victory card 1.',
      ),
    ),
    (
      tx('Sıra', 'Your turn'),
      tx(
        'Zar at; o sayının altıgenlerine komşu köyler 1, şehirler 2 kaynak alır. Sonra takas yap ve inşa et.',
        'Roll; settlements next to hexes with that number get 1 card, cities get 2. Then trade and build.',
      ),
    ),
    (
      tx('Yedi gelirse', 'On a seven'),
      tx(
        '7’den fazla kartı olan yarısını atar. Zarı atan haydudu taşır ve oradaki bir oyuncudan kart çalar.',
        'Anyone with more than 7 cards discards half. The roller moves the robber and steals a card from a player there.',
      ),
    ),
    (
      tx('Yerleşim', 'Placing'),
      tx(
        'Köyler arasında en az iki yol olmalı. Yeni köy kendi yoluna bağlanır.',
        'Settlements must be at least two roads apart, and new ones must touch your own road.',
      ),
    ),
    (
      tx('Takas', 'Trading'),
      tx(
        'Oyunculara teklif ver ya da bankayla 4:1 değiş. Limanın varsa 3:1 veya 2:1.',
        'Make an offer to the others, or trade 4:1 with the bank. Harbours give 3:1 or 2:1.',
      ),
    ),
    (
      tx('Gelişim kartları', 'Development cards'),
      tx(
        'Turda bir kart oynanır; aldığın kartı aynı turda oynayamazsın.',
        'Play one per turn, and never on the turn you bought it.',
      ),
    ),
  ],
};
