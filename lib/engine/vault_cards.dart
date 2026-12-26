/// The cards of the Dark Vault: what waits behind the doors, and the loot.
library;

/// What a door can hide.
enum DoorKind { monster, trap, room }

class DoorCard {
  const DoorCard.monster(this.tr, this.en, this.power, this.loot, this.harm,
      {this.copies = 1, this.swift = 0, this.undead = false, this.takes = '', this.ward = false})
      : kind = DoorKind.monster,
        effect = '';
  const DoorCard.other(this.kind, this.tr, this.en, this.effect, {this.copies = 1})
      : power = 0,
        loot = 0,
        harm = 0,
        swift = 0,
        undead = false,
        takes = '',
        ward = false;

  final DoorKind kind;
  final String tr;
  final String en;
  final int copies;

  /// Monsters only.
  final int power;
  final int loot;

  /// Hearts lost by whoever fails to get away.
  final int harm;

  /// Makes getting away harder.
  final int swift;
  final bool undead;

  /// What else a failed escape costs: a slot name, 'level' or 'gold'.
  final String takes;

  /// Weapons do not count against this one.
  final bool ward;

  /// Traps and rooms only; see VaultGame._enter.
  final String effect;

  /// 1 to 3 for monsters by how dangerous they are, 0 for the rest.
  int get danger => kind != DoorKind.monster
      ? 0
      : power <= 5
          ? 1
          : power <= 10
              ? 2
              : 3;
}

const List<DoorCard> kDoors = [
  DoorCard.monster('Mahzen Faresi', 'Cellar Rat', 2, 1, 1, copies: 2),
  DoorCard.monster('Yarasa Sürüsü', 'Bat Swarm', 3, 1, 1, copies: 2, swift: 1),
  DoorCard.monster('Yeşil Balçık', 'Green Slime', 3, 1, 0, copies: 2, takes: 'feet'),
  DoorCard.monster('Zehirli Mantar', 'Poison Cap', 4, 1, 1, copies: 2),
  DoorCard.monster('İskelet Nöbetçi', 'Bone Sentry', 5, 1, 1, copies: 2, undead: true),
  DoorCard.monster('Kuyu Yılanı', 'Well Snake', 5, 1, 1, copies: 2, swift: 1),
  DoorCard.monster('Mağara Örümceği', 'Cave Spider', 6, 1, 1, copies: 2, swift: 1),
  DoorCard.monster('Huzursuz Hayalet', 'Restless Ghost', 7, 2, 1, copies: 2, undead: true, ward: true),
  DoorCard.monster('Boğan Sarmaşık', 'Strangling Vine', 8, 2, 0, takes: 'body'),
  DoorCard.monster('Kara Kurt', 'Black Wolf', 8, 2, 1, copies: 2, swift: 1),
  DoorCard.monster('Kum Akrebi', 'Sand Scorpion', 9, 2, 2),
  DoorCard.monster('Boş Zırh', 'Hollow Armour', 10, 2, 1, undead: true, takes: 'head'),
  DoorCard.monster('Mezar Bekçisi', 'Tomb Warden', 11, 3, 2, undead: true),
  DoorCard.monster('Taş Golem', 'Stone Golem', 12, 3, 2),
  DoorCard.monster('Gölge Süvari', 'Shadow Rider', 13, 3, 1, undead: true, takes: 'level', ward: true),
  DoorCard.monster('Mağara Devi', 'Cave Ogre', 14, 3, 2, takes: 'gold'),
  DoorCard.monster('Buz Ejderi', 'Frost Drake', 15, 4, 2),
  DoorCard.monster('Gece Lordu', 'Night Lord', 16, 4, 1, undead: true, takes: 'level'),
  // The guardians; one of them ends each game and never comes to a normal door.
  DoorCard.monster('Kül Ejderhası', 'Ash Dragon', 24, 0, 2, copies: 0),
  DoorCard.monster('Ölü Kral', 'Dead King', 24, 0, 2, copies: 0, undead: true),
  DoorCard.monster('Demir Dev', 'Iron Colossus', 24, 0, 2, copies: 0),
  DoorCard.other(DoorKind.trap, 'Gizli Çukur', 'Hidden Pit', 'hurt', copies: 2),
  DoorCard.other(DoorKind.trap, 'Pas Bulutu', 'Rust Cloud', 'rust'),
  DoorCard.other(DoorKind.trap, 'Unutuş Tozu', 'Dust of Forgetting', 'forget'),
  DoorCard.other(DoorKind.trap, 'Hırsız Gölge', 'Thieving Shadow', 'steal'),
  DoorCard.other(DoorKind.trap, 'Yanan Rüzgâr', 'Burning Wind', 'burn'),
  DoorCard.other(DoorKind.room, 'Şifa Pınarı', 'Healing Spring', 'heal', copies: 2),
  DoorCard.other(DoorKind.room, 'Terk Edilmiş Sandık', 'Forgotten Chest', 'chest', copies: 2),
  DoorCard.other(DoorKind.room, 'Altın Damarı', 'Vein of Gold', 'gold', copies: 2),
  DoorCard.other(DoorKind.room, 'Eski Kütüphane', 'Old Library', 'learn'),
];

