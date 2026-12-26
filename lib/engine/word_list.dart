/// Words for the hidden words game: everyday nouns, ours to use.
const String _tr = '''
ağaç anahtar araba arı aslan at ateş avukat ay ayak ayakkabı ayna bahçe balık balina balon banka bardak bavul bayrak
bebek bıçak bilet bina bisiklet boya böcek bulut buz cadı cam cüzdan çadır çanta çatal çay çekiç çiçek çikolata çizme
çorap çorba dağ dalga davul defter değirmen deniz dergi diken dil diş doktor dolap domates dondurma dosya düdük düğme
düğün dünya ejderha ekmek ekran eldiven elma elmas fare fener fırça fırın fırtına fil film fincan flüt fotoğraf gemi
gitar gol gölge göz gözlük güneş güvercin halı harita hastane havlu havuç hayalet hazine heykel hırsız ip iğne ipek
jeton kahve kale kalem kalp kamera kamyon kanat kaplan kaplumbağa kapı kar karga karınca kart kartal kask kaşık kedi
kemer kemik keman kılıç kibrit kitap kiraz klavye koltuk köpek köprü köy kral kraliçe kum kumanda kurbağa kurt kuş
kutu kuyu lamba limon lokanta maç madalya mağara makas mantar martı masa maske maymun mektup merdiven mıknatıs mum
mutfak müze nehir okul orman otel otobüs oyuncak öğretmen örümcek palto palyaço para park parmak pasta pazar pencere
perde peynir pil pilot pırasa piyano polis portakal posta pusula radyo ray robot roket rüya rüzgâr saat sabun sakal
salyangoz sandalye saray satranç sepet sinema sis soba soğan sokak su süpürge şapka şarkı şemsiye şeker şimşek şişe
şövalye tablo tahta takvim tarak tavuk tekerlek telefon televizyon terazi top toprak tren trompet tuz tünel tüy uçak
uçurtma uydu uzay üzüm vapur vazo volkan yağmur yanardağ yastık yaprak yatak yelken yemek yıldız yılan yol yorgan
yumurta yunus yüzük zar zebra zeytin zil zincir zürafa
''';

const String _en = '''
airport anchor angel apple arrow artist baby balloon banana bank barrel basket bat beach bear bee bell belt bicycle
bird blanket boat bone book boot bottle bowl box bread bridge brush bucket butter button cactus cake camera candle
candy cannon captain car card carpet carrot castle cat cave chain chair cheese cherry chimney circle circus clock
cloud clown coat coffee coin compass cookie corn cow crane crown cup curtain desert desk diamond dice dinosaur doctor
dog doll dolphin door dragon dream drill drum duck eagle ear egg elephant engine eye factory fan farmer feather fence
film finger fire fish flag flower flute fog forest fork fountain fox frog garden gate ghost giant glass glove goat
gold grape guitar hammer hammock hat heart helmet hill honey hook horse hospital hotel ice island jacket jam jewel
judge jungle kangaroo kettle key king kitchen kite knife knight ladder lake lamp lawyer leaf lemon letter lion lizard
lock magnet map mask medal milk mirror monkey moon mountain mouse museum mushroom music nail needle nest net newspaper
night nurse ocean onion orange owl paint palace paper parachute park parrot pearl pen pencil penguin piano picture
pillow pilot pipe pirate pizza plane planet plate pocket potato prince puppet queen rabbit radio rain rainbow ring
river robot rocket roof rope rose ruler sail salt sand sandwich saw scarf school scissors shadow shark sheep shell
shield ship shoe skeleton snail snake snow soap sock spider spoon spring square squirrel stairs star station statue
storm sugar suitcase sun sword table tail teacher telescope tent theatre thief thunder ticket tiger toast tooth torch
tower train treasure tree triangle trumpet tunnel turtle umbrella vase violin volcano wall watch water whale wheel
whistle window wing witch wizard wolf zebra
''';

List<String> wordList(String language) =>
    (language == 'tr' ? _tr : _en).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet().toList();
