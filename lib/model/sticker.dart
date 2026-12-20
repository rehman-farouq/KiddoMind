import 'package:flutter/material.dart';

class Sticker {
  final String id;
  final String emoji;
  final String name;
  final Color color;
  const Sticker(this.id, this.emoji, this.name, this.color);
}

/// A freshly unlocked sticker waiting to be shown to the child.
class StickerReveal {
  final Sticker sticker;
  final String reason;
  const StickerReveal(this.sticker, this.reason);
}

class StickerCatalog {
  static const List<Sticker> all = [
    Sticker('lion', '🦁', 'Lion', Color(0xFFFFB74D)),
    Sticker('elephant', '🐘', 'Elephant', Color(0xFF90CAF9)),
    Sticker('tiger', '🐯', 'Tiger', Color(0xFFFF8A65)),
    Sticker('panda', '🐼', 'Panda', Color(0xFFB0BEC5)),
    Sticker('fox', '🦊', 'Fox', Color(0xFFFFAB91)),
    Sticker('frog', '🐸', 'Frog', Color(0xFFA5D6A7)),
    Sticker('monkey', '🐵', 'Monkey', Color(0xFFBCAAA4)),
    Sticker('unicorn', '🦄', 'Unicorn', Color(0xFFF8BBD0)),
    Sticker('octopus', '🐙', 'Octopus', Color(0xFFCE93D8)),
    Sticker('butterfly', '🦋', 'Butterfly', Color(0xFF81D4FA)),
    Sticker('ladybug', '🐞', 'Ladybug', Color(0xFFEF9A9A)),
    Sticker('turtle', '🐢', 'Turtle', Color(0xFFC5E1A5)),
    Sticker('dolphin', '🐬', 'Dolphin', Color(0xFF80DEEA)),
    Sticker('parrot', '🦜', 'Parrot', Color(0xFFFFF59D)),
    Sticker('owl', '🦉', 'Owl', Color(0xFFD7CCC8)),
    Sticker('rocket', '🚀', 'Rocket', Color(0xFFB39DDB)),
    Sticker('rainbow', '🌈', 'Rainbow', Color(0xFF80CBC4)),
    Sticker('star', '⭐', 'Star', Color(0xFFFFF176)),
    Sticker('apple', '🍎', 'Apple', Color(0xFFEF9A9A)),
    Sticker('strawberry', '🍓', 'Strawberry', Color(0xFFF48FB1)),
    Sticker('balloon', '🎈', 'Balloon', Color(0xFFFF8A80)),
    Sticker('palette', '🎨', 'Paint', Color(0xFFFFCC80)),
    Sticker('trophy', '🏆', 'Trophy', Color(0xFFFFE082)),
    Sticker('crown', '👑', 'Crown', Color(0xFFFFD54F)),
    Sticker('sunflower', '🌻', 'Sunflower', Color(0xFFFFF59D)),
    Sticker('lollipop', '🍭', 'Lollipop', Color(0xFFF48FB1)),
    Sticker('train', '🚂', 'Train', Color(0xFF90A4AE)),
    Sticker('whale', '🐳', 'Whale', Color(0xFF81D4FA)),
    Sticker('dino', '🦖', 'Dino', Color(0xFFAED581)),
    Sticker('bunny', '🐰', 'Bunny', Color(0xFFF8BBD0)),
    Sticker('penguin', '🐧', 'Penguin', Color(0xFFB3E5FC)),
    Sticker('bee', '🐝', 'Bee', Color(0xFFFFE082)),
  ];

  static int get total => all.length;
}