/// gear is worn; brew helps either side of a fight; rage strengthens a
/// monster; the rest is explained by [LootCard.kind] in VaultGame.
class LootCard {
  const LootCard.gear(this.tr, this.en, this.slot, this.power, this.gold,
      {this.hands = 0, this.flee = 0, this.copies = 1})
      : kind = 'gear';
  const LootCard(this.kind, this.tr, this.en, this.power, this.gold, {this.copies = 1})
      : slot = '',
        hands = 0,
        flee = 0;

  final String kind;
  final String tr;
  final String en;
  final String slot;
  final int power;

  /// What it sells for.
  final int gold;
  final int hands;
  final int flee;
  final int copies;
}

const List<String> kSlots = ['head', 'body', 'hand', 'feet', 'charm'];

const List<LootCard> kLoot = [
  LootCard.gear('Deri Başlık', 'Leather Cap', 'head', 1, 2, copies: 2),
  LootCard.gear('Demir Miğfer', 'Iron Helm', 'head', 2, 4, copies: 2),
  LootCard.gear('Kâhin Tacı', 'Seer’s Circlet', 'head', 3, 6),
  LootCard.gear('Kalın Yelek', 'Padded Vest', 'body', 1, 2, copies: 2),
  LootCard.gear('Zincir Zırh', 'Chain Mail', 'body', 2, 4, copies: 2),
  LootCard.gear('Çelik Zırh', 'Steel Plate', 'body', 3, 6),
  LootCard.gear('Ejder Pulu Zırh', 'Drake Scale', 'body', 4, 8),
  LootCard.gear('Demir Çizme', 'Iron Boots', 'feet', 1, 2, copies: 2),
  LootCard.gear('Sessiz Çizme', 'Quiet Boots', 'feet', 0, 3, flee: 2),
  LootCard.gear('Rüzgâr Çizmesi', 'Wind Boots', 'feet', 1, 5, flee: 1),
  LootCard.gear('Yakut Yüzük', 'Ruby Ring', 'charm', 1, 3, copies: 2),
  LootCard.gear('Ay Kolyesi', 'Moon Pendant', 'charm', 2, 5),
  LootCard.gear('Güneş Mührü', 'Sun Seal', 'charm', 3, 7),
  LootCard.gear('Hançer', 'Dagger', 'hand', 1, 2, hands: 1, copies: 2),
  LootCard.gear('Kısa Kılıç', 'Short Sword', 'hand', 2, 4, hands: 1, copies: 2),
  LootCard.gear('Meşe Kalkan', 'Oak Shield', 'hand', 2, 4, hands: 1, copies: 2),
  LootCard.gear('Savaş Baltası', 'War Axe', 'hand', 3, 6, hands: 1),
  LootCard.gear('Rün Kılıcı', 'Rune Sword', 'hand', 4, 8, hands: 1),
  LootCard.gear('Mızrak', 'Long Spear', 'hand', 3, 4, hands: 2, copies: 2),
  LootCard.gear('Uzun Yay', 'Longbow', 'hand', 4, 6, hands: 2),
  LootCard.gear('Fırtına Asası', 'Storm Staff', 'hand', 5, 8, hands: 2),
  LootCard('brew', 'Güç İksiri', 'Potion of Might', 2, 2, copies: 3),
  LootCard('brew', 'Alev Şişesi', 'Bottled Flame', 3, 2, copies: 3),
  LootCard('brew', 'Dev Kanı', 'Giant’s Blood', 4, 3, copies: 2),
  LootCard('brew', 'Yıldırım Tılsımı', 'Lightning Charm', 5, 4, copies: 2),
  LootCard('heal', 'Şifa İksiri', 'Healing Potion', 2, 3, copies: 3),
  LootCard('smoke', 'Duman Bombası', 'Smoke Bomb', 0, 2, copies: 2),
  LootCard('level', 'Bilgelik Taşı', 'Stone of Wisdom', 1, 4, copies: 3),
  LootCard('rage', 'Kan Öfkesi', 'Blood Rage', 4, 2, copies: 3),
  LootCard('rage', 'Kadim Güç', 'Ancient Power', 7, 3, copies: 1),
  LootCard('horn', 'Çağrı Borusu', 'Calling Horn', 0, 3, copies: 2),
  LootCard('wound', 'Kanayan Yara', 'Open Wound', 1, 2, copies: 2),
  LootCard('decay', 'Çürüme Laneti', 'Curse of Decay', 0, 2, copies: 2),
  LootCard('doom', 'Unutuş Laneti', 'Curse of Oblivion', 1, 3),
];
